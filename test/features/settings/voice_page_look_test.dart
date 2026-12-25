import 'dart:async';

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/capture/audio/audio_inputs.dart';
import 'package:field_notes/features/capture/audio/input_level.dart';
import 'package:field_notes/features/capture/audio/input_panel.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/features/settings/sections/voice_section.dart';
import 'package:field_notes/features/settings/settings_screen.dart';
import 'package:field_notes/features/settings/spell_check_availability.dart';
import 'package:field_notes/features/settings/widgets/settings_tabs.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

import '../../support/sync_overrides.dart';
import '../../support/update_overrides.dart';
import 'support/fake_settings_repository.dart';
import 'support/recording_reminder_scheduler.dart';

const Size _phone = Size(360, 760);
const Size _smallestDesktop = Size(720, 600);
const InputDevice _builtIn = InputDevice(id: 'built-in', label: 'Built-in mic');
const InputDevice _headset = InputDevice(
  id: 'headset',
  label: 'CORSAIR HS80 MAX',
);
const Set<TargetPlatform> _platforms = <TargetPlatform>{
  TargetPlatform.android,
  TargetPlatform.windows,
  TargetPlatform.macOS,
};

class _QuietRecorder extends Fake implements AudioRecorder {
  @override
  Future<bool> hasPermission({bool request = true}) async => true;

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async =>
      const Stream<Uint8List>.empty();

  @override
  Future<String?> stop() async => null;

  @override
  Future<void> dispose() async {}
}

final class _Microphones {
  _Microphones(this.plugged);

  List<InputDevice> plugged;
  Completer<void>? held;

  Future<List<InputDevice>> call() async {
    final Completer<void>? held = this.held;
    if (held != null) {
      await held.future;
    }
    return plugged;
  }
}

List<Override> _overrides(
  FakeSettingsRepository repository,
  _Microphones microphones,
) => <Override>[
  settingsRepositoryProvider.overrideWithValue(repository),
  entriesForDateProvider.overrideWith(
    (Ref ref, String date) => Stream<List<Entry>>.value(const <Entry>[]),
  ),
  reminderClockProvider.overrideWithValue(() => DateTime(2026, 12, 21, 9)),
  reminderSchedulerProvider.overrideWithValue(RecordingReminderScheduler()),
  spellCheckAvailabilityProvider.overrideWithValue(
    const AsyncValue<SpellCheckAvailability>.data(
      SpellCheckAvailability.available,
    ),
  ),
  audioInputListerProvider.overrideWithValue(microphones.call),
  inputLevelRecorderProvider.overrideWithValue(_QuietRecorder.new),
  ...syncOffOverrides(),
  ...updateQuietOverrides(),
];

Future<void> _pumpVoice(
  WidgetTester tester, {
  required TargetPlatform platform,
  FakeSettingsRepository? repository,
  _Microphones? microphones,
  double textScale = 1,
  bool settle = true,
}) async {
  tester.view.physicalSize = platform == TargetPlatform.android
      ? _phone
      : _smallestDesktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: _overrides(
        repository ?? FakeSettingsRepository(),
        microphones ?? _Microphones(const <InputDevice>[_builtIn]),
      ),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform),
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          backgroundColor: FieldNotesColors.light.page,
          body: const SettingsScreen(),
        ),
      ),
    ),
  );
  await tester.pump();
  if (platform == TargetPlatform.android) {
    await tester.tap(find.byKey(settingsTabKey(SettingsTab.voice)));
  } else {
    await tester.tap(find.byKey(settingsTabKey(SettingsTab.voice)).first);
  }
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }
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

