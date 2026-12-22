import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:field_notes/features/data/export_delivery.dart';
import 'package:field_notes/features/sync/recovery/recovery_copy_picture.dart';
import 'package:field_notes/features/sync/recovery/recovery_copy_text.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String recoveryFileBaseName = 'Field Notes recovery phrase';
const String recoveryPictureExtension = 'png';
const String recoveryTextExtension = 'txt';
const String recoveryPictureFileName =
    '$recoveryFileBaseName.$recoveryPictureExtension';
const String recoveryTextFileName =
    '$recoveryFileBaseName.$recoveryTextExtension';
const String recoverySaveDialogTitle = 'Save your recovery phrase';
const String recoveryPictureMime = 'image/png';
const String recoveryTextMime = 'text/plain';
const Duration recoveryClipboardLifetime = Duration(minutes: 1);

enum RecoveryCopyOutcome { saved, dismissed, failed }

typedef RecoverySaveDialog = Future<Uri?> Function({
  required String fileName,
  required Uint8List bytes,
  required String mimeType,
  required String extension,
});

RecoverySaveDialog systemRecoverySaveDialog({
  Future<WindowsOptions> Function() windowsOptions = _unownedDialog,
}) =>
    ({
      required String fileName,
      required Uint8List bytes,
      required String mimeType,
      required String extension,
    }) async => FilePicker.saveFile(
      dialogTitle: recoverySaveDialogTitle,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      type: FileType.custom,
      allowedExtensions: <String>[extension],
      windowsOptions: await windowsOptions(),
    );

Future<WindowsOptions> _unownedDialog() async => const WindowsOptions();

sealed class ClipboardReading {
  const ClipboardReading();
}

final class ClipboardHolds extends ClipboardReading {
  const ClipboardHolds(this.text);

  final String text;
}

final class ClipboardUnreadable extends ClipboardReading {
  const ClipboardUnreadable();
}

abstract interface class RecoveryClipboard {
  Future<void> write(String text);

  Future<ClipboardReading> read();

  Future<void> clear();
}

final class SystemRecoveryClipboard implements RecoveryClipboard {
  const SystemRecoveryClipboard({required this.platform});

  final TargetPlatform platform;

  @override
  Future<void> write(String text) =>
      Clipboard.setData(ClipboardData(text: text));

  @override
  Future<ClipboardReading> read() async {
    final bool readableNow = switch (platform) {
      TargetPlatform.android || TargetPlatform.iOS =>
        SchedulerBinding.instance.lifecycleState == AppLifecycleState.resumed,
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => true,
    };
    if (!readableNow) {
      return const ClipboardUnreadable();
    }
    try {
      final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
      return ClipboardHolds(data?.text ?? '');
    } on PlatformException {
      return const ClipboardUnreadable();
    }
  }

  @override
  Future<void> clear() => Clipboard.setData(const ClipboardData(text: ''));
}

abstract interface class RecoveryClock {
  DateTime now();

  Timer after(Duration delay, void Function() run);
}

final class SystemRecoveryClock implements RecoveryClock {
  const SystemRecoveryClock();

  @override
  DateTime now() => clock.now();

  @override
  Timer after(Duration delay, void Function() run) => Timer(delay, run);
}

final class RecoveryCopies {
  RecoveryCopies({
    required this.clipboard,
    RecoverySaveDialog? saveDialog,
    this.clock = const SystemRecoveryClock(),
  }) : saveDialog = saveDialog ?? systemRecoverySaveDialog();

  final RecoveryClipboard clipboard;
  final RecoverySaveDialog saveDialog;
  final RecoveryClock clock;

  _ClipboardWatch? _watch;

  Future<RecoveryCopyOutcome> savePicture({
    required List<String> words,
    required String server,
  }) async {
    final RecoveryCopyContent content = _content(words, server);
    final Uint8List png;
    try {
      png = await recoveryPicturePng(content);
    } on RecoveryPictureException {
      return RecoveryCopyOutcome.failed;
    }
    return _save(
      fileName: recoveryPictureFileName,
      bytes: png,
      mimeType: recoveryPictureMime,
      extension: recoveryPictureExtension,
    );
  }

