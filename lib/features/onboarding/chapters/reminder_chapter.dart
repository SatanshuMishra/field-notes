import 'dart:math' as math;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/feedback/toast.dart';
import 'package:field_notes/design/flowers/flower_bloom.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/settings_fields/settings_time_field.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/icon_sticker_button.dart';
import 'package:field_notes/domain/mood/mood.dart';
import 'package:field_notes/domain/services/reminder_service.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/onboarding/onboarding_frame.dart';
import 'package:field_notes/features/onboarding/reminder_choice.dart';
import 'package:field_notes/features/reminders/local_notifications_reminder_scheduler.dart';
import 'package:field_notes/features/reminders/notifications_off_notice.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/features/reminders/reminder_schedule_labels.dart';
import 'package:field_notes/features/reminders/reminder_scheduler.dart';
import 'package:field_notes/features/settings/sections/reminders_sound_section.dart'
    show TimeOfDayPicker, showSettingsTimePicker;
import 'package:material_ui/material_ui.dart' show TimeOfDay;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String _kicker = 'and you';
const String _title = 'When should we check in?';
const String _noTime = '—';
const String _offLabel = 'Not now';
const String _offCaption = 'no nudge';
const String _offClock = 'off';
const String _offBody = 'No nudges. Your meadow waits quietly.';
const String _goOnHelp =
    'You can still go on. Reminders stay off until notifications are on.';

const Key reminderTimeKey = ValueKey<String>('reminder-time');
const Key reminderPreviewKey = ValueKey<String>('reminder-preview');
const Key reminderChapterCustomTimeKey = ValueKey<String>(
  'reminder-chapter-custom-time',
);

Key reminderChoiceKey(ReminderChoice choice) =>
    ValueKey<String>('reminder-choice-${choice.name}');

const List<ReminderChoice> _choices = ReminderChoice.values;

const double _sidebarBodyGap = 62;
const double _sidebarBottom = 72;
const double _sidebarMargin = 16;
const double _sidebarTimeSize = 88;
const double _sidebarTimeTracking = -1.76;
const double _sidebarTimeGap = 22;
const double _sidebarPreviewWidth = 380;
const double _sidebarPreviewHeight = 62;
const double _sidebarChoicesGap = 30;
const double _sidebarChoiceWidth = 104;
const double _sidebarChoiceHeight = 58;
const double _sidebarChoiceInset = 8;
const double _sidebarChoiceGap = 8;
const double _sidebarHelpGap = 16;
const double _customTimeGap = 14;

const double _sidebarHeadingSide = 40;
const double _bottomBarHeadingSide = 20;
const double _bottomBarSide = 16;
const double _bottomBarClearance = 14;
const double _bottomBarTimeSize = 72;
const double _bottomBarTimeGap = 18;
const double _bottomBarPreviewHeight = 64;
const double _bottomBarHelpGap = 12;
const double _rowHeight = 56;
const EdgeInsets _rowPadding = EdgeInsets.symmetric(
  horizontal: 14,
  vertical: 8,
);
const double _rowGap = 12;
const double _radioSize = 22;
const double _radioRing = 2;
const double _radioDot = 10;

const double _outline = 1.5;
const double _rowRule = 1;
const BorderRadius _choiceRadius = BorderRadius.all(
  Radius.circular(Shapes.radiusControl),
);
const BorderRadius _cardRadius = BorderRadius.all(
  Radius.circular(Shapes.radiusLg),
);
const BorderRadius _cardInnerRadius = BorderRadius.all(
  Radius.circular(16 - _outline),
);

const BorderRadius _previewRadius = BorderRadius.all(Radius.circular(14));
const EdgeInsets _previewPadding = EdgeInsets.symmetric(
  horizontal: 12,
  vertical: 8,
);
const double _previewGap = 10;
const double _previewIcon = 34;
const double _previewIconPadding = 4;
const double _previewFlower =
    _previewIcon - 2 * (_previewIconPadding + _outline);
