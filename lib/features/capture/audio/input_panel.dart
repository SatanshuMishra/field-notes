import 'dart:async';
import 'dart:math' as math;

import 'package:field_notes/design/focus/keyboard_focus_builder.dart';
import 'package:field_notes/data/media/audio_output.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/glass/glass_surface.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/anchored_dropdown.dart';
import 'package:field_notes/domain/platform/desktop_platform.dart';
import 'package:field_notes/domain/settings/app_settings.dart';
import 'package:field_notes/domain/settings/input_profile.dart';
import 'package:field_notes/domain/settings/settings_repository.dart';
import 'package:field_notes/features/capture/audio/audio_inputs.dart';
import 'package:field_notes/features/capture/audio/input_level.dart';
import 'package:field_notes/features/capture/audio/microphone_glyph.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/audio/recorder_input_ring.dart';
import 'package:field_notes/features/capture/immersive/recorder_glass_button.dart';
import 'package:field_notes/features/capture/immersive/recorder_inks.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

const String inputDeviceTitle = 'Input device';
const String inputProfileTitle = 'Input profile';
const String inputVolumeTitle = 'Input volume';
const String outputDeviceTitle = 'Output device';
const String outputVolumeTitle = 'Output volume';
const String chosenByAndroidLabel = 'Chosen by Android';
const String recorderInputLabel = 'Input';
const int inputVolumeMaximum = 200;
const int outputVolumeMaximum = 100;
const double inputPanelWidth = 300;

const Key recorderInputKey = ValueKey<String>('recorder-input');
const Key inputDeviceRowKey = ValueKey<String>('input-device-row');
const Key inputProfileRowKey = ValueKey<String>('input-profile-row');
const Key inputVolumeRowKey = ValueKey<String>('input-volume-row');
const Key outputDeviceRowKey = ValueKey<String>('output-device-row');
const Key outputVolumeRowKey = ValueKey<String>('output-volume-row');
const Key inputDeviceMenuKey = ValueKey<String>('input-device-menu');
const Key inputProfileMenuKey = ValueKey<String>('input-profile-menu');
const Key outputDeviceMenuKey = ValueKey<String>('output-device-menu');

const double _rowHeight = kMinInteractiveDimension;
const double _panelRadius = 18;
const EdgeInsets _panelPadding = EdgeInsets.symmetric(
  horizontal: 10,
  vertical: 8,
);
const EdgeInsets _rowPadding = EdgeInsets.symmetric(horizontal: 6);
const double _rowRadius = 10;
const double _glyphSize = 18;
const double _glyphGap = 6;
const double _heldDuringTakeOpacity = 0.4;
const double _trackAlpha = 0.24;
const double _overlayAlpha = 0.12;
const double _meterGap = 6;
const EdgeInsets _meterPadding = EdgeInsets.fromLTRB(6, 4, 6, 10);
const double _anchorGap = 8;
const double _screenMargin = 16;

final Set<LogicalKeyboardKey> _panelActivationKeys = <LogicalKeyboardKey>{
  LogicalKeyboardKey.space,
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.numpadEnter,
};

final Map<ShortcutActivator, Intent> _panelActivation =
    <ShortcutActivator, Intent>{
      for (final LogicalKeyboardKey key in _panelActivationKeys)
        SingleActivator(key): const ActivateIntent(),
    };

KeyEventResult _keepActivationInPanel(FocusNode node, KeyEvent event) =>
    _panelActivationKeys.contains(event.logicalKey)
    ? KeyEventResult.skipRemainingHandlers
    : KeyEventResult.ignored;

Key inputChoiceKey(String? id) => ValueKey<String>('input-choice-${id ?? ''}');

Key inputProfileChoiceKey(InputProfile profile) =>
    ValueKey<String>('input-profile-choice-${profile.id}');

Key outputChoiceKey(String? id) =>
    ValueKey<String>('output-choice-${id ?? ''}');

final Provider<AudioRecorderFactory> inputLevelRecorderProvider =
    Provider<AudioRecorderFactory>((Ref ref) => AudioRecorder.new);

AppSettings audioSettingsOf(WidgetRef ref) =>
    ref.watch(appSettingsProvider).value ?? AppSettings.defaults;

