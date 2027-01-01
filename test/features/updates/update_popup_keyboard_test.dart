import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/updates/updates.dart';
import 'package:field_notes/features/updates/ui/update_notes_surface.dart';
import 'package:field_notes/features/updates/update_controller.dart';
import 'package:field_notes/features/updates/update_providers.dart';
import 'package:field_notes/state/installed_app_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/update_overrides.dart';

const Size _desktopWindow = Size(1280, 800);
const Key _openerKey = ValueKey<String>('update-notes-opener');
final DateTime _checkedAt = DateTime(2026, 10, 10, 9);

final ReleaseInfo _release = ReleaseInfo(
  version: AppVersion.tryParse('1.13.0')!,
  tag: 'v1.13.0',
  publishedAt: DateTime(2026, 10, 9, 12),
  notes: ReleaseNotes(
    intro: 'The meadow grows on the land you choose.',
    groups: <ReleaseNoteGroup>[
      ReleaseNoteGroup(
        title: 'New',
        items: <String>['Pick each year’s meadow.'],
      ),
    ],
  ),
  pageUrl: Uri.parse(
    'https://github.com/SatanshuMishra/field-notes/releases/tag/v1.13.0',
  ),
  assets: <ReleaseAsset>[
    ReleaseAsset(
      name: 'field-notes-1.13.0-macos.dmg',
      url: Uri.parse('https://github.com/a/field-notes-1.13.0-macos.dmg'),
      size: 39845888,
    ),
  ],
);

final class _CountingUpdates extends UpdateController {
  _CountingUpdates(this._initial);

  final UpdateStatus _initial;
  int installs = 0;

  @override
  UpdateStatus build() => _initial;

  @override
  Future<void> check() async {}

  @override
  Future<void> install() async {
    installs++;
  }

  void emit(UpdateStatus status) => state = status;
}

Future<void> _pumpOpener(WidgetTester tester, _CountingUpdates updates) async {
  tester.view.physicalSize = _desktopWindow;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...updateQuietOverrides(),
        installedAppProvider.overrideWith(
          (Ref ref) async => const InstalledApp(version: '1.12.0'),
        ),
        updateControllerProvider.overrideWith(() => updates),
        updateRouteProvider.overrideWith(
          (Ref ref) async => InstallRoute.restartInPlace,
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: TargetPlatform.macOS),
        home: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? child) =>
              Scaffold(
                body: Center(
                  child: StickerButton(
                    key: _openerKey,
                    label: 'Read the changelog',
                    onPressed: () =>
                        showUpdateNotes(context, ref, newVersion: true),
                  ),
                ),
              ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

bool _focusInside(Key key) {
  final BuildContext? focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) {
    return false;
  }
  if (focused.widget.key == key) {
    return true;
  }
  bool inside = false;
  focused.visitAncestorElements((Element ancestor) {
    inside = ancestor.widget.key == key;
    return !inside;
  });
  return inside;
}

Future<void> _openFromKeyboard(WidgetTester tester) async {
  if (!_focusInside(_openerKey)) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  expect(_focusInside(_openerKey), isTrue);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
  expect(find.byKey(updateNotesPanelKey), findsOneWidget);
}

void main() {
  testWidgets('focus starts on Update and Tab stays inside the pop-up', (
    WidgetTester tester,
  ) async {
    final _CountingUpdates updates = _CountingUpdates(
      UpdateAvailable(_release, _checkedAt),
    );
    await _pumpOpener(tester, updates);
    await _openFromKeyboard(tester);

    expect(_focusInside(updateNotesActionKey), isTrue);
    for (int press = 1; press <= 6; press++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_focusInside(updateNotesPanelKey), isTrue, reason: 'Tab $press');
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('Enter and Space press Update', (WidgetTester tester) async {
    final _CountingUpdates updates = _CountingUpdates(
      UpdateAvailable(_release, _checkedAt),
    );
    await _pumpOpener(tester, updates);

    await _openFromKeyboard(tester);
    expect(_focusInside(updateNotesActionKey), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(updates.installs, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(updateNotesPanelKey), findsNothing);

    await _openFromKeyboard(tester);
    expect(_focusInside(updateNotesActionKey), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(updates.installs, 2);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    'Esc closes only when nothing is running and focus returns to the opener',
    (WidgetTester tester) async {
      final _CountingUpdates updates = _CountingUpdates(
        UpdateAvailable(_release, _checkedAt),
      );
      await _pumpOpener(tester, updates);

      await _openFromKeyboard(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(updateNotesPanelKey), findsNothing);
      expect(_focusInside(_openerKey), isTrue);

      await _openFromKeyboard(tester);
      updates.emit(UpdateDownloading(_release, 0.42));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(updateNotesPanelKey), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