const BorderRadius _previewIconRadius = BorderRadius.all(Radius.circular(9));
const double _previewAlpha = 0.96;
const int _previewShadowAlpha = 0x73;
const Offset _previewShadowOffset = Offset(0, 12);
const double _previewShadowBlur = 26;
const double _previewShadowSpread = -12;
const double _offOpacity = 0.35;
const double _helpLineGap = 8;

const ColorFilter _quiet = ColorFilter.matrix(<double>[
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0,
  0,
  0,
  _offOpacity,
  0,
]);

const Duration _headingRise = Duration(milliseconds: 500);
const Duration _rowsRise = Duration(milliseconds: 500);
const Duration _rowsDelay = Duration(milliseconds: 200);
const Duration _previewDrop = Duration(milliseconds: 450);
const Duration _selectFade = Duration(milliseconds: 150);
const Duration _dotPop = Duration(milliseconds: 200);
const Duration _helpRise = Duration(milliseconds: 300);

const double _travel = 14;
const Cubic _dropCurve = Cubic(0.2, 0.9, 0.3, 1.2);
const Cubic _dotCurve = Cubic(0.2, 0.9, 0.3, 1.3);

const List<FontFeature> _tabular = <FontFeature>[FontFeature.tabularFigures()];

List<ReminderSlot> _slots(ReminderChoice choice, ReminderTime customTime) =>
    switch (choice.schedule) {
      final ReminderSchedule schedule => const ReminderService().slotsFor(
        schedule,
        customTime,
      ),
      null => const <ReminderSlot>[],
    };

List<ReminderSlot> _ownSlots(ReminderChoice choice, ReminderTime customTime) {
  final List<ReminderSlot> slots = _slots(choice, customTime);
  return slots.length == 1
      ? slots
      : <ReminderSlot>[
          for (final ReminderSlot slot in slots)
            if (slot.nudge != ReminderNudge.lastCall) slot,
        ];
}

String _clocks(
  BuildContext context,
  ReminderChoice choice,
  ReminderTime customTime,
) => <String>[
  for (final ReminderSlot slot in _ownSlots(choice, customTime))
    reminderClockLabel(context, slot.time),
].join(' · ');

String _bigTime(
  BuildContext context,
  ReminderChoice choice,
  ReminderTime customTime,
) => choice.schedule == null ? _noTime : _clocks(context, choice, customTime);

String _previewClock(
  BuildContext context,
  ReminderChoice choice,
  ReminderTime customTime,
) => switch (_slots(choice, customTime)) {
  <ReminderSlot>[final ReminderSlot first, ...] => reminderClockLabel(
    context,
    first.time,
  ),
  _ => _offClock,
};

String _previewBody(ReminderChoice choice, ReminderTime customTime) =>
    switch (_slots(choice, customTime)) {
      <ReminderSlot>[final ReminderSlot first, ...] =>
        const ReminderService().bodyFor(first.nudge, const ReminderDay()),
      _ => _offBody,
    };

String _choiceTitle(ReminderChoice choice) => switch (choice.schedule) {
  final ReminderSchedule schedule => reminderScheduleTitle(schedule),
  null => _offLabel,
};

String _sidebarCaption(
  BuildContext context,
  ReminderChoice choice,
  ReminderTime customTime,
) => choice.schedule == null
    ? _offCaption
    : _clocks(context, choice, customTime);

String _rowCaption(BuildContext context, ReminderChoice choice) =>
    switch (choice.schedule) {
      final ReminderSchedule schedule => reminderScheduleDetail(
        context,
        schedule,
      ),
      null => "You'll open it when you want",
    };

class ReminderChapter extends ConsumerWidget {
  const ReminderChapter({
    super.key,
    required this.layout,
    this.pickTime = showSettingsTimePicker,
  });