Future<void> storeAudioSetting(
  Future<void> Function() write, {
  VoidCallback? onFailed,
}) async {
  try {
    await write();
  } catch (error, stackTrace) {
    debugPrint('An audio setting was not saved: $error\n$stackTrace');
    onFailed?.call();
  }
}

void chooseInputProfile(
  WidgetRef ref,
  InputProfile profile, {
  VoidCallback? onSaveFailed,
}) {
  final SettingsRepository repository = ref.read(settingsRepositoryProvider);
  final InputProfile current =
      (ref.read(appSettingsProvider).value ?? AppSettings.defaults)
          .inputProfile;
  if (profile == current) {
    return;
  }
  unawaited(
    storeAudioSetting(
      () => repository.setInputProfile(profile),
      onFailed: onSaveFailed,
    ),
  );
}

void chooseAudioOutput(WidgetRef ref, AudioOutputDevice output) {
  final SettingsRepository repository = ref.read(settingsRepositoryProvider);
  unawaited(storeAudioSetting(() => repository.setAudioOutputId(output.id)));
}

String audioOutputLabel(AudioOutputDevice? resolved, String? storedId) =>
    resolved?.name ?? (storedId == null ? systemOutputLabel : '');

String audioInputLabel(AudioInput? resolved, String? storedId) =>
    resolved?.label ?? (storedId == null ? systemDefaultInputLabel : '');

mixin AudioInputChoosing<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  List<AudioInput>? _audioInputs;
  int _listing = 0;

  List<AudioInput>? get audioInputs => _audioInputs;

  Future<List<AudioInput>> listAudioInputsNow() async {
    final int listing = ++_listing;
    final List<AudioInput> inputs = await listAudioInputs(
      ref.read(audioInputListerProvider),
    );
    if (mounted && listing == _listing) {
      setState(() => _audioInputs = inputs);
    }
    return inputs;
  }

  void relistAudioInputs() {
    ref.invalidate(selectedAudioInputProvider);
    unawaited(listAudioInputsNow());
  }

  Future<void> chooseAudioInput(AudioInput chosen) async {
    final SettingsRepository repository = ref.read(settingsRepositoryProvider);
    final List<AudioInput> inputs = await listAudioInputsNow();
    final AudioInput resolved = resolveAudioInput(inputs, chosen.id);
    await storeAudioSetting(() => repository.setAudioInputId(resolved.id));
  }
}

typedef DropdownRowBuilder = Widget Function(
  BuildContext context,
  String title,
  String value,
  bool open,
  VoidCallback toggle,
);

FocusRingSurface _surfaceOn(GlassTone tone) =>
    tone == GlassTone.media ? FocusRingSurface.dark : FocusRingSurface.light;

Widget _dropdownGlyph(bool open) =>
    _Glyph(open ? Icons.expand_less : Icons.expand_more);

class RecorderInputButton extends StatefulWidget {
  const RecorderInputButton({
    super.key,
    this.androidVideo = false,
    this.levels,
    this.takeLevels,
    this.ringLevels,
    this.ringHearing = MicrophoneHearing.hearing,
  });

  final bool androidVideo;
  final Stream<double>? levels;
  final Stream<double>? takeLevels;
  final Stream<double>? ringLevels;
  final MicrophoneHearing ringHearing;

  @override
  State<RecorderInputButton> createState() => _RecorderInputButtonState();
}

