import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/sync/enrolment/enrolment_service.dart';
import 'package:field_notes/features/sync/recovery/recovery_copies.dart';
import 'package:field_notes/features/sync/ui/recovery_phrase_check.dart';
import 'package:field_notes/features/sync/ui/start_sync_flow.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/sync_overrides.dart';

const Size _phone = Size(384, 832);
const int _pollLimit = 250;
const Duration _pollStep = Duration(milliseconds: 20);
const Duration _frameStep = Duration(milliseconds: 50);

final class _SaveDialog {
  _SaveDialog({required this.chooses, this.refusesWrite = false});

  final bool chooses;
  final bool refusesWrite;
  final List<String> asked = <String>[];

  Future<Uri?> call({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String extension,
  }) async {
    asked.add(fileName);
    if (refusesWrite) {
      throw FileSystemException('Access is denied', '/protected/$fileName');
    }
    return chooses ? Uri.file('/saved/$fileName') : null;
  }
}

final class _Started {
  bool? result;
  bool closed = false;
}

Future<_Started> _openRecoveryPage(
  WidgetTester tester, {
  required AppDatabase database,
  required _SaveDialog saveDialog,
}) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final _Started started = _Started();
  late BuildContext host;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        for (final Override override in syncOffOverrides())
          if (override.origin != enrolmentServiceProvider) override,
        enrolmentServiceProvider.overrideWithValue(
          stubRelayEnrolment(database, random: Random(3)),
        ),
        recoveryCopiesProvider.overrideWithValue(
          RecoveryCopies(
            clipboard: const SystemRecoveryClipboard(
              platform: TargetPlatform.android,
            ),
            saveDialog: saveDialog.call,
          ),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: TargetPlatform.android),
        home: Builder(
          builder: (BuildContext context) {
            host = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    ),
  );
  unawaited(
    showSyncFlow<bool>(
      host,
      builder: (BuildContext _) => const StartSyncFlow(),
    ).then((bool? result) {
      started.result = result;
      started.closed = true;
    }),
  );
  await tester.pumpAndSettle();
  await tester.enterText(
    _field(serverAddressLabel),
    'https://sync.example.com',
  );
  await tester.enterText(_field(inviteCodeLabel), 'ABCD-EFGH-JKMN-PQ23');
  await tester.pump();
  await tester.tap(find.byKey(startSyncContinueKey));
  await _until(
    tester,
    () => find.text(recoveryPhraseTitle).evaluate().isNotEmpty,
  );
  return started;
}

Finder _field(String label) => find
    .descendant(
      of: find
          .ancestor(of: find.text(label), matching: find.byType(Column))
          .first,
      matching: find.byType(EditableText),
    )
    .first;

Future<void> _until(WidgetTester tester, bool Function() reached) async {
  for (int poll = 0; poll < _pollLimit && !reached(); poll++) {
    await tester.runAsync(() => Future<void>.delayed(_pollStep));
    await tester.pump(_frameStep);
  }
  expect(reached(), isTrue, reason: 'the condition never held');
}

Future<bool> _syncOn(WidgetTester tester, AppDatabase database) async =>
    await tester.runAsync(
      () => readSyncState(database, SyncStateKeys.syncEnabled),
    ) ==
    syncEnabledValue;

AppDatabase _database(WidgetTester tester) {
  final AppDatabase database = AppDatabase(NativeDatabase.memory());
  addTearDown(() => tester.runAsync(database.close));
  return database;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('a saved copy lets a person go on', (WidgetTester tester) async {
    final AppDatabase database = _database(tester);
    final _SaveDialog saveDialog = _SaveDialog(chooses: true);
    final _Started started = await _openRecoveryPage(
      tester,
      database: database,
      saveDialog: saveDialog,
    );
    expect(await _syncOn(tester, database), isFalse);

    await tester.tap(find.byKey(savePictureKey));
    await _until(
      tester,
      () => find.text(pictureSavedMessage).evaluate().isNotEmpty,
    );
    expect(saveDialog.asked, <String>[recoveryPictureFileName]);
    expect(await _syncOn(tester, database), isFalse);

    await tester.tap(find.byKey(recoveryContinueKey));
    await _until(tester, () => started.closed);

    expect(started.result, isTrue);
    expect(find.text(checkPhraseTitle), findsNothing);
    expect(await _syncOn(tester, database), isTrue);
  });

  testWidgets('without a saved copy the two words are still asked', (
    WidgetTester tester,
  ) async {
    for (final bool openedTheDialog in <bool>[false, true]) {
      final AppDatabase database = _database(tester);
      final _SaveDialog saveDialog = _SaveDialog(chooses: false);
      final _Started started = await _openRecoveryPage(
        tester,
        database: database,
        saveDialog: saveDialog,
      );
      if (openedTheDialog) {
        await tester.tap(find.byKey(savePictureKey));
        await _until(tester, () => saveDialog.asked.isNotEmpty);
        await tester.pumpAndSettle();
        expect(find.byKey(recoveryCopyStatusKey), findsNothing);
      }

      await tester.tap(find.byKey(recoveryContinueKey));
      await tester.pumpAndSettle();

      final String reason = openedTheDialog ? 'dialog closed' : 'nothing saved';
      expect(find.text(checkPhraseTitle), findsOneWidget, reason: reason);
      expect(started.closed, isFalse, reason: reason);
      expect(await _syncOn(tester, database), isFalse, reason: reason);
    }
  });

  testWidgets('a save the system refuses leaves the page usable', (
    WidgetTester tester,
  ) async {
    final AppDatabase database = _database(tester);
    final _SaveDialog saveDialog = _SaveDialog(
      chooses: true,
      refusesWrite: true,
    );
    final _Started started = await _openRecoveryPage(
      tester,
      database: database,
      saveDialog: saveDialog,
    );

    await tester.tap(find.byKey(savePictureKey));
    await _until(
      tester,
      () => find.text(pictureFailedMessage).evaluate().isNotEmpty,
    );
    await tester.tap(find.byKey(saveTextFileKey));
    await _until(
      tester,
      () => find.text(textFileFailedMessage).evaluate().isNotEmpty,
    );
    expect(saveDialog.asked, <String>[
      recoveryPictureFileName,
      recoveryTextFileName,
    ]);

    await tester.tap(find.byKey(recoveryContinueKey));
    await tester.pumpAndSettle();

    expect(find.text(checkPhraseTitle), findsOneWidget);
    expect(started.closed, isFalse);
    expect(await _syncOn(tester, database), isFalse);
  });
}
