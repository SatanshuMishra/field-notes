import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/crypto/device_keys.dart';
import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/crypto/recovery_phrase.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/data/sync/enrolment/restore_service.dart';
import 'package:field_notes/data/sync/relay_client.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/settings/sections/sync_storage_section.dart';
import 'package:field_notes/features/sync/recovery/recovery_copy_text.dart'
    hide recoveryWordCount;
import 'package:field_notes/features/sync/ui/pairing_word_fields.dart';
import 'package:field_notes/features/sync/ui/restore_flow.dart';
import 'package:field_notes/features/sync/ui/server_address_field.dart';
import 'package:field_notes/features/sync/ui/start_sync_flow.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sync_protocol/sync_protocol.dart';

import '../../../support/sync_overrides.dart';
import '../../settings/support/fake_settings_repository.dart';

const Size _phone = Size(384, 832);
const Size _desktop = Size(1280, 800);

final Uint8List _seed = Uint8List.fromList(<int>[
  for (int index = 0; index < 16; index++) index * 13 + 5,
]);

class _Host {
  late BuildContext context;
}

final class _RecordingRelay {
  final List<Uri> baseUrls = <Uri>[];
  final List<http.Request> requests = <http.Request>[];

  RelayClient call(Uri baseUrl, DeviceKeys? device) {
    baseUrls.add(baseUrl);
    return RelayClient(
      baseUrl: baseUrl,
      device: device,
      client: MockClient((http.Request request) async {
        requests.add(request);
        return http.Response('', 404);
      }),
    );
  }
}

List<String> get _phraseWords => normalizeWords(encodeRecoveryPhrase(_seed));

void _useSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _onPlatform(
  TargetPlatform platform,
  Future<void> Function() body,
) async {
  debugDefaultTargetPlatformOverride = platform;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

Future<void> _openRestore(
  WidgetTester tester, {
  required TargetPlatform platform,
  List<Override> overrides = const <Override>[],
}) async {
  _useSurface(tester, platform == TargetPlatform.android ? _phone : _desktop);
  final _Host host = _Host();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        for (final Override base in syncOffOverrides())
          if (overrides.every(
            (Override replacement) => replacement.origin != base.origin,
          ))
            base,
        ...overrides,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform),
        home: Builder(
          builder: (BuildContext context) {
            host.context = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  unawaited(
    showSyncFlow<bool>(
      host.context,
      builder: (BuildContext _) => const RestoreFlow(),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _addressInput => find.descendant(
  of: find.byType(ServerAddressField),
  matching: find.byType(EditableText),
);

Finder get _wordInputs => find.descendant(
  of: find.byType(PairingWordFields),
  matching: find.byType(EditableText),
);

List<String> _boxes(WidgetTester tester) => <String>[
  for (final EditableText box in tester.widgetList<EditableText>(_wordInputs))
    box.controller.text,
];

bool _restoreIsOn(WidgetTester tester) =>
    switch (tester.widget(find.byKey(restoreConfirmKey))) {
      final Pressable button => button.onPressed != null,
      final StickerButton button => button.onPressed != null,
      final Widget other => throw StateError(
        'Restore is drawn by ${other.runtimeType}',
      ),
    };

void main() {
  testWidgets('the phrase pasted from the text file fills every box', (
    WidgetTester tester,
  ) async {
    final List<String> words = _phraseWords;
    expect(words, hasLength(recoveryWordCount));
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.macOS,
    ]) {
      for (final String lineBreak in <String>['\n', recoveryTextLineEnding]) {
        await _onPlatform(platform, () async {
          final String reason = '$platform ${jsonEncode(lineBreak)}';
          await _openRestore(tester, platform: platform);
          expect(_wordInputs, findsNWidgets(recoveryWordCount));
          await tester.enterText(_addressInput, 'sync.example.com');
          await tester.pump();
          expect(_restoreIsOn(tester), isFalse, reason: reason);

          final String fromTextFile =
              '${recoveryPasteText(words.sublist(0, recoveryColumnLength))}'
              '$lineBreak'
              '${recoveryPasteText(words.sublist(recoveryColumnLength))}'
              '$lineBreak';
          await tester.enterText(_wordInputs.first, fromTextFile);
          await tester.pump();

          expect(_boxes(tester), words, reason: reason);
          expect(_restoreIsOn(tester), isTrue, reason: reason);
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
  });

  testWidgets('restore sends the typed address and phrase', (
    WidgetTester tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final AppDatabase database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final _RecordingRelay relay = _RecordingRelay();
    final RestoreService service = RestoreService(
      database: database,
      keyStore: KeyStore(MemorySecureValues()),
      clientFor: relay.call,
      deviceName: () async => 'Test device',
    );
    final List<String> words = _phraseWords;

    await _onPlatform(TargetPlatform.macOS, () async {
      await _openRestore(
        tester,
        platform: TargetPlatform.macOS,
        overrides: <Override>[
          restoreServiceProvider.overrideWithValue(service),
        ],
      );
      await tester.enterText(_addressInput, 'sync.example.com');
      for (int index = 0; index < words.length; index++) {
        await tester.enterText(_wordInputs.at(index), words[index]);
      }
      await tester.pump();
      expect(_restoreIsOn(tester), isTrue);

      await tester.tap(find.byKey(restoreConfirmKey));
      await tester.runAsync(() async {
        final DateTime until = DateTime.now().add(const Duration(seconds: 5));
        while (relay.requests.isEmpty && DateTime.now().isBefore(until)) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();

      expect(relay.baseUrls, <Uri>[Uri.parse('https://sync.example.com')]);
      expect(relay.requests, isNotEmpty);
      final http.Request challenge = relay.requests.first;
      expect(challenge.url.toString(), startsWith('https://sync.example.com'));
      final RestoreChallengeRequest sent = RestoreChallengeRequest.fromJson(
        jsonDecode(challenge.body) as Map<String, Object?>,
      );
      expect(
        sent.recoverySignPublicKey,
        RecoveryKeys.fromSeed(decodeRecoveryPhrase(words.join(' ')))
            .signKeyPair
            .publicKey,
      );
      expect(find.byType(RestoreFlow), findsOneWidget);
      expect(find.byType(SyncFlowError), findsOneWidget);
    });
  });

  testWidgets('changing the address in settings uses the same field', (
    WidgetTester tester,
  ) async {
    await _onPlatform(TargetPlatform.macOS, () async {
      _useSurface(tester, const Size(1400, 2600));
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: <Override>[
            settingsRepositoryProvider.overrideWithValue(
              FakeSettingsRepository(),
            ),
            ...syncOnOverrides(
              status: SyncedStatus(DateTime.utc(2026, 12, 21, 9)),
              address: 'https://sync.example.com/',
            ),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: fieldNotesTheme(platform: TargetPlatform.macOS),
            home: Scaffold(
              body: SingleChildScrollView(
                child: SyncStorageSection(
                  settings: AppSettings.defaults,
                  onFeedback: (String _) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(changeLabel).first);
      await tester.pumpAndSettle();

      final Finder flow = find.byType(ChangeServerAddressFlow);
      expect(flow, findsOneWidget);
      final Finder field = find.descendant(
        of: flow,
        matching: find.byType(ServerAddressField),
      );
      expect(field, findsOneWidget);
      expect(
        find.descendant(of: field, matching: find.text(serverAddressPrefix)),
        findsOneWidget,
      );
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: field, matching: find.byType(EditableText)),
            )
            .controller
            .text,
        'sync.example.com',
      );
    });
  });
}