class _RecorderInputButtonState extends State<RecorderInputButton> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final FocusNode _panelFocus = FocusNode(
    debugLabel: 'input panel',
    skipTraversal: true,
  );
  final Object _tapGroup = Object();
  FocusNode? _returnFocus;
  StreamSubscription<double>? _heard;
  double? _lastHeard;

  Stream<double>? get _followed => widget.levels ?? widget.takeLevels;

  @override
  void initState() {
    super.initState();
    _hear(_followed);
  }

  @override
  void didUpdateWidget(RecorderInputButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final Stream<double>? followed = _followed;
    if (!identical(followed, oldWidget.levels ?? oldWidget.takeLevels)) {
      _hear(followed);
    }
  }

  @override
  void dispose() {
    unawaited(_heard?.cancel());
    _panelFocus.dispose();
    super.dispose();
  }

  void _hear(Stream<double>? levels) {
    unawaited(_heard?.cancel());
    _lastHeard = null;
    _heard = levels?.listen((double level) => _lastHeard = level);
  }

  void _toggle() {
    if (_portal.isShowing) {
      _close();
      return;
    }
    _open();
  }

  void _open() {
    _returnFocus = FocusManager.instance.primaryFocus;
    setState(_portal.show);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted && _portal.isShowing) {
        _panelFocus.requestFocus();
      }
    });
  }

  void _close() {
    if (!_portal.isShowing) {
      return;
    }
    setState(_portal.hide);
    final FocusNode? previous = _returnFocus;
    _returnFocus = null;
    if (previous != null &&
        previous.context != null &&
        previous.canRequestFocus) {
      previous.requestFocus();
    }
  }

  double _panelHeightLimit(BuildContext context) {
    final double screen = MediaQuery.sizeOf(context).height;
    final RenderObject? button = this.context.findRenderObject();
    if (button is! RenderBox || !button.hasSize || !button.attached) {
      return screen;
    }
    final double top = button.localToGlobal(Offset(0, button.size.height)).dy;
    return math.max(
      0,
      screen -
          top -
          _anchorGap -
          _screenMargin -
          MediaQuery.paddingOf(context).bottom,
    );
  }

  Widget _panel(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: CompositedTransformFollower(
        link: _link,
        targetAnchor: Alignment.bottomRight,
        followerAnchor: Alignment.topRight,
        offset: const Offset(0, _anchorGap),
        child: TapRegion(
          groupId: _tapGroup,
          child: CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.escape): _close,
            },
            child: Focus(
              focusNode: _panelFocus,
              onKeyEvent: _keepActivationInPanel,
              child: Shortcuts(
                shortcuts: _panelActivation,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: _panelHeightLimit(context),
                  ),
                  child: InputPanel(
                    androidVideo: widget.androidVideo,
                    levels: widget.levels,
                    startingLevel: _lastHeard,
                    takeLevels: widget.takeLevels,
                    tapRegionGroupId: _tapGroup,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget button = RecorderGlassButton(
      key: recorderInputKey,
      label: recorderInputLabel,
      glyph: MicrophoneGlyph(color: RecorderInks.of(context).glassGlyph),
      onPressed: _toggle,
    );
    final Stream<double>? ringLevels = widget.ringLevels;
    return TapRegion(
      groupId: _tapGroup,
      onTapOutside: (PointerDownEvent event) => _close(),
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: _panel,
          child: ringLevels == null
              ? button
              : RecorderInputRing(
                  levels: ringLevels,
                  hearing: widget.ringHearing,
                  child: button,
                ),
        ),
      ),
    );
  }
}

class InputPanel extends ConsumerWidget {
  const InputPanel({
    super.key,
    this.androidVideo = false,
    this.tapRegionGroupId,
    this.levels,
    this.startingLevel,
    this.takeLevels,
  });

