import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:field_notes/features/sync/recovery/recovery_copies.dart';
import 'package:field_notes/features/sync/recovery/recovery_copy_picture.dart';
import 'package:field_notes/features/sync/recovery/recovery_copy_text.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

const List<String> _words = <String>[
  'anchor',
  'willow',
  'pepper',
  'canyon',
  'violin',
  'maple',
  'ribbon',
  'summit',
  'hazel',
  'pocket',
  'ember',
  'tidal',
];
const String _server = 'https://sync.example.com';
const String _phrase =
    'anchor willow pepper canyon violin maple '
    'ribbon summit hazel pocket ember tidal';

final class _ManualTimer implements Timer {
  _ManualTimer(this.due, this.run);

  final DateTime due;
  final void Function() run;
  bool _active = true;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;

  @override
  void cancel() => _active = false;

  void fire() {
    if (_active) {
      _active = false;
      run();
    }
  }
}

final class _StoppedClock implements RecoveryClock {
  _StoppedClock(this._now);

  DateTime _now;
  final List<_ManualTimer> _timers = <_ManualTimer>[];

  @override
  DateTime now() => _now;

  @override
  Timer after(Duration delay, void Function() run) {
    final _ManualTimer timer = _ManualTimer(_now.add(delay), run);
    _timers.add(timer);
    return timer;
  }

  Future<void> pass(Duration span) async {
    _now = _now.add(span);
    final List<_ManualTimer> due =
        _timers.where((_ManualTimer t) => !t.due.isAfter(_now)).toList()
          ..sort((_ManualTimer a, _ManualTimer b) => a.due.compareTo(b.due));
    _timers.removeWhere(due.contains);
    for (final _ManualTimer timer in due) {
      timer.fire();
    }
    await pumpEventQueue();
  }
}

final class _HeldClipboard implements RecoveryClipboard {
  String text = '';
  bool readable = true;

  @override
  Future<void> write(String text) async => this.text = text;

  @override
  Future<ClipboardReading> read() async =>
      readable ? ClipboardHolds(text) : const ClipboardUnreadable();

  @override
  Future<void> clear() async => text = '';
}

final class _SaveRequest {
  const _SaveRequest(this.fileName, this.bytes, this.mimeType);

  final String fileName;
  final Uint8List bytes;
  final String mimeType;
}

final class _SaveWindow extends FilePickerPlatform {
  Directory? chosenFolder;
  final List<_SaveRequest> requests = <_SaveRequest>[];

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    requests.add(_SaveRequest(fileName, bytes, mimeType));
    final Directory? folder = chosenFolder;
    if (folder == null) {
      return null;
    }
    final File file = File(p.join(folder.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file.uri;
  }
}

final class _AppFolders extends PathProviderPlatform {
  _AppFolders(this.root);

  final Directory root;

  String _under(String name) =>
      (Directory(p.join(root.path, name))..createSync()).path;

  @override
  Future<String?> getTemporaryPath() async => _under('app-temp');

  @override
  Future<String?> getApplicationSupportPath() async => _under('app-support');

  @override
  Future<String?> getApplicationDocumentsPath() async => _under('documents');