List<String> _rowLabelsBetween(
  WidgetTester tester,
  String groupLabel, {
  String? nextGroupLabel,
}) {
  final double from = tester.getTopLeft(find.text(groupLabel)).dy;
  final double until = nextGroupLabel == null
      ? double.infinity
      : tester.getTopLeft(find.text(nextGroupLabel)).dy;
  final List<(double, String)> rows = <(double, String)>[
    for (final Element element
        in find
            .descendant(
              of: find.byType(VoiceSection),
              matching: find.byType(SettingsFieldRow),
            )
            .evaluate())
      (
        (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
        (element.widget as SettingsFieldRow).label,
      ),
  ]..sort(((double, String) a, (double, String) b) => a.$1.compareTo(b.$1));
  return <String>[
    for (final (double top, String label) in rows)
      if (top > from && top < until) label,
  ];
}

double _overflowOf(RenderFlex flex) {
  double used = 0;
  flex.visitChildren((RenderObject child) {
    final Size size = (child as RenderBox).size;
    used += flex.direction == Axis.vertical ? size.height : size.width;
  });
  final double own = flex.direction == Axis.vertical
      ? flex.size.height
      : flex.size.width;
  return used - own;
}

void _expectOnlyOverflowOutside(
  WidgetTester tester,
  Finder section,
  String reason,
) {
  final Object? thrown = tester.takeException();
  if (thrown != null) {
    expect(thrown, isA<FlutterError>(), reason: reason);
    expect('$thrown', contains('overflowed'), reason: reason);
  }
  final List<String> overflowing = <String>[
    for (final RenderFlex flex in tester.renderObjectList<RenderFlex>(
      find.descendant(
        of: section,
        matching: find.byWidgetPredicate((Widget widget) => widget is Flex),
      ),
    ))
      if (_overflowOf(flex) > precisionErrorTolerance)
        '${flex.direction} by ${_overflowOf(flex)}',
  ];
  expect(overflowing, isEmpty, reason: reason);
}

void main() {
  testWidgets('the voice page has a microphone and a speaker group', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in _platforms) {
      await _onPlatform(platform, () async {
        await _pumpVoice(tester, platform: platform);

        expect(find.byType(VoiceSection), findsOneWidget, reason: '$platform');
        expect(
          _rowLabelsBetween(tester, 'microphone', nextGroupLabel: 'speaker'),
          <String>[
            inputDeviceTitle,
            inputVolumeTitle,
            inputLevelTitle,
            inputProfileTitle,
          ],
          reason: '$platform',
        );
        expect(_rowLabelsBetween(tester, 'speaker'), <String>[
          outputDeviceTitle,
          outputVolumeTitle,
        ], reason: '$platform');
        for (final Key key in <Key>[
          inputDeviceRowKey,
          inputVolumeRowKey,
          inputProfileRowKey,
          outputDeviceRowKey,
          outputVolumeRowKey,
        ]) {
          expect(find.byKey(key), findsOneWidget, reason: '$platform $key');
        }
        expect(
          find.descendant(
            of: find.byKey(inputDeviceRowKey),
            matching: find.byWidgetPredicate(
              (Widget widget) => widget is SettingsSelect,
            ),
          ),
          findsOneWidget,
          reason: '$platform',
        );
        expect(find.text(inputLevelHint), findsOneWidget, reason: '$platform');
        expect(find.byType(InputLevelMeter), findsOneWidget);
        expect(find.byType(InputPanel), findsNothing, reason: '$platform');
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  testWidgets('the input profile is a two way choice', (
    WidgetTester tester,
  ) async {
    await _onPlatform(TargetPlatform.macOS, () async {
      final FakeSettingsRepository repository = FakeSettingsRepository(
        initial: AppSettings.defaults.copyWith(
          inputProfile: InputProfile.studio,
        ),
      );
      await _pumpVoice(
        tester,
        platform: TargetPlatform.macOS,
        repository: repository,
      );

      final Finder profile = find.byKey(inputProfileRowKey);
      final Finder segmented = find.descendant(
        of: profile,
        matching: find.byType(SettingsSegmented<InputProfile>),
      );
      expect(segmented, findsOneWidget);
      expect(
        tester
            .widget<SettingsSegmented<InputProfile>>(segmented)
            .segments
            .map((SettingsSegment<InputProfile> s) => s.label),
        <String>['Voice Isolation', 'Studio'],
      );
      expect(
        find.descendant(
          of: profile,
          matching: find.text('Your microphone as it is.'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(of: segmented, matching: find.text('Voice Isolation')),
      );
      await tester.pumpAndSettle();

      expect(repository.inputProfileWrites, <InputProfile>[
        InputProfile.voiceIsolation,
      ]);
      expect(
        find.descendant(
          of: profile,
          matching: find.text(voiceIsolationDescription),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('every voice row fits at double text size', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    for (final TargetPlatform platform in _platforms) {
      for (final double scale in <double>[1, 2]) {
        await _onPlatform(platform, () async {
          await _pumpVoice(tester, platform: platform, textScale: scale);
          final String reason = '$platform at ${scale}x';
          final Finder section = find.byType(VoiceSection);
          _expectOnlyOverflowOutside(tester, section, reason);
          await tester.ensureVisible(find.byKey(outputVolumeRowKey));
          await tester.pumpAndSettle();
          _expectOnlyOverflowOutside(tester, section, reason);
          for (final RenderParagraph paragraph
              in tester.renderObjectList<RenderParagraph>(
                find.descendant(of: section, matching: find.byType(RichText)),
              )) {
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: '$reason "${paragraph.text.toPlainText()}" is cut off',
            );
          }

          final double target = switch (platform) {
            TargetPlatform.android => 48,
            TargetPlatform.windows => 40,
            _ => 32,
          };
          final List<Finder> controls = <Finder>[
            find.descendant(
              of: section,
              matching: find.byWidgetPredicate(
                (Widget widget) => widget is SettingsSelect,
              ),
            ),
            find.descendant(
              of: section,
              matching: find.byType(SettingsSegmented<InputProfile>),
            ),
            find.descendant(of: section, matching: find.byType(Slider)),
          ];
          for (final Finder control in controls) {
            expect(control, findsWidgets, reason: reason);
            for (final Element element in control.evaluate()) {
              final Size size = (element.renderObject! as RenderBox).size;
              expect(
                size.height,
                greaterThanOrEqualTo(target),
                reason: '$reason ${element.widget.runtimeType} is $size',
              );
            }
          }
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
    semantics.dispose();
  });

  testWidgets('a microphone plugged in later is listed', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.windows,
    ]) {
      await _onPlatform(platform, () async {
        final _Microphones microphones = _Microphones(const <InputDevice>[
          _builtIn,
        ])..held = Completer<void>();
        await _pumpVoice(
          tester,
          platform: platform,
          microphones: microphones,
          settle: false,
        );

        final String reason = '$platform';
        expect(tester.takeException(), isNull, reason: reason);
        expect(find.byKey(inputDeviceRowKey), findsOneWidget, reason: reason);
        expect(
          find.descendant(
            of: find.byKey(inputDeviceRowKey),
            matching: find.text(systemDefaultInputLabel),
          ),
          findsOneWidget,
          reason: reason,
        );

        microphones.held!.complete();
        microphones.held = null;
        await tester.pumpAndSettle();
        microphones.plugged = const <InputDevice>[_builtIn, _headset];
        expect(find.text(_headset.label), findsNothing, reason: reason);

        await tester.tap(
          find.descendant(
            of: find.byKey(inputDeviceRowKey),
            matching: find.byWidgetPredicate(
              (Widget widget) => widget is SettingsSelect,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(_headset.label), findsOneWidget, reason: reason);
        expect(tester.takeException(), isNull, reason: reason);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });
}