  final bool androidVideo;
  final Object? tapRegionGroupId;
  final Stream<double>? levels;
  final double? startingLevel;
  final Stream<double>? takeLevels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool desktop = isDesktopPlatform(Theme.of(context).platform);
    final RecorderInks inks = RecorderInks.of(context);
    final Color ink = inks.inputInk;
    final Color mutedInk = inks.inputMutedInk;
    return SizedBox(
      width: inputPanelWidth,
      child: GlassSurface(
        tone: inks.glass,
        borderRadius: BorderRadius.circular(_panelRadius),
        padding: _panelPadding,
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _HeldDuringTake(
                  held: takeLevels != null,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      InputDeviceRow(
                        androidVideo: androidVideo,
                        heldDuringTake: takeLevels != null,
                        ink: ink,
                        mutedInk: mutedInk,
                        tone: inks.glass,
                        tapRegionGroupId: tapRegionGroupId,
                      ),
                      InputProfileRow(
                        ink: ink,
                        mutedInk: mutedInk,
                        tone: inks.glass,
                        tapRegionGroupId: tapRegionGroupId,
                      ),
                      InputVolumeRow(
                        ink: ink,
                        mutedInk: mutedInk,
                        surface: inks.focus,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: _meterPadding,
                  child: InputLevelRow(
                    ink: ink,
                    mutedInk: mutedInk,
                    levels: levels,
                    startingLevel: startingLevel,
                    takeLevels: takeLevels,
                  ),
                ),
                if (desktop)
                  OutputDeviceRow(
                    ink: ink,
                    mutedInk: mutedInk,
                    tone: inks.glass,
                    tapRegionGroupId: tapRegionGroupId,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeldDuringTake extends StatelessWidget {
  const _HeldDuringTake({required this.held, required this.child});

  final bool held;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!held) {
      return child;
    }
    return ExcludeFocus(
      child: IgnorePointer(
        child: Opacity(opacity: _heldDuringTakeOpacity, child: child),
      ),
    );
  }
}

class InputLevelRow extends ConsumerWidget {
  const InputLevelRow({
    super.key,
    this.ink,
    this.mutedInk,
    this.levels,
    this.startingLevel,
    this.takeLevels,
  });

  final Color? ink;
  final Color? mutedInk;
  final Stream<double>? levels;
  final double? startingLevel;
  final Stream<double>? takeLevels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExcludeSemantics(
          child: Text(
            inputLevelLabel,
            style: context.textStyles.captionSans.copyWith(
              color: mutedInk ?? context.colors.muted,
            ),
          ),
        ),
        const SizedBox(height: _meterGap),
        SelectedInputLevelMeter(
          ink: ink,
          levels: levels ?? takeLevels,
          startingLevel: startingLevel,
        ),
      ],
    );
  }
}

class SelectedInputLevelMeter extends ConsumerWidget {
  const SelectedInputLevelMeter({
    super.key,
    this.ink,
    this.levels,
    this.startingLevel,
  });

  final Color? ink;
  final Stream<double>? levels;
  final double? startingLevel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AudioInput input =
        ref.watch(selectedAudioInputProvider).value ??
        const AudioInput(id: null, label: systemDefaultInputLabel);
    return InputLevelMeter(
      input: input,
      volume: audioSettingsOf(ref).inputVolume,
      recorderFactory: ref.watch(inputLevelRecorderProvider),
      ink: ink ?? context.colors.ink,
      levels: levels,
      startingLevel: startingLevel,
    );
  }
}

class InputDeviceRow extends ConsumerStatefulWidget {
  const InputDeviceRow({
    super.key,
    this.androidVideo = false,
    this.ink,
    this.mutedInk,
    this.tone = GlassTone.paper,
    this.tapRegionGroupId,
    this.heldDuringTake = false,
  });

  final bool androidVideo;
  final Color? ink;
  final Color? mutedInk;
  final GlassTone tone;
  final Object? tapRegionGroupId;
  final bool heldDuringTake;

  @override
  ConsumerState<InputDeviceRow> createState() => _InputDeviceRowState();
}