  final ShellLayout layout;
  final TimeOfDayPicker pickTime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final OnboardingFlow flow = ref.watch(onboardingControllerProvider);
    if (flow is! OnboardingFlowRunning) {
      return const SizedBox.expand();
    }
    final ReminderChoice choice = flow.draft.reminder;
    final ReminderTime customTime = flow.draft.customTime;
    final OnboardingController controller = ref.read(
      onboardingControllerProvider.notifier,
    );
    final ValueChanged<ReminderChoice> onChoose = controller.chooseReminder;
    Future<void> onCustomTime() async {
      final TimeOfDay? picked = await pickTime(
        context,
        TimeOfDay(hour: customTime.hour, minute: customTime.minute),
      );
      if (picked != null) {
        controller.chooseCustomTime(
          ReminderTime(hour: picked.hour, minute: picked.minute),
        );
      }
    }

    final bool notificationsOff =
        flow.draft.notificationsOff &&
        choice.schedule != null &&
        ref.watch(reminderPermissionStatusProvider).value !=
            ReminderPermission.granted;
    return SizedBox.expand(
      child: switch (layout) {
        ShellLayout.sidebar => _SidebarReminder(
          choice: choice,
          customTime: customTime,
          onChoose: onChoose,
          onCustomTime: onCustomTime,
          notificationsOff: notificationsOff,
        ),
        ShellLayout.bottomBar => _BottomBarReminder(
          choice: choice,
          customTime: customTime,
          onChoose: onChoose,
          onCustomTime: onCustomTime,
          notificationsOff: notificationsOff,
        ),
      },
    );
  }
}

class _SidebarReminder extends StatelessWidget {
  const _SidebarReminder({
    required this.choice,
    required this.customTime,
    required this.onChoose,
    required this.onCustomTime,
    required this.notificationsOff,
  });