  Future<RecoveryCopyOutcome> saveText({
    required List<String> words,
    required String server,
  }) {
    final RecoveryCopyContent content = _content(words, server);
    return _save(
      fileName: recoveryTextFileName,
      bytes: utf8.encode(recoveryCopyText(content)),
      mimeType: recoveryTextMime,
      extension: recoveryTextExtension,
    );
  }

  Future<RecoveryCopyOutcome> copy({required List<String> words}) async {
    final String phrase = recoveryPasteText(checkedRecoveryWords(words));
    _watch?.stop();
    _watch = null;
    try {
      await clipboard.write(phrase);
    } on Exception catch (error) {
      debugPrint('The recovery phrase was not copied: ${error.runtimeType}');
      return RecoveryCopyOutcome.failed;
    }
    final _ClipboardWatch watch = _ClipboardWatch(
      clipboard: clipboard,
      phrase: phrase,
      onDone: _forget,
    );
    _watch = watch;
    watch.start(clock.after(recoveryClipboardLifetime, watch.minuteEnded));
    return RecoveryCopyOutcome.saved;
  }

  void dispose() {
    _watch?.stop();
    _watch = null;
  }

  void _forget(_ClipboardWatch finished) {
    if (identical(_watch, finished)) {
      _watch = null;
    }
  }

  RecoveryCopyContent _content(List<String> words, String server) =>
      RecoveryCopyContent(words: words, server: server, savedOn: clock.now());

  Future<RecoveryCopyOutcome> _save({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String extension,
  }) async {
    try {
      final Uri? saved = await saveDialog(
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
        extension: extension,
      );
      return saved == null
          ? RecoveryCopyOutcome.dismissed
          : RecoveryCopyOutcome.saved;
    } on Exception catch (error) {
      debugPrint('The recovery copy was not saved: ${error.runtimeType}');
      return RecoveryCopyOutcome.failed;
    }
  }
}

final class _ClipboardWatch {
  _ClipboardWatch({
    required this.clipboard,
    required this.phrase,
    required this.onDone,
  });

  final RecoveryClipboard clipboard;
  final String phrase;
  final void Function(_ClipboardWatch) onDone;

  Timer? _minute;
  AppLifecycleListener? _backInFront;
  bool _stopped = false;
  bool _looking = false;

  void start(Timer minute) => _minute = minute;

  void minuteEnded() {
    _minute = null;
    unawaited(_look());
  }

  void stop() {
    _stopped = true;
    _minute?.cancel();
    _minute = null;
    _backInFront?.dispose();
    _backInFront = null;
  }

  Future<void> _look() async {
    if (_stopped || _looking) {
      return;
    }
    _looking = true;
    try {
      final ClipboardReading reading = await clipboard.read();
      if (_stopped) {
        return;
      }
      switch (reading) {
        case ClipboardHolds(:final String text) when text == phrase:
          await clipboard.clear();
          _finish();
        case ClipboardHolds():
          _finish();
        case ClipboardUnreadable():
          _waitUntilInFront();
      }
    } finally {
      _looking = false;
    }
  }

  void _waitUntilInFront() {
    _backInFront ??= AppLifecycleListener(
      onStateChange: (AppLifecycleState state) {
        if (state == AppLifecycleState.resumed) {
          unawaited(_look());
        }
      },
    );
  }

  void _finish() {
    stop();
    onDone(this);
  }
}

RecoveryCopies platformRecoveryCopies(TargetPlatform platform) =>
    RecoveryCopies(
      clipboard: SystemRecoveryClipboard(platform: platform),
      saveDialog: systemRecoverySaveDialog(
        windowsOptions: platform == TargetPlatform.windows
            ? dialogOwnedByAppWindow
            : _unownedDialog,
      ),
    );

final Provider<RecoveryCopies> recoveryCopiesProvider =
    Provider<RecoveryCopies>((Ref ref) {
      final RecoveryCopies copies = platformRecoveryCopies(
        defaultTargetPlatform,
      );
      ref.onDispose(copies.dispose);
      return copies;
    });