class _InputDeviceRowState extends ConsumerState<InputDeviceRow>
    with AudioInputChoosing<InputDeviceRow> {
  @override
  void initState() {
    super.initState();
    if (!widget.androidVideo) {
      unawaited(listAudioInputsNow());
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color ink = widget.ink ?? context.colors.ink;
    final Color mutedInk = widget.mutedInk ?? context.colors.muted;
    if (widget.androidVideo) {
      return _PanelRow(
        key: inputDeviceRowKey,
        title: inputDeviceTitle,
        value: chosenByAndroidLabel,
        ink: ink,
        mutedInk: mutedInk,
      );
    }
    final String? storedId = audioSettingsOf(ref).audioInputId;
    final List<AudioInput>? inputs = audioInputs;
    final AudioInput? resolved = inputs == null
        ? null
        : resolveAudioInput(inputs, storedId);
    if (widget.heldDuringTake) {
      return _PanelRow(
        key: inputDeviceRowKey,
        title: inputDeviceTitle,
        value:
            resolved?.label ??
            ref.watch(selectedAudioInputProvider).value?.label ??
            (storedId == null ? systemDefaultInputLabel : ''),
        ink: ink,
        mutedInk: mutedInk,
      );
    }
    final String label = audioInputLabel(resolved, storedId);
    return AnchoredDropdown<AudioInput>(
      menuKey: inputDeviceMenuKey,
      tone: widget.tone,
      ink: ink,
      tapRegionGroupId: widget.tapRegionGroupId,
      choices: <AnchoredDropdownChoice<AudioInput>>[
        if (resolved != null)
          for (final AudioInput input in inputs ?? const <AudioInput>[])
            AnchoredDropdownChoice<AudioInput>(
              key: inputChoiceKey(input.id),
              value: input,
              label: input.label,
            ),
      ],
      current: resolved,
      onOpen: relistAudioInputs,
      onSelected: (AudioInput input) => unawaited(chooseAudioInput(input)),
      builder: (BuildContext context, bool open, VoidCallback toggle) =>
          _PanelRow(
            key: inputDeviceRowKey,
            title: inputDeviceTitle,
            value: label,
            ink: ink,
            mutedInk: mutedInk,
            surface: _surfaceOn(widget.tone),
            trailing: _dropdownGlyph(open),
            expanded: open,
            onTap: toggle,
          ),
    );
  }
}

class InputProfileRow extends ConsumerWidget {
  const InputProfileRow({
    super.key,
    this.ink,
    this.mutedInk,
    this.tone = GlassTone.paper,
    this.tapRegionGroupId,
    this.describe,
    this.onSaveFailed,
    this.rowBuilder,
  });

  final Color? ink;
  final Color? mutedInk;
  final GlassTone tone;
  final Object? tapRegionGroupId;
  final String Function(InputProfile profile)? describe;
  final VoidCallback? onSaveFailed;
  final DropdownRowBuilder? rowBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Color ink = this.ink ?? context.colors.ink;
    final InputProfile current = audioSettingsOf(ref).inputProfile;
    final String Function(InputProfile profile)? describe = this.describe;
    final DropdownRowBuilder? rowBuilder = this.rowBuilder;
    return AnchoredDropdown<InputProfile>(
      menuKey: inputProfileMenuKey,
      tone: tone,
      ink: ink,
      tapRegionGroupId: tapRegionGroupId,
      choices: <AnchoredDropdownChoice<InputProfile>>[
        for (final InputProfile profile in InputProfile.values)
          AnchoredDropdownChoice<InputProfile>(
            key: inputProfileChoiceKey(profile),
            value: profile,
            label: profile.label,
            description: describe?.call(profile),
          ),
      ],
      current: current,
      onSelected: (InputProfile profile) =>
          chooseInputProfile(ref, profile, onSaveFailed: onSaveFailed),
      builder: (BuildContext context, bool open, VoidCallback toggle) =>
          rowBuilder == null
          ? _PanelRow(
              key: inputProfileRowKey,
              title: inputProfileTitle,
              value: current.label,
              ink: ink,
              mutedInk: mutedInk ?? context.colors.muted,
              surface: _surfaceOn(tone),
              trailing: _dropdownGlyph(open),
              expanded: open,
              onTap: toggle,
            )
          : KeyedSubtree(
              key: inputProfileRowKey,
              child: rowBuilder(
                context,
                inputProfileTitle,
                current.label,
                open,
                toggle,
              ),
            ),
    );
  }
}

class OutputDeviceRow extends ConsumerWidget {
  const OutputDeviceRow({
    super.key,
    this.ink,
    this.mutedInk,
    this.tone = GlassTone.paper,
    this.tapRegionGroupId,
  });

