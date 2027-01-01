import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/updates/updates.dart';
import 'package:field_notes/features/updates/ui/update_notes_surface.dart';
import 'package:field_notes/features/updates/update_controller.dart';
import 'package:field_notes/features/updates/update_providers.dart';
import 'package:field_notes/features/updates/update_wording.dart';
import 'package:field_notes/state/installed_app_provider.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/update_overrides.dart';

const Size _desktopWindow = Size(1280, 800);
const Size _phoneWindow = Size(384, 832);
const int _macAssetBytes = 39845888;
const int _androidAssetBytes = 42991616;
const int _mousePointerId = 41;
const int _mouseDevice = 1;
const double _tolerance = 0.5;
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
      size: _macAssetBytes,
    ),
    ReleaseAsset(
      name: 'field-notes-1.13.0-android.apk',
      url: Uri.parse('https://github.com/a/field-notes-1.13.0-android.apk'),
      size: _androidAssetBytes,
    ),
  ],
);

final UpdateStatus _preparing = UpdateDownloading(
  _release,
  null,
  stage: DownloadStage.preparing,
);
final UpdateStatus _downloading = UpdateDownloading(_release, 0.42);
final UpdateStatus _verifying = UpdateDownloading(
  _release,
  0.42,
  stage: DownloadStage.verifying,
);
final UpdateStatus _failed = UpdateAvailable(
  _release,
  _checkedAt,
  lastFailure: InstallFailure.network,
);

final class _FixedUpdates extends UpdateController {
  _FixedUpdates(this._initial);

  final UpdateStatus _initial;

  @override
  UpdateStatus build() => _initial;

  @override
  Future<void> check() async {}

  @override
  Future<void> install() async {}

  void emit(UpdateStatus status) => state = status;
}

Future<void> _pumpAlone(
  WidgetTester tester, {
  required _FixedUpdates updates,
  required bool phone,
  bool still = false,
}) async {
  tester.view.physicalSize = phone ? _phoneWindow : _desktopWindow;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...updateQuietOverrides(),
        installedAppProvider.overrideWith(
          (Ref ref) async => const InstalledApp(version: '1.12.0'),
        ),
        updateControllerProvider.overrideWith(() => updates),
        updateRouteProvider.overrideWith(
          (Ref ref) async => phone
              ? InstallRoute.systemInstaller
              : InstallRoute.restartInPlace,
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(
          platform: phone ? TargetPlatform.android : TargetPlatform.macOS,
        ),
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: Scaffold(
          body: phone
              ? const UpdateNotesSheet(newVersion: true)
              : const UpdateNotesPanel(newVersion: true),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Finder _inAction(Finder matching) =>
    find.descendant(of: find.byKey(updateNotesActionKey), matching: matching);

String? _note(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(updateNotesNoteKey)).data;

double _fillShare(WidgetTester tester) =>
    tester.getSize(find.byKey(updateNotesProgressKey)).width /
    tester.getSize(find.byKey(updateNotesActionKey)).width;

Future<void> _show(
  WidgetTester tester,
  _FixedUpdates updates,
  UpdateStatus status,
) async {
  updates.emit(status);
  await tester.pump();
  await tester.pump();
}

Future<void> _expectEachStep(
  WidgetTester tester,
  _FixedUpdates updates, {
  required String sizeText,
}) async {
  final FieldNotesColors colors = FieldNotesColors.light;

  await _show(tester, updates, _preparing);
  expect(_inAction(find.text('Getting ready')), findsOneWidget);
  expect(_inAction(find.byType(CircularProgressIndicator)), findsOneWidget);
  expect(_note(tester), 'Getting the update ready. This takes a few seconds.');

  await _show(tester, updates, _downloading);
  expect(_inAction(find.text('Downloading 42%')), findsWidgets);
  expect(_inAction(find.byType(CircularProgressIndicator)), findsNothing);
  expect(_fillShare(tester), closeTo(0.42, 0.005));
  final DecoratedBox fill = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: find.byKey(updateNotesProgressKey),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );
  expect(
    (fill.decoration as BoxDecoration).color?.toARGB32(),
    Palette.coral.toARGB32(),
  );
  expect(
    _note(tester),
    'Downloading $sizeText. Keep Field Notes open; your journal is safe.',
  );

  await _show(tester, updates, _verifying);
  expect(_inAction(find.text('Checking the download')), findsOneWidget);
  expect(_inAction(find.byType(CircularProgressIndicator)), findsOneWidget);
  expect(_note(tester), 'Checking the download, then Field Notes restarts.');

  await _show(tester, updates, _failed);
  expect(_inAction(find.text('Try again')), findsOneWidget);
  expect(_note(tester), installFailureText(InstallFailure.network));
  expect(
    tester
        .widget<Text>(find.byKey(updateNotesNoteKey))
        .style
        ?.color
        ?.toARGB32(),
    colors.accentInk.toARGB32(),
  );
}

Future<TestGesture> _mouse(WidgetTester tester) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
    pointer: _mousePointerId,
  );
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await tester.pump();
  return mouse;
}

Future<MouseCursor?> _cursorOver(
  WidgetTester tester,
  TestGesture mouse,
  Key key,
) async {
  await mouse.moveTo(tester.getCenter(find.byKey(key)));
  await tester.pump();
  return RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(
    _mouseDevice,
  );
}

