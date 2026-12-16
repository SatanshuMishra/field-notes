import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/chooser/capture_chooser_sheet.dart';
import 'package:field_notes/features/capture/core/capture.dart';
import 'package:field_notes/features/today/today_capture_buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const String _framesFolder = 'build/ship_1_14';
const double _railWidth = 300;
const double _railPadding = 16;
const Size _railView = Size(_railWidth + _railPadding * 2, 240);
const Size _phoneView = Size(384, 832);
const Size _narrowView = Size(1000, 760);

const Map<Brightness, String> _brightnessNames = <Brightness, String>{
  Brightness.light: 'light',
  Brightness.dark: 'dark',
};

CaptureRouteRegistry _everyRoute() => EntryType.values.fold(
  CaptureRouteRegistry.empty,
  (CaptureRouteRegistry registry, EntryType type) => registry.withRoute(
    CaptureRoute(
      type: type,
      open: (BuildContext context, String date) async => null,
    ),
  ),
);

FieldNotesColors _colorsFor(Brightness brightness) => switch (brightness) {
  Brightness.light => FieldNotesColors.light,
  Brightness.dark => FieldNotesColors.dark,
};

Future<File> _render(
  WidgetTester tester, {
  required String name,
  required Widget child,
  required Brightness brightness,
  required TargetPlatform platform,
  required Size view,
  required double pixelRatio,
}) async {
  final GlobalKey boundary = GlobalKey();
  tester.view.physicalSize = view * pixelRatio;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        captureRoutesProvider.overrideWithValue(_everyRoute()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform, brightness: brightness),
        home: RepaintBoundary(
          key: boundary,
          child: ColoredBox(
            color: _colorsFor(brightness).page,
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  final RenderRepaintBoundary render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final File target = File('$_framesFolder/$name.png');
  await tester.runAsync(() async {
    final ui.Image image = await render.toImage(pixelRatio: pixelRatio);
    try {
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (bytes == null) {
        throw StateError('Could not encode $name as PNG');
      }
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
  return target;
}

void main() {
  testWidgets('renders the Today rows in light and dark', (
    WidgetTester tester,
  ) async {
    for (final Brightness brightness in Brightness.values) {
      final File frame = await _render(
        tester,
        name: 'today-rows-${_brightnessNames[brightness]}',
        brightness: brightness,
        platform: TargetPlatform.windows,
        view: _railView,
        pixelRatio: 2,
        child: const Padding(
          padding: EdgeInsets.all(_railPadding),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: _railWidth,
              child: TodayCaptureButtons(date: '2026-12-15'),
            ),
          ),
        ),
      );
      expect(frame.lengthSync(), greaterThan(0));
    }
  });

  testWidgets('renders the phone sheet in light and dark', (
    WidgetTester tester,
  ) async {
    for (final Brightness brightness in Brightness.values) {
      final File frame = await _render(
        tester,
        name: 'phone-sheet-${_brightnessNames[brightness]}',
        brightness: brightness,
        platform: TargetPlatform.android,
        view: _phoneView,
        pixelRatio: 1,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: CaptureChooserSheet(
            availableTypes: EntryType.values.toSet(),
            onOptionSelected: (EntryType _) {},
            layout: ShellLayout.bottomBar,
          ),
        ),
      );
      expect(frame.lengthSync(), greaterThan(0));
    }
  });

  testWidgets('renders the narrow New log page in light and dark', (
    WidgetTester tester,
  ) async {
    for (final Brightness brightness in Brightness.values) {
      final File frame = await _render(
        tester,
        name: 'narrow-${_brightnessNames[brightness]}',
        brightness: brightness,
        platform: TargetPlatform.windows,
        view: _narrowView,
        pixelRatio: 1,
        child: CaptureChooserSheet(
          availableTypes: EntryType.values.toSet(),
          onOptionSelected: (EntryType _) {},
        ),
      );
      expect(frame.lengthSync(), greaterThan(0));
    }
  });
}