  final Color? ink;
  final Color? mutedInk;
  final GlassTone tone;
  final Object? tapRegionGroupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Color ink = this.ink ?? context.colors.ink;
    final String? storedId = audioSettingsOf(ref).audioOutputId;
    final List<AudioOutputDevice>? outputs = ref
        .watch(audioOutputsProvider)
        .value;
    final AudioOutputDevice? resolved = outputs == null
        ? null
        : resolveAudioOutput(outputs, storedId);
    final String label = audioOutputLabel(resolved, storedId);
    return AnchoredDropdown<AudioOutputDevice>(
      menuKey: outputDeviceMenuKey,
      tone: tone,
      ink: ink,
      tapRegionGroupId: tapRegionGroupId,
      choices: <AnchoredDropdownChoice<AudioOutputDevice>>[
        for (final AudioOutputDevice output
            in outputs ?? const <AudioOutputDevice>[])
          AnchoredDropdownChoice<AudioOutputDevice>(
            key: outputChoiceKey(output.id),
            value: output,
            label: output.name,
          ),
      ],
      current: resolved,
      onOpen: () => ref.invalidate(audioOutputsProvider),
      onSelected: (AudioOutputDevice output) => chooseAudioOutput(ref, output),
      builder: (BuildContext context, bool open, VoidCallback toggle) =>
          _PanelRow(
            key: outputDeviceRowKey,
            title: outputDeviceTitle,
            value: label,
            ink: ink,
            mutedInk: mutedInk ?? context.colors.muted,
            surface: _surfaceOn(tone),
            trailing: _dropdownGlyph(open),
            expanded: open,
            onTap: toggle,
          ),
    );
  }
}

class InputVolumeRow extends StatelessWidget {
  const InputVolumeRow({
    super.key,
    this.ink,
    this.mutedInk,
    this.surface = FocusRingSurface.light,
  });

  final Color? ink;
  final Color? mutedInk;
  final FocusRingSurface surface;

  @override
  Widget build(BuildContext context) {
    return AudioVolumeControl.input(
      key: inputVolumeRowKey,
      ink: ink,
      surface: surface,
      layout: _panelVolumeLayout(inputVolumeTitle, ink, mutedInk),
    );
  }
}

class OutputVolumeRow extends StatelessWidget {
  const OutputVolumeRow({
    super.key,
    this.ink,
    this.mutedInk,
    this.surface = FocusRingSurface.light,
  });

  final Color? ink;
  final Color? mutedInk;
  final FocusRingSurface surface;

  @override
  Widget build(BuildContext context) {
    return AudioVolumeControl.output(
      key: outputVolumeRowKey,
      ink: ink,
      surface: surface,
      layout: _panelVolumeLayout(outputVolumeTitle, ink, mutedInk),
    );
  }
}

typedef AudioVolumeLayout = Widget Function(
  BuildContext context,
  String shown,
  Widget slider,
);

AudioVolumeLayout _panelVolumeLayout(
  String title,
  Color? ink,
  Color? mutedInk,
) =>
    (BuildContext context, String shown, Widget slider) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExcludeSemantics(
          child: _PanelRow(
            title: title,
            value: shown,
            ink: ink ?? context.colors.ink,
            mutedInk: mutedInk ?? context.colors.muted,
          ),
        ),
        slider,
      ],
    );

class AudioVolumeControl extends ConsumerStatefulWidget {
  const AudioVolumeControl.input({
    super.key,
    required this.layout,
    this.surface = FocusRingSurface.light,
    this.ink,
  }) : title = inputVolumeTitle,
       maximum = inputVolumeMaximum,
       read = _readInputVolume,
       write = _writeInputVolume;

  const AudioVolumeControl.output({
    super.key,
    required this.layout,
    this.surface = FocusRingSurface.light,
    this.ink,
  }) : title = outputVolumeTitle,
       maximum = outputVolumeMaximum,
       read = _readOutputVolume,
       write = _writeOutputVolume;

  final String title;
  final int maximum;
  final int Function(AppSettings settings) read;
  final Future<void> Function(SettingsRepository repository, int volume) write;
  final FocusRingSurface surface;
  final Color? ink;
  final AudioVolumeLayout layout;

  @override
  ConsumerState<AudioVolumeControl> createState() => _VolumeRowState();
}

int _readInputVolume(AppSettings settings) => settings.inputVolume;

int _readOutputVolume(AppSettings settings) => settings.outputVolume;

Future<void> _writeInputVolume(SettingsRepository repository, int volume) =>
    repository.setInputVolume(volume);

Future<void> _writeOutputVolume(SettingsRepository repository, int volume) =>
    repository.setOutputVolume(volume);

class _VolumeRowState extends ConsumerState<AudioVolumeControl> {
  late final FocusNode _sliderFocus = FocusNode(debugLabel: widget.title);
  double? _dragging;
  int? _released;

  @override
  void dispose() {
    _sliderFocus.dispose();
    super.dispose();
  }

