import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/crypto/sodium_loader.dart';
import 'package:field_notes/data/updates/release_download.dart';
import 'package:field_notes/data/updates/release_verifier.dart';
import 'package:field_notes/data/updates/windows_processor.dart';
import 'package:field_notes/data/updates/windows_update_installer.dart';
import 'package:field_notes/domain/updates/updates.dart';
import 'package:field_notes/features/settings/sections/about_section.dart';
import 'package:field_notes/features/updates/update_controller.dart';
import 'package:field_notes/features/updates/update_providers.dart';
import 'package:field_notes/state/installed_app_provider.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sodium/sodium.dart';

import '../../features/settings/support/fake_settings_repository.dart';
import '../../support/update_overrides.dart';

const String _x64Name = 'field-notes-1.17.0-windows-x64-setup.exe';
const String _armName = 'field-notes-1.17.0-windows-arm64-setup.exe';
const String _downloads =
    'https://github.com/SatanshuMishra/field-notes/releases/download/v1.17.0/';
const int _megabyte = 1024 * 1024;
const int _x64Size = 48 * _megabyte;
const int _armSize = 53 * _megabyte;
const int _x64NativeMachine = 0x8664;

final class _Pc {
  const _Pc(this.description, this.readNativeMachine);

  final String description;
  final NativeMachineReading readNativeMachine;
}

int? _armMachine() => arm64NativeMachine;

int? _x64Machine() => _x64NativeMachine;

int? _unreadableMachine() => null;

const List<_Pc> _armPcs = <_Pc>[
  _Pc('an ARM PC running the x64 app', _armMachine),
  _Pc('an ARM PC running the ARM app', _armMachine),
];

const List<_Pc> _otherPcs = <_Pc>[
  _Pc('an x64 PC', _x64Machine),
  _Pc('a PC whose processor cannot be read', _unreadableMachine),
];

Uri _github(String name) => Uri.parse('$_downloads$name');

List<int> _setupBytes(int seed) =>
    List<int>.generate(2048, (int index) => (index * 31 + seed) % 256);

ReleaseInfo _release({required bool withArm}) => ReleaseInfo(
  version: AppVersion.tryParse('1.17.0')!,
  tag: 'v1.17.0',
  publishedAt: DateTime.utc(2026, 12, 18, 9),
  notes: ReleaseNotes.empty,
  pageUrl: Uri.parse(
    'https://github.com/SatanshuMishra/field-notes/releases/tag/v1.17.0',
  ),
  assets: <ReleaseAsset>[
    ReleaseAsset(name: _x64Name, url: _github(_x64Name), size: _x64Size),
    if (withArm)
      ReleaseAsset(name: _armName, url: _github(_armName), size: _armSize),
    ReleaseAsset(
      name: releaseSumsName,
      url: _github(releaseSumsName),
      size: 180,
    ),
    ReleaseAsset(
      name: releaseSignatureName,
      url: _github(releaseSignatureName),
      size: 89,
    ),
  ],
);

final class _Publisher {
  _Publisher() : _pair = loadSodium().crypto.sign.keyPair();

  final KeyPair _pair;

  ReleaseVerifier get verifier => ReleaseVerifier(_pair.publicKey);

  Map<Uri, List<int>> files() {
    final Map<String, List<int>> setups = <String, List<int>>{
      _x64Name: _setupBytes(7),
      _armName: _setupBytes(11),
    };
    final List<int> sums = utf8.encode(
      <String>[
        for (final MapEntry<String, List<int>> setup in setups.entries)
          '${sha256.convert(setup.value)}  ${setup.key}\n',
      ].join(),
    );
    final String signature = base64.encode(
      loadSodium().crypto.sign.detached(
        message: Uint8List.fromList(sums),
        secretKey: _pair.secretKey,
      ),
    );
    return <Uri, List<int>>{
      for (final MapEntry<String, List<int>> setup in setups.entries)
        _github(setup.key): setup.value,
      _github(releaseSumsName): sums,
      _github(releaseSignatureName): utf8.encode('$signature\n'),
    };
  }

  void dispose() => _pair.dispose();
}

final class _Update {
  _Update(this.root, this.publisher);

  final Directory root;
  final _Publisher publisher;
  final List<String> downloaded = <String>[];
  final List<String> started = <String>[];

