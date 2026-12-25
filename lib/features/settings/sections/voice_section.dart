import 'dart:async';

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/format/text_extent.dart';
import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/capture/audio/audio_inputs.dart';
import 'package:field_notes/data/media/audio_output.dart';
import 'package:field_notes/features/capture/audio/input_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings_feedback.dart';

const String voiceIsolationDescription =
    'Clears fans, traffic and typing from your voice.';
const String studioDescription = 'Your microphone as it is.';
const String inputProfileSaveFailed = 'Could not save your input profile.';
const String inputLevelTitle = 'Input level';
const String inputLevelHint = 'Speak to test it.';

const String _microphoneGroupLabel = 'microphone';
const String _speakerGroupLabel = 'speaker';
const String _widestVolume = '200%';
const double _percentGap = 10;
const double _phoneCardGap = 16;

const Set<TargetPlatform> _speakerPlatforms = <TargetPlatform>{
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.android,
};

String voiceProfileDescription(InputProfile profile) => switch (profile) {
  InputProfile.voiceIsolation => voiceIsolationDescription,
  InputProfile.studio => studioDescription,
};

class VoiceSection extends ConsumerWidget {
  const VoiceSection({
    super.key,
    required this.settings,
    required this.onFeedback,
    this.active = true,
  });

  final AppSettings settings;
  final SettingsFeedbackSink onFeedback;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TargetPlatform platform = Theme.of(context).platform;
    final bool speaker = active && _speakerPlatforms.contains(platform);
    final List<Widget> microphoneRows = <Widget>[
      if (active) ...const <Widget>[
        _InputDeviceField(),
        _VolumeField.input(),
        _InputLevelField(),
      ],
      _InputProfileField(
        onSaveFailed: () => onFeedback(inputProfileSaveFailed),
      ),
    ];
    const List<Widget> speakerRows = <Widget>[
      _OutputDeviceField(),
      _VolumeField.output(),
    ];
    if (resolveShellLayout(platform) == ShellLayout.bottomBar) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SettingsSection(
            title: _microphoneGroupLabel,
            children: microphoneRows,
          ),
          if (speaker) ...const <Widget>[
            SizedBox(height: _phoneCardGap),
            SettingsSection(title: _speakerGroupLabel, children: speakerRows),
          ],
        ],
      );
    }
    return SettingsSection.grouped(
      groups: <SettingsGroup>[
        SettingsGroup(label: _microphoneGroupLabel, rows: microphoneRows),
        if (speaker)
          const SettingsGroup(label: _speakerGroupLabel, rows: speakerRows),
      ],
    );
  }
}

class _InputDeviceField extends ConsumerStatefulWidget {
  const _InputDeviceField();

  @override
  ConsumerState<_InputDeviceField> createState() => _InputDeviceFieldState();
}

class _InputDeviceFieldState extends ConsumerState<_InputDeviceField>
    with AudioInputChoosing<_InputDeviceField> {
  @override
  void initState() {
    super.initState();
    unawaited(listAudioInputsNow());
  }

  @override
  Widget build(BuildContext context) {
    final String? storedId = audioSettingsOf(ref).audioInputId;
    final List<AudioInput>? inputs = audioInputs;
    final AudioInput? resolved = inputs == null
        ? null
        : resolveAudioInput(inputs, storedId);
    return SettingsFieldRow(
      key: inputDeviceRowKey,
      label: inputDeviceTitle,
      control: _VoiceControl(
        child: SettingsSelect<AudioInput?>(
          semanticLabel: inputDeviceTitle,
          menuKey: inputDeviceMenuKey,
          options: <SettingsSelectOption<AudioInput?>>[
            for (final AudioInput input in inputs ?? const <AudioInput>[])
              SettingsSelectOption<AudioInput?>(
                value: input,
                label: input.label,
              ),
          ],
          value: resolved,
          unknownValueLabel: audioInputLabel(resolved, storedId),
          onOpen: relistAudioInputs,
          onChanged: (AudioInput? input) {
            if (input != null) {
              unawaited(chooseAudioInput(input));
            }
          },
        ),
      ),
    );
  }
}

class _OutputDeviceField extends ConsumerWidget {
  const _OutputDeviceField();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? storedId = audioSettingsOf(ref).audioOutputId;
    final List<AudioOutputDevice>? outputs = ref
        .watch(audioOutputsProvider)
        .value;
    final AudioOutputDevice? resolved = outputs == null
        ? null
        : resolveAudioOutput(outputs, storedId);
    return SettingsFieldRow(
      key: outputDeviceRowKey,
      label: outputDeviceTitle,
      control: _VoiceControl(
        child: SettingsSelect<AudioOutputDevice?>(
          semanticLabel: outputDeviceTitle,
          menuKey: outputDeviceMenuKey,
          options: <SettingsSelectOption<AudioOutputDevice?>>[
            for (final AudioOutputDevice output
                in outputs ?? const <AudioOutputDevice>[])
              SettingsSelectOption<AudioOutputDevice?>(
                value: output,
                label: output.name,
              ),
          ],
          value: resolved,
          unknownValueLabel: audioOutputLabel(resolved, storedId),
          onOpen: () => ref.invalidate(audioOutputsProvider),
          onChanged: (AudioOutputDevice? output) {
            if (output != null) {
              chooseAudioOutput(ref, output);
            }
          },
        ),
      ),
    );
  }
}

class _VolumeField extends StatelessWidget {
  const _VolumeField.input() : _input = true;

  const _VolumeField.output() : _input = false;

  final bool _input;

  Widget _layout(BuildContext context, String shown, Widget slider) {
    final TextStyle style = context.textStyles.captionSans.copyWith(
      color: context.colors.mutedDeep,
    );
    final String title = _input ? inputVolumeTitle : outputVolumeTitle;
    return SettingsFieldRow(
      label: title,
      control: Row(
        children: <Widget>[
          Expanded(child: slider),
          const SizedBox(width: _percentGap),
          SizedBox(
            width: widestWordWidth(context, _widestVolume, style),
            child: ExcludeSemantics(
              child: Text(shown, textAlign: TextAlign.end, style: style),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _input
        ? AudioVolumeControl.input(key: inputVolumeRowKey, layout: _layout)
        : AudioVolumeControl.output(key: outputVolumeRowKey, layout: _layout);
  }
}

class _InputLevelField extends StatelessWidget {
  const _InputLevelField();

  @override
  Widget build(BuildContext context) {
    return const SettingsFieldRow(
      label: inputLevelTitle,
      description: inputLevelHint,
      control: SelectedInputLevelMeter(),
    );
  }
}

class _InputProfileField extends ConsumerWidget {
  const _InputProfileField({required this.onSaveFailed});

  final VoidCallback onSaveFailed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final InputProfile current = audioSettingsOf(ref).inputProfile;
    return SettingsFieldRow(
      key: inputProfileRowKey,
      label: inputProfileTitle,
      description: voiceProfileDescription(current),
      control: _VoiceControl(
        child: SettingsSegmented<InputProfile>(
          segments: <SettingsSegment<InputProfile>>[
            for (final InputProfile profile in InputProfile.values)
              SettingsSegment<InputProfile>(
                value: profile,
                label: profile.label,
              ),
          ],
          value: current,
          onChanged: (InputProfile profile) =>
              chooseInputProfile(ref, profile, onSaveFailed: onSaveFailed),
        ),
      ),
    );
  }
}

class _VoiceControl extends StatelessWidget {
  const _VoiceControl({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: minIconTargetOn(Theme.of(context).platform),
      ),
      child: child,
    );
  }
}