  void _start(double value) {
    setState(() {
      _released = null;
      _dragging = value;
    });
  }

  void _release(double value) {
    final SettingsRepository repository = ref.read(settingsRepositoryProvider);
    final int volume = value.round();
    setState(() {
      _dragging = volume.toDouble();
      _released = volume;
    });
    unawaited(_save(repository, volume));
  }

  Future<void> _save(SettingsRepository repository, int volume) async {
    try {
      await widget.write(repository, volume);
    } catch (error, stackTrace) {
      debugPrint('${widget.title} was not saved: $error\n$stackTrace');
      if (mounted && _released == volume) {
        setState(() {
          _dragging = null;
          _released = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppSettings>>(appSettingsProvider, (
      AsyncValue<AppSettings>? previous,
      AsyncValue<AppSettings> next,
    ) {
      final int? released = _released;
      final AppSettings? settings = next.value;
      if (released != null &&
          settings != null &&
          widget.read(settings) == released) {
        setState(() {
          _dragging = null;
          _released = null;
        });
      }
    });
    final Color ink = widget.ink ?? context.colors.ink;
    final FocusRingSurface surface = widget.surface;
    final double maximum = widget.maximum.toDouble();
    final double value =
        (_dragging ?? widget.read(audioSettingsOf(ref)).toDouble())
            .clamp(0, maximum)
            .toDouble();
    final String shown = '${value.round()}%';
    return widget.layout(
      context,
      shown,
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          activeTrackColor: ink,
          inactiveTrackColor: ink.withValues(alpha: _trackAlpha),
          thumbColor: ink,
          overlayColor: ink.withValues(alpha: _overlayAlpha),
          activeTickMarkColor: Colors.transparent,
          inactiveTickMarkColor: Colors.transparent,
          showValueIndicator: ShowValueIndicator.never,
        ),
        child: KeyboardFocusBuilder(
          focusNode: _sliderFocus,
          builder: (BuildContext context, bool shown) => DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: shown
                  ? Border.all(
                      color: surface.colorIn(context.colors),
                      width: surface.width,
                    )
                  : null,
              borderRadius: Shapes.buttonBorderRadius,
            ),
            child: Semantics(
              label: widget.title,
              child: Slider(
                focusNode: _sliderFocus,
                value: value,
                max: maximum,
                divisions: widget.maximum,
                semanticFormatterCallback: (double value) =>
                    '${value.round()}%',
                onChangeStart: _start,
                onChanged: (double next) => setState(() => _dragging = next),
                onChangeEnd: _release,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelRow extends StatelessWidget {
  const _PanelRow({
    super.key,
    required this.title,
    required this.ink,
    required this.mutedInk,
    this.value,
    this.trailing,
    this.expanded,
    this.onTap,
    this.surface = FocusRingSurface.light,
  });

  final String title;
  final Color ink;
  final Color mutedInk;
  final FocusRingSurface surface;
  final String? value;
  final Widget? trailing;
  final bool? expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final String? shown = value;
    final Widget? glyph = trailing;
    final Widget content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _rowHeight),
      child: Padding(
        padding: _rowPadding,
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                style: context.textStyles.bodySans.copyWith(color: ink),
              ),
            ),
            if (shown != null)
              Flexible(
                child: Text(
                  shown,
                  textAlign: TextAlign.end,
                  style: context.textStyles.captionSans.copyWith(
                    color: mutedInk,
                  ),
                ),
              ),
            if (glyph != null) ...<Widget>[
              const SizedBox(width: _glyphGap),
              IconTheme.merge(
                data: IconThemeData(color: ink, size: _glyphSize),
                child: glyph,
              ),
            ],
          ],
        ),
      ),
    );
    final VoidCallback? tap = onTap;
    if (tap == null) {
      return MergeSemantics(
        child: Semantics(button: false, expanded: expanded, child: content),
      );
    }
    return Pressable(
      label: title,
      value: shown,
      onPressed: tap,
      borderRadius: BorderRadius.circular(_rowRadius),
      surface: surface,
      excludeSemantics: false,
      child: Semantics(
        expanded: expanded,
        child: ExcludeSemantics(child: content),
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(child: Icon(icon));
  }
}