void main() {
  testWidgets('the Update button shows each step in place', (
    WidgetTester tester,
  ) async {
    final _FixedUpdates updates = _FixedUpdates(
      UpdateAvailable(_release, _checkedAt),
    );
    await _pumpAlone(tester, updates: updates, phone: false);
    expect(find.byKey(updateNotesPanelKey), findsOneWidget);
    await _expectEachStep(tester, updates, sizeText: '38 MB');
  });

  testWidgets('the phone sheet shows the same steps', (
    WidgetTester tester,
  ) async {
    final _FixedUpdates updates = _FixedUpdates(
      UpdateAvailable(_release, _checkedAt),
    );
    await _pumpAlone(tester, updates: updates, phone: true);
    expect(find.byKey(updateNotesSheetKey), findsOneWidget);
    await _expectEachStep(tester, updates, sizeText: '41 MB');
  });

  testWidgets('the downloading label sits level across the fill', (
    WidgetTester tester,
  ) async {
    for (final bool phone in <bool>[true, false]) {
      final _FixedUpdates updates = _FixedUpdates(
        UpdateAvailable(_release, _checkedAt),
      );
      await _pumpAlone(tester, updates: updates, phone: phone);
      await _show(tester, updates, _downloading);
      final String where = phone ? 'phone sheet' : 'desktop panel';

      final List<Rect> labels = <Rect>[
        for (final Element label in _inAction(
          find.text('Downloading 42%'),
        ).evaluate())
          tester.getRect(find.byElementPredicate((Element e) => e == label)),
      ];
      expect(labels, hasLength(2), reason: where);
      expect(
        labels.first.center.dy,
        closeTo(labels.last.center.dy, _tolerance),
        reason: '$where track and fill labels at different heights',
      );
      expect(
        labels.first.height,
        closeTo(labels.last.height, _tolerance),
        reason: where,
      );

      final Rect action = tester.getRect(find.byKey(updateNotesActionKey));
      final Rect track = tester.getRect(
        find
            .descendant(
              of: find.byKey(updateNotesActionKey),
              matching: find.byType(DecoratedBox),
            )
            .at(1),
      );
      expect(
        track.height,
        closeTo(action.height, _tolerance),
        reason: '$where track shorter than the button',
      );
    }
  });

  testWidgets('each step is announced and the busy button is not pressable', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final _FixedUpdates updates = _FixedUpdates(_preparing);
    await _pumpAlone(tester, updates: updates, phone: false);

    expect(
      tester.getSemantics(find.byKey(updateNotesActionKey)),
      isSemantics(
        label: 'Getting ready',
        isLiveRegion: true,
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );

    await _show(tester, updates, _downloading);
    expect(
      tester.getSemantics(find.byKey(updateNotesActionKey)),
      isSemantics(
        label: 'Downloading 42%',
        value: '42 percent',
        isLiveRegion: true,
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
    expect(
      tester.getSemantics(find.byKey(updateNotesNoteKey)),
      isSemantics(isLiveRegion: true),
    );

    await _show(tester, updates, _failed);
    expect(
      tester.getSemantics(find.byKey(updateNotesActionKey)),
      isSemantics(
        label: 'Try again',
        isLiveRegion: true,
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets(
    'busy controls show the progress cursor and enabled ones the pointer',
    (WidgetTester tester) async {
      final _FixedUpdates updates = _FixedUpdates(
        UpdateAvailable(_release, _checkedAt),
      );
      await _pumpAlone(tester, updates: updates, phone: false);
      final TestGesture mouse = await _mouse(tester);

      for (final Key control in <Key>[
        updateNotesActionKey,
        updateNotesLaterKey,
        updateNotesCloseKey,
      ]) {
        expect(
          await _cursorOver(tester, mouse, control),
          SystemMouseCursors.click,
          reason: '$control',
        );
      }

      await _show(tester, updates, _downloading);
      expect(
        await _cursorOver(tester, mouse, updateNotesActionKey),
        SystemMouseCursors.progress,
      );
    },
  );

  testWidgets('Later while unavailable keeps full-strength muted ink', (
    WidgetTester tester,
  ) async {
    final _FixedUpdates updates = _FixedUpdates(_downloading);
    await _pumpAlone(tester, updates: updates, phone: false);

    final Finder later = find.descendant(
      of: find.byKey(updateNotesLaterKey),
      matching: find.text(laterLabel),
    );
    final Color? ink = tester.widget<Text>(later).style?.color;
    expect(ink?.toARGB32(), FieldNotesColors.light.muted.toARGB32());
    expect(ink?.a, 1);
    final Iterable<Opacity> fades = tester.widgetList<Opacity>(
      find.ancestor(of: later, matching: find.byType(Opacity)),
    );
    expect(fades.where((Opacity fade) => fade.opacity < 1), isEmpty);
  });

  testWidgets('reduced motion keeps the spinner still and steps the fill', (
    WidgetTester tester,
  ) async {
    final _FixedUpdates updates = _FixedUpdates(_preparing);
    await _pumpAlone(tester, updates: updates, phone: false, still: true);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CircularProgressIndicator>(
            _inAction(find.byType(CircularProgressIndicator)),
          )
          .value,
      isNotNull,
    );

    await _show(tester, updates, UpdateDownloading(_release, 0.4));
    expect(_fillShare(tester), closeTo(0.4, 0.005));
    updates.emit(UpdateDownloading(_release, 0.5));
    await tester.pump();
    expect(
      tester.getSize(find.byKey(updateNotesProgressKey)).width,
      closeTo(
        tester.getSize(find.byKey(updateNotesActionKey)).width * 0.5,
        _tolerance,
      ),
    );
  });
}
