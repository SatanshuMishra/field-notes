import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/icon_sticker_button.dart';
import 'package:field_notes/features/capture/immersive/recorder_glass_button.dart';
import 'package:field_notes/features/capture/video/camera_glyphs.dart';
import 'package:field_notes/features/capture/video/video_recorder_sheet.dart';
import 'package:field_notes/features/entry_cards/transport/transport_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/capture/video/video_test_support.dart';

const Duration _halfFade = Duration(milliseconds: 80);

typedef _Control = ({
  String name,
  Widget Function(bool state) build,
  Type glyph,
  Finder Function() scope,
});

Widget _app(Widget child, {required bool reduceMotion}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: fieldNotesTheme(platform: TargetPlatform.android),
    home: Builder(
      builder: (BuildContext context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

Widget _videoSheet(bool cameraOn, {required bool reduceMotion}) {
  return videoSheetHarness(
    Builder(
      builder: (BuildContext context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: VideoRecorderSheet(
          phase: VideoRecorderPhase.idle,
          cameraOn: cameraOn,
          onStart: () {},
          onStop: () {},
          onLeave: () {},
          onKeepGoing: () {},
          onLetGo: () {},
          devices: fakeVideoDevices,
          selectedDeviceId: fakeVideoDevices.first.id,
          onDeviceChanged: (String id) {},
          onCameraChanged: (bool on) {},
        ),
      ),
    ),
  );
}

final List<_Control> _controls = <_Control>[
  (
    name: 'the card play button',
    build: (bool playing) => TransportPlayButton(
      face: TransportPlayFace.accent,
      playing: playing,
      onPressed: () {},
    ),
    glyph: PlayPauseGlyph,
    scope: () => find.byType(TransportPlayButton),
  ),
  (
    name: 'the card mute button',
    build: (bool silent) => TransportIconButton(
      glyph: silent ? TransportGlyph.muted : TransportGlyph.volume,
      label: silent ? 'Unmute' : 'Mute',
      onPressed: () {},
    ),
    glyph: TransportGlyphIcon,
    scope: () => find.byType(TransportIconButton),
  ),
  (
    name: 'the card full screen button',
    build: (bool fullScreen) => TransportIconButton(
      glyph: fullScreen
          ? TransportGlyph.exitFullScreen
          : TransportGlyph.fullScreen,
      label: fullScreen ? 'Exit full screen' : 'Full screen',
      onPressed: () {},
    ),
    glyph: TransportGlyphIcon,
    scope: () => find.byType(TransportIconButton),
  ),
  (
    name: 'the sidebar sound button',
    build: (bool soundOn) => IconStickerButton(
      glyph: soundOn ? IconStickerGlyph.soundOn : IconStickerGlyph.soundOff,
      glyphColor: Palette.mediaInk,
      background: Palette.coral,
      semanticLabel: soundOn ? 'Sound on' : 'Sound off',
      onPressed: () {},
    ),
    glyph: IconStickerGlyphIcon,
    scope: () => find.byType(IconStickerButton),
  ),
  (
    name: 'a toggled recorder glass button',
    build: (bool on) => RecorderGlassButton(
      label: 'Camera',
      toggled: on,
      onPressed: () {},
      glyph: CameraGlyph(
        on ? CameraGlyphKind.camera : CameraGlyphKind.cameraOff,
      ),
    ),
    glyph: CameraGlyph,
    scope: () => find.byType(RecorderGlassButton),
  ),
];

int _glyphsIn(Finder scope, Type glyph) =>
    find.descendant(of: scope, matching: find.byType(glyph)).evaluate().length;

void main() {
  for (final _Control control in _controls) {
    testWidgets('${control.name} cross-fades its glyph over 160 ms', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_app(control.build(false), reduceMotion: false));
      await tester.pumpWidget(_app(control.build(true), reduceMotion: false));
      await tester.pump(_halfFade);

      expect(_glyphsIn(control.scope(), control.glyph), 2);

      await tester.pump(_halfFade);
      await tester.pump(const Duration(milliseconds: 1));

      expect(_glyphsIn(control.scope(), control.glyph), 1);
    });

    testWidgets('${control.name} swaps its glyph at once with reduced motion', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_app(control.build(false), reduceMotion: true));
      await tester.pumpWidget(_app(control.build(true), reduceMotion: true));
      await tester.pump();

      expect(_glyphsIn(control.scope(), control.glyph), 1);
    });
  }

  testWidgets('the video recorder camera button cross-fades its glyph', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_videoSheet(true, reduceMotion: false));
    await tester.pump();
    await tester.pumpWidget(_videoSheet(false, reduceMotion: false));
    await tester.pump(_halfFade);

    expect(_glyphsIn(find.byKey(videoCameraKey), CameraGlyph), 2);

    await tester.pump(_halfFade);
    await tester.pump(const Duration(milliseconds: 1));

    expect(_glyphsIn(find.byKey(videoCameraKey), CameraGlyph), 1);
  });

  testWidgets(
    'the video recorder camera button swaps its glyph at once with reduced '
    'motion',
    (WidgetTester tester) async {
      await tester.pumpWidget(_videoSheet(true, reduceMotion: true));
      await tester.pump();
      await tester.pumpWidget(_videoSheet(false, reduceMotion: true));
      await tester.pump();

      expect(_glyphsIn(find.byKey(videoCameraKey), CameraGlyph), 1);
    },
  );
}