  Future<void> run(ReleaseInfo release, {required bool windowsOnArm}) async {
    final Map<Uri, List<int>> files = publisher.files();
    final MockClient client = MockClient((http.Request request) async {
      final List<int>? body = files[request.url];
      if (body == null) {
        return http.Response('', 404);
      }
      downloaded.add(request.url.pathSegments.last);
      return http.Response.bytes(body, 200);
    });
    final WindowsUpdateInstaller installer = WindowsUpdateInstaller(
      downloader: ReleaseDownloader(
        client: client,
        verifier: publisher.verifier,
        progressInterval: Duration.zero,
      ),
      makeTempDirectory: () => root.createTemp('field-notes-update-'),
      startDetached: (String executable, List<String> arguments) async =>
          started.add(p.basename(executable)),
      requestExit: () async {},
      splashDelay: Duration.zero,
      windowsOnArm: windowsOnArm,
    );
    await installer.install(release).drain<void>();
  }

  List<String> get setupsDownloaded => <String>[
    for (final String name in downloaded)
      if (name.endsWith('-setup.exe')) name,
  ];
}

bool _windowsOnArm(NativeMachineReading readNativeMachine) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      nativeMachineReadingProvider.overrideWithValue(readNativeMachine),
    ],
  );
  addTearDown(container.dispose);
  return container.read(windowsOnArmProvider);
}

final class _Downloading extends UpdateController {
  _Downloading(this._status);

  final UpdateStatus _status;

  @override
  UpdateStatus build() => _status;

  @override
  Future<void> check() async {}

  @override
  Future<void> install() async {}
}

Future<void> _pumpAbout(
  WidgetTester tester, {
  required ReleaseInfo release,
  required NativeMachineReading readNativeMachine,
}) async {
  tester.view.physicalSize = const Size(1140, 726);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
        ...updateQuietOverrides(),
        installedAppProvider.overrideWith(
          (Ref ref) async => const InstalledApp(version: '1.16.0'),
        ),
        updateControllerProvider.overrideWith(
          () => _Downloading(UpdateDownloading(release, 0.5)),
        ),
        updateRouteProvider.overrideWith(
          (Ref ref) async => InstallRoute.restartInPlace,
        ),
        nativeMachineReadingProvider.overrideWithValue(readNativeMachine),
      ],
      child: MaterialApp(
        theme: fieldNotesTheme(platform: TargetPlatform.windows),
        home: Material(
          child: SingleChildScrollView(
            child: SizedBox(
              width: 680,
              child: AboutSection(onFeedback: (String _) {}),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late Directory root;
  late _Publisher publisher;

  setUp(() {
    root = Directory.systemTemp.createTempSync('windows_arm_update_test');
    publisher = _Publisher();
  });

  tearDown(() {
    publisher.dispose();
    root.deleteSync(recursive: true);
  });

  testWidgets('an ARM PC downloads the ARM installer', (
    WidgetTester tester,
  ) async {
    final ReleaseInfo release = _release(withArm: true);
    for (final _Pc pc in _armPcs) {
      final _Update update = _Update(root, publisher);
      await tester.runAsync(
        () => update.run(
          release,
          windowsOnArm: _windowsOnArm(pc.readNativeMachine),
        ),
      );
      expect(update.setupsDownloaded, <String>[
        _armName,
      ], reason: pc.description);
      expect(update.started, <String>[_armName], reason: pc.description);

      await _pumpAbout(
        tester,
        release: release,
        readNativeMachine: pc.readNativeMachine,
      );
      expect(
        find.textContaining('50% of 53 MB'),
        findsOneWidget,
        reason: pc.description,
      );
      expect(
        find.textContaining('48 MB'),
        findsNothing,
        reason: pc.description,
      );
    }
  });

  test('an ARM PC takes the x64 installer when there is no ARM one', () async {
    final _Update update = _Update(root, publisher);
    await update.run(
      _release(withArm: false),
      windowsOnArm: _windowsOnArm(_armMachine),
    );
    expect(update.setupsDownloaded, <String>[_x64Name]);
    expect(update.started, <String>[_x64Name]);
  });

  test('other PCs keep the x64 installer', () async {
    final ReleaseInfo release = _release(withArm: true);
    for (final _Pc pc in _otherPcs) {
      final _Update update = _Update(root, publisher);
      await update.run(
        release,
        windowsOnArm: _windowsOnArm(pc.readNativeMachine),
      );
      expect(update.setupsDownloaded, <String>[
        _x64Name,
      ], reason: pc.description);
      expect(update.started, <String>[_x64Name], reason: pc.description);
    }
  });
}