  final ReminderChoice choice;
  final ReminderTime customTime;
  final ValueChanged<ReminderChoice> onChoose;
  final VoidCallback onCustomTime;
  final bool notificationsOff;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        const _Rise(
          duration: _headingRise,
          child: _Heading(layout: ShellLayout.sidebar),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              _sidebarMargin,
              _sidebarBodyGap,
              _sidebarMargin,
              _sidebarBottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _BigTime(
                      choice: choice,
                      customTime: customTime,
                      size: _sidebarTimeSize,
                      tracking: _sidebarTimeTracking,
                    ),
                  ),
                  const SizedBox(height: _sidebarTimeGap),
                  SizedBox(
                    width: _sidebarPreviewWidth,
                    child: _Preview(
                      choice: choice,
                      customTime: customTime,
                      height: _sidebarPreviewHeight,
                      bodySize: 12.5,
                    ),
                  ),
                  const SizedBox(height: _sidebarChoicesGap),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (final (int index, ReminderChoice option)
                            in _choices.indexed) ...<Widget>[
                          if (index > 0)
                            const SizedBox(width: _sidebarChoiceGap),
                          _ChoiceButton(
                            key: reminderChoiceKey(option),
                            choice: option,
                            customTime: customTime,
                            selected: option == choice,
                            onPressed: () => onChoose(option),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (choice == ReminderChoice.custom) ...<Widget>[
                    const SizedBox(height: _customTimeGap),
                    _CustomTimeField(time: customTime, onTap: onCustomTime),
                  ],
                  if (notificationsOff) ...<Widget>[
                    const SizedBox(height: _sidebarHelpGap),
                    const _NotificationsHelp(),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BottomBarReminder extends StatelessWidget {
  const _BottomBarReminder({
    required this.choice,
    required this.customTime,
    required this.onChoose,
    required this.onCustomTime,
    required this.notificationsOff,
  });

  final ReminderChoice choice;
  final ReminderTime customTime;
  final ValueChanged<ReminderChoice> onChoose;
  final VoidCallback onCustomTime;
  final bool notificationsOff;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets insets = MediaQuery.paddingOf(context);
    final double gesture = math.max(
      insets.bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return Padding(
      padding: EdgeInsets.only(
        top: insets.top + onboardingPhoneTitleTop,
        bottom: gesture + onboardingControlBarReserve + _bottomBarClearance,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const _Rise(
            duration: _headingRise,
            child: _Heading(layout: ShellLayout.bottomBar),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints area) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _bottomBarSide,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: area.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: _BigTime(
                                      choice: choice,
                                      customTime: customTime,
                                      size: _bottomBarTimeSize,
                                    ),
                                  ),
                                  const SizedBox(height: _bottomBarTimeGap),
                                  _Preview(
                                    choice: choice,
                                    customTime: customTime,
                                    height: _bottomBarPreviewHeight,
                                    bodySize: 11.5,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (notificationsOff) ...<Widget>[
                            const _NotificationsHelp(),
                            const SizedBox(height: _bottomBarHelpGap),
                          ],
                          _Rise(
                            duration: _rowsRise,
                            delay: _rowsDelay,
                            child: _ChoiceRows(
                              choice: choice,
                              onChoose: onChoose,
                            ),
                          ),
                          if (choice == ReminderChoice.custom) ...<Widget>[
                            const SizedBox(height: _customTimeGap),
                            _CustomTimeField(
                              time: customTime,
                              onTap: onCustomTime,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.layout});

  final ShellLayout layout;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool sidebar = layout == ShellLayout.sidebar;
    final TextAlign align = sidebar ? TextAlign.center : TextAlign.start;
    return Padding(
      padding: sidebar
          ? const EdgeInsets.fromLTRB(
              _sidebarHeadingSide,
              onboardingTitleTop,
              _sidebarHeadingSide,
              0,
            )
          : const EdgeInsets.symmetric(horizontal: _bottomBarHeadingSide),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: sidebar
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _kicker,
            textAlign: align,
            style: TextStyle(
              fontFamily: TypographyTokens.accent,
              fontSize: sidebar ? 21 : 18,
              fontWeight: FontWeight.w600,
              color: colors.accentInk,
            ),
          ),
          Semantics(
            header: true,
            child: Text(
              _title,
              textAlign: align,
              style: TextStyle(
                fontFamily: TypographyTokens.serif,
                fontSize: sidebar ? 44 : 28,
                fontWeight: FontWeight.w500,
                height: sidebar ? 1.05 : 1.08,
                color: colors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomTimeField extends StatelessWidget {
  const _CustomTimeField({required this.time, required this.onTap});

  final ReminderTime time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SettingsTimeField(
        key: reminderChapterCustomTimeKey,
        semanticLabel: reminderScheduleTitle(ReminderSchedule.custom),
        value: TimeOfDay(hour: time.hour, minute: time.minute),
        onTap: onTap,
      ),
    );
  }
}

class _BigTime extends StatelessWidget {
  const _BigTime({
    required this.choice,
    required this.customTime,
    required this.size,
    this.tracking,
  });

  final ReminderChoice choice;
  final ReminderTime customTime;
  final double size;
  final double? tracking;

  @override
  Widget build(BuildContext context) {
    return Text(
      _bigTime(context, choice, customTime),
      key: reminderTimeKey,
      textAlign: TextAlign.center,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TypographyTokens.serif,
        fontSize: size,
        fontWeight: FontWeight.w500,
        height: 1,
        letterSpacing: tracking,
        fontFeatures: _tabular,
        color: context.colors.ink,
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.choice,
    required this.customTime,
    required this.height,
    required this.bodySize,
  });

  final ReminderChoice choice;
  final ReminderTime customTime;
  final double height;
  final double bodySize;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool quiet = choice.schedule == null;
    final Widget banner = Container(
      constraints: BoxConstraints(minHeight: height),
      padding: _previewPadding,
      decoration: BoxDecoration(
        color: colors.cardBright.withValues(alpha: _previewAlpha),
        borderRadius: _previewRadius,
        border: Border.all(color: colors.ink20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colors.shadowTint(_previewShadowAlpha),
            offset: _previewShadowOffset,
            blurRadius: _previewShadowBlur,
            spreadRadius: _previewShadowSpread,
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          ExcludeSemantics(
            child: Container(
              width: _previewIcon,
              height: _previewIcon,
              padding: const EdgeInsets.all(_previewIconPadding),
              decoration: BoxDecoration(
                color: colors.cardWarm,
                borderRadius: _previewIconRadius,
                border: Border.all(color: colors.line, width: _outline),
              ),
              child: FlowerBloom.forMood(Mood.happy, size: _previewFlower),
            ),
          ),
          const SizedBox(width: _previewGap),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        reminderNotificationTitle,
                        style: TextStyle(
                          fontFamily: TypographyTokens.sans,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    Text(
                      _previewClock(context, choice, customTime),
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: TypographyTokens.sans,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        fontFeatures: _tabular,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  _previewBody(choice, customTime),
                  style: TextStyle(
                    fontFamily: TypographyTokens.sans,
                    fontSize: bodySize,
                    fontWeight: FontWeight.w400,
                    color: colors.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return MergeSemantics(
      key: reminderPreviewKey,
      child: _Drop(
        key: ValueKey<ReminderChoice>(choice),
        child: quiet
            ? ColorFiltered(colorFilter: _quiet, child: banner)
            : banner,
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    super.key,
    required this.choice,
    required this.customTime,
    required this.selected,
    required this.onPressed,
  });

  final ReminderChoice choice;
  final ReminderTime customTime;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final String title = _choiceTitle(choice);
    final String caption = _sidebarCaption(context, choice, customTime);
    return Pressable(
      label: '$title, $caption',
      selected: selected,
      onPressed: onPressed,
      borderRadius: _choiceRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => HoverFill(
        hovered: hovered,
        borderRadius: _choiceRadius,
        surface: selected ? FocusRingSurface.dark : FocusRingSurface.light,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : _selectFade,
          constraints: const BoxConstraints(
            minWidth: _sidebarChoiceWidth,
            minHeight: _sidebarChoiceHeight,
          ),
          padding: const EdgeInsets.symmetric(horizontal: _sidebarChoiceInset),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Palette.coral : colors.cardWarm,
            borderRadius: _choiceRadius,
            border: Border.all(
              color: selected ? colors.line : colors.ink30,
              width: _outline,
            ),
            boxShadow: selected
                ? context.shadows.emphasis
                : const <BoxShadow>[],
          ),
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TypographyTokens.sans,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: selected ? Palette.onAccent : colors.ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  caption,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TypographyTokens.sans,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    fontFeatures: _tabular,
                    color: selected ? Palette.onAccent : colors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceRows extends StatelessWidget {
  const _ChoiceRows({required this.choice, required this.onChoose});

  final ReminderChoice choice;
  final ValueChanged<ReminderChoice> onChoose;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.cardWarm,
        borderRadius: _cardRadius,
        border: Border.all(color: colors.ink22, width: _outline),
      ),
      child: ClipRRect(
        borderRadius: _cardInnerRadius,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final (int index, ReminderChoice option) in _choices.indexed)
              _ChoiceRow(
                key: reminderChoiceKey(option),
                choice: option,
                selected: option == choice,
                last: index == _choices.length - 1,
                onPressed: () => onChoose(option),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    super.key,
    required this.choice,
    required this.selected,
    required this.last,
    required this.onPressed,
  });

  final ReminderChoice choice;
  final bool selected;
  final bool last;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool still = MediaQuery.disableAnimationsOf(context);
    final String label = _choiceTitle(choice);
    final String caption = _rowCaption(context, choice);
    return Pressable(
      checked: selected,
      inMutuallyExclusiveGroup: true,
      label: '$label, $caption',
      onPressed: onPressed,
      placement: FocusRingPlacement.edge,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => HoverFill(
        hovered: hovered,
        borderRadius: BorderRadius.zero,
        child: AnimatedContainer(
          duration: still ? Duration.zero : _selectFade,
          constraints: const BoxConstraints(minHeight: _rowHeight),
          padding: _rowPadding,
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: selected ? colors.cardLight : colors.cardLight.withAlpha(0),
            border: last
                ? null
                : Border(
                    bottom: BorderSide(color: colors.ink12, width: _rowRule),
                  ),
          ),
          child: ExcludeSemantics(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        label,
                        style: TextStyle(
                          fontFamily: TypographyTokens.sans,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: selected ? colors.accentInk : colors.ink,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        caption,
                        style: TextStyle(
                          fontFamily: TypographyTokens.sans,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          fontFeatures: _tabular,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: _rowGap),
                _Radio(selected: selected, still: still),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.selected, required this.still});

  final bool selected;
  final bool still;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _radioSize,
      height: _radioSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? Palette.coral : context.colors.ink35,
          width: _radioRing,
        ),
      ),
      child: AnimatedScale(
        scale: selected ? 1 : 0,
        duration: still ? Duration.zero : _dotPop,
        curve: _dotCurve,
        child: const SizedBox.square(
          dimension: _radioDot,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Palette.coral,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationsHelp extends StatelessWidget {
  const _NotificationsHelp();

  void _report(BuildContext context, String message) {
    if (context.mounted) {
      showTransientToast(context, message, glyph: IconStickerGlyph.close);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Rise(
      duration: _helpRise,
      child: Semantics(
        container: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            NotificationsOffNotice(
              layout: NotificationsOffLayout.centred,
              onFeedback: (String message) => _report(context, message),
            ),
            const SizedBox(height: _helpLineGap),
            Semantics(
              container: true,
              child: Text(
                _goOnHelp,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: TypographyTokens.sans,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: context.colors.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _EntranceFrame = Widget Function(double progress, Widget child);

class _Entrance extends StatefulWidget {
  const _Entrance({
    required this.duration,
    required this.delay,
    required this.frame,
    required this.child,
  });

  final Duration duration;
  final Duration delay;
  final _EntranceFrame frame;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1;
    } else if (_clock.isDismissed) {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  double get _progress {
    final int delay = widget.delay.inMicroseconds;
    final int duration = widget.duration.inMicroseconds;
    final double elapsed = _clock.value * (delay + duration);
    return duration == 0 ? 1 : ((elapsed - delay) / duration).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _clock,
      child: widget.child,
      builder: (BuildContext context, Widget? child) =>
          widget.frame(_progress, child!),
    );
  }
}

class _Rise extends StatelessWidget {
  const _Rise({
    required this.duration,
    this.delay = Duration.zero,
    required this.child,
  });

  final Duration duration;
  final Duration delay;
  final Widget child;

  static Widget _frame(double progress, Widget child) {
    final double eased = Curves.ease.transform(progress);
    return Opacity(
      opacity: eased,
      alwaysIncludeSemantics: true,
      child: Transform.translate(
        offset: Offset(0, _travel * (1 - eased)),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _Entrance(
      duration: duration,
      delay: delay,
      frame: _frame,
      child: child,
    );
  }
}

class _Drop extends StatelessWidget {
  const _Drop({super.key, required this.child});

  final Widget child;

  static Widget _frame(double progress, Widget child) {
    final double eased = _dropCurve.transform(progress);
    return Opacity(
      opacity: eased.clamp(0.0, 1.0),
      alwaysIncludeSemantics: true,
      child: Transform.translate(
        offset: Offset(0, -_travel * (1 - eased)),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _Entrance(
      duration: _previewDrop,
      delay: Duration.zero,
      frame: _frame,
      child: child,
    );
  }
}