  @override
  Future<String?> getApplicationCachePath() async => _under('app-cache');
}

_SaveWindow _installSaveWindow() {
  final FilePickerPlatform original = FilePickerPlatform.instance;
  final _SaveWindow window = _SaveWindow();
  FilePickerPlatform.instance = window;
  addTearDown(() => FilePickerPlatform.instance = original);
  return window;
}

Future<Directory> _freshFolder() async {
  final Directory root = await Directory.systemTemp.createTemp('fn_recovery');
  addTearDown(() => root.delete(recursive: true));
  return root;
}

RecoveryCopies _copiesOn({
  required RecoveryClipboard clipboard,
  required RecoveryClock clock,
}) {
  final RecoveryCopies copies = RecoveryCopies(
    clipboard: clipboard,
    clock: clock,
  );
  addTearDown(copies.dispose);
  return copies;
}

Future<void> _setLifecycle(AppLifecycleState state) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        SystemChannels.lifecycle.name,
        SystemChannels.lifecycle.codec.encodeMessage(state.toString()),
        (ByteData? reply) {},
      );
  await pumpEventQueue();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the text file holds the phrase in a clean layout', () async {
    final _SaveWindow window = _installSaveWindow();
    window.chosenFolder = await _freshFolder();
    final RecoveryCopies copies = _copiesOn(
      clipboard: _HeldClipboard(),
      clock: _StoppedClock(DateTime(2026, 12, 21, 9, 30)),
    );

    final RecoveryCopyOutcome outcome = await copies.saveText(
      words: _words,
      server: _server,
    );

    expect(outcome, RecoveryCopyOutcome.saved);
    final String file = utf8.decode(window.requests.single.bytes);
    expect(
      file.replaceAll('\r\n', ''),
      isNot(contains('\n')),
      reason: 'every line ends with a carriage return and a line feed',
    );
    expect(file.split('\r\n'), <String>[
      'FIELD NOTES',
      'Recovery phrase',
      '',
      '----------------------------------------',
      '',
      '   1  anchor         7  ribbon',
      '   2  willow         8  summit',
      '   3  pepper         9  hazel',
      '   4  canyon        10  pocket',
      '   5  violin        11  ember',
      '   6  maple         12  tidal',
      '',
      '----------------------------------------',
      '',
      'To paste, all 12 in order:',
      'anchor willow pepper canyon violin maple',
      'ribbon summit hazel pocket ember tidal',
      '',
      'Server  https://sync.example.com',
      'Saved   21 December 2026',
      '',
      'Keep this private. Anyone who has it can open your journal.',
      '',
      'To use it: Settings, Sync & storage, Restore with recovery phrase.',
      '',
    ]);
  });

  test('the picture shows every word under the Field Notes name', () async {
    final RecoveryPictureDrawing drawing = recoveryPictureDrawing(
      RecoveryCopyContent(
        words: _words,
        server: _server,
        savedOn: DateTime(2026, 12, 21),
      ),
    );

    final List<String> shown = drawing.shownTexts;
    expect(shown.first, 'field notes');
    expect(
      shown,
      containsAllInOrder(<String>['field notes', 'Recovery phrase']),
    );
    expect(shown, contains(_server));
    expect(shown, contains('21 December 2026'));
    final RecoveryPictureText title = drawing.texts.firstWhere(
      (RecoveryPictureText t) => t.text == 'Recovery phrase',
    );
    for (int index = 0; index < _words.length; index++) {
      final RecoveryPictureText number = drawing.texts.singleWhere(
        (RecoveryPictureText t) => t.text == '${index + 1}',
      );
      final RecoveryPictureText word = drawing.texts.singleWhere(
        (RecoveryPictureText t) => t.text == _words[index],
      );
      expect(word.baseline, closeTo(number.baseline, 0.01));
      expect(word.topLeft.dx, greaterThan(number.topLeft.dx));
      expect(word.topLeft.dy, greaterThan(title.topLeft.dy));
    }

    final _SaveWindow window = _installSaveWindow();
    window.chosenFolder = await _freshFolder();
    final RecoveryCopies copies = _copiesOn(
      clipboard: _HeldClipboard(),
      clock: _StoppedClock(DateTime(2026, 12, 21, 9, 30)),
    );
    final RecoveryCopyOutcome outcome = await copies.savePicture(
      words: _words,
      server: _server,
    );

    expect(outcome, RecoveryCopyOutcome.saved);
    final img.Image? picture = img.decodePng(window.requests.single.bytes);
    expect(picture, isNotNull);
    expect(picture!.width, greaterThanOrEqualTo(1000));
    final int seeThrough = picture
        .where((img.Pixel pixel) => pixel.a < pixel.maxChannelValue)
        .length;
    expect(seeThrough, 0);
  });

  test('a file is written only where the person chose', () async {
    final Directory root = await _freshFolder();
    final Directory chosen = Directory(p.join(root.path, 'chosen'))
      ..createSync();
    final PathProviderPlatform folders = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _AppFolders(root);
    addTearDown(() => PathProviderPlatform.instance = folders);
    final Directory systemTemp = Directory(p.join(root.path, 'system-temp'))
      ..createSync();
    final _SaveWindow window = _installSaveWindow();
    final RecoveryCopies copies = _copiesOn(
      clipboard: _HeldClipboard(),
      clock: _StoppedClock(DateTime(2026, 12, 21, 9, 30)),
    );

    final List<RecoveryCopyOutcome> outcomes = await IOOverrides.runZoned(
      () async {
        final List<RecoveryCopyOutcome> seen = <RecoveryCopyOutcome>[];
        for (final bool picture in <bool>[true, false]) {
          for (final Directory? place in <Directory?>[chosen, null]) {
            window.chosenFolder = place;
            seen.add(
              picture
                  ? await copies.savePicture(words: _words, server: _server)
                  : await copies.saveText(words: _words, server: _server),
            );
          }
        }
        return seen;
      },
      getSystemTempDirectory: () => systemTemp,
    );

    expect(outcomes, <RecoveryCopyOutcome>[
      RecoveryCopyOutcome.saved,
      RecoveryCopyOutcome.dismissed,
      RecoveryCopyOutcome.saved,
      RecoveryCopyOutcome.dismissed,
    ]);
    expect(
      window.requests.map((_SaveRequest r) => r.fileName).toList(),
      <String>[
        'Field Notes recovery phrase.png',
        'Field Notes recovery phrase.png',
        'Field Notes recovery phrase.txt',
        'Field Notes recovery phrase.txt',
      ],
    );
    expect(
      window.requests.map((_SaveRequest r) => r.mimeType).toList(),
      <String>['image/png', 'image/png', 'text/plain', 'text/plain'],
    );
    final List<String> written =
        root
            .listSync(recursive: true)
            .whereType<File>()
            .map((File f) => p.relative(f.path, from: root.path))
            .toList()
          ..sort();
    expect(written, <String>[
      p.join('chosen', 'Field Notes recovery phrase.png'),
      p.join('chosen', 'Field Notes recovery phrase.txt'),
    ]);
  });

  test('a copied phrase leaves the clipboard after a minute', () async {
    final _HeldClipboard clipboard = _HeldClipboard();
    final _StoppedClock clock = _StoppedClock(DateTime(2026, 12, 21, 9, 30));
    final RecoveryCopies copies = _copiesOn(clipboard: clipboard, clock: clock);

    expect(await copies.copy(words: _words), RecoveryCopyOutcome.saved);
    expect(clipboard.text, _phrase);
    await clock.pass(const Duration(seconds: 59));
    expect(clipboard.text, _phrase);
    await clock.pass(const Duration(seconds: 1));
    expect(clipboard.text, '');

    expect(await copies.copy(words: _words), RecoveryCopyOutcome.saved);
    clipboard.text = 'milk, eggs, bread';
    await clock.pass(const Duration(minutes: 1));
    expect(clipboard.text, 'milk, eggs, bread');
  });

  test('a copy left behind clears when the app returns', () async {
    final _HeldClipboard clipboard = _HeldClipboard();
    final _StoppedClock clock = _StoppedClock(DateTime(2026, 12, 21, 9, 30));
    final RecoveryCopies copies = _copiesOn(clipboard: clipboard, clock: clock);
    await _setLifecycle(AppLifecycleState.resumed);
    addTearDown(() => _setLifecycle(AppLifecycleState.resumed));

    await copies.copy(words: _words);
    await _setLifecycle(AppLifecycleState.paused);
    clipboard.readable = false;
    await clock.pass(const Duration(minutes: 1));
    expect(clipboard.text, _phrase);
    clipboard.readable = true;
    await _setLifecycle(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(clipboard.text, '');

    await copies.copy(words: _words);
    await _setLifecycle(AppLifecycleState.paused);
    clipboard.readable = false;
    clipboard.text = 'milk, eggs, bread';
    await clock.pass(const Duration(minutes: 1));
    clipboard.readable = true;
    await _setLifecycle(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(clipboard.text, 'milk, eggs, bread');
  });
}
