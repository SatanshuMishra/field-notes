import 'dart:math' as math;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/feedback/toast.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/icons/meadow_glyphs.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/features/garden/model/year_meadow_calendar.dart';
import 'package:field_notes/features/garden/model/year_meadow_providers.dart';
import 'package:field_notes/features/garden/widgets/meadow_full_screen.dart'
    show meadowFullScreenBackdrop;
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart'
    show meadowCream;
import 'package:field_notes/features/onboarding/chapters/year_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_controls.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String meadowPickerBackLabel = 'Back';
const String meadowPickerOpensWaiting = 'Opens at midnight';
const String meadowPickerKeepFailed = "Couldn't keep this meadow. Try again.";

const Key meadowPickerBackKey = ValueKey<String>('meadow-picker-back');
const Key meadowPickerKeepKey = ValueKey<String>('meadow-picker-keep');
const Key meadowPickerWaitingKey = ValueKey<String>('meadow-picker-waiting');

const double _phoneSide = 12;
const double _phoneLift = 8;
const double _macSide = 27;
const double _macLift = 19;
const double _rowGap = 8;
const double _backGlyph = 18;
const Duration _pageFade = Duration(milliseconds: 220);

String meadowPickerKicker(int year) => 'your $year meadow';

String meadowPickerLead(int year) => 'Pick your meadow for $year.';

String meadowPickerOpenLine(int year) => "Pick where $year's flowers grow.";

String meadowPickerKeepLabel(int year) => 'Keep for $year';

String meadowPickerKeptLine(int year) => 'Kept for $year';

Route<int?> meadowPickerRoute(int year) => PageRouteBuilder<int?>(
  transitionDuration: _pageFade,
  reverseTransitionDuration: _pageFade,
  pageBuilder: (
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondary,
  ) => MeadowPickerPage(year: year),
  transitionsBuilder:
      (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondary,
        Widget child,
      ) => MediaQuery.disableAnimationsOf(context)
      ? child
      : FadeTransition(opacity: animation, child: child),
);

class MeadowPickerPage extends ConsumerStatefulWidget {
  const MeadowPickerPage({super.key, required this.year});

  final int year;

  @override
  ConsumerState<MeadowPickerPage> createState() => _MeadowPickerPageState();
}

class _MeadowPickerPageState extends ConsumerState<MeadowPickerPage> {
  int? _shown;
  bool _keeping = false;

  void _landShown(int seed) {
    if (mounted && seed != _shown) {
      setState(() => _shown = seed);
    }
  }

  void _back() {
    if (!_keeping) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _keep(int seed) async {
    if (_keeping) {
      return;
    }
    setState(() => _keeping = true);
    final ProviderContainer container = ProviderScope.containerOf(
      context,
      listen: false,
    );
    try {
      await container
          .read(settingsRepositoryProvider)
          .setYearLand(widget.year, seed);
    } catch (error) {
      debugPrint('Could not keep the land of ${widget.year}: $error');
      if (mounted) {
        setState(() => _keeping = false);
        showTransientToast(context, meadowPickerKeepFailed);
      }
      return;
    }
    container.invalidate(meadowYearLandsProvider);
    if (mounted) {
      Navigator.of(context).pop(seed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final int year = widget.year;
    final ShellLayout layout = resolveShellLayout(Theme.of(context).platform);
    final YearMeadowMoment? moment = ref.watch(yearMeadowMomentProvider).value;
    final AsyncValue<Map<int, int>> lands = ref.watch(meadowYearLandsProvider);
    final bool nextYear = moment != null && moment.nextYear == year;
    final bool locked =
        nextYear && moment.nextYearButton == NextYearButton.locked;
    final String line =
        (nextYear ? moment.pickerLine : null) ?? meadowPickerOpenLine(year);
    final int? kept = lands.value?[year];
    final int? shown = _shown;
    return PopScope<int?>(
      canPop: !_keeping,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): _back,
        },
        child: Focus(
          autofocus: true,
          child: Material(
            type: MaterialType.transparency,
            child: ColoredBox(
              color: meadowFullScreenBackdrop,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  MeadowPickingStage(
                    year: year,
                    layout: layout,
                    kicker: meadowPickerKicker(year),
                    title: line,
                    hintLead: meadowPickerLead(year),
                    locked: locked,
                    onLandShown: _landShown,
                  ),
                  _bottomRow(
                    layout: layout,
                    year: year,
                    locked: locked,
                    kept: kept,
                    shown: lands.hasValue ? shown : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomRow({
    required ShellLayout layout,
    required int year,
    required bool locked,
    required int? kept,
    required int? shown,
  }) {
    final Widget back = _BackCircle(onPressed: _back);
    if (locked) {
      return _BottomRow(
        layout: layout,
        back: back,
        waiting: const OnboardingWaitingLine(
          key: meadowPickerWaitingKey,
          text: meadowPickerOpensWaiting,
          cream: true,
        ),
      );
    }
    if (shown == null) {
      return _BottomRow(layout: layout, back: back);
    }
    if (shown == kept) {
      return _BottomRow(
        layout: layout,
        back: back,
        waiting: OnboardingWaitingLine(
          key: meadowPickerWaitingKey,
          text: meadowPickerKeptLine(year),
          cream: true,
        ),
      );
    }
    return _BottomRow(
      layout: layout,
      back: back,
      action: OnboardingForwardButton(
        key: meadowPickerKeepKey,
        backdrop: OnboardingBackdrop.meadow,
        ready: !_keeping,
        label: meadowPickerKeepLabel(year),
        onPressed: _keeping ? null : () => _keep(shown),
      ),
    );
  }
}

class _BottomRow extends StatelessWidget {
  const _BottomRow({
    required this.layout,
    required this.back,
    this.waiting,
    this.action,
  });

  final ShellLayout layout;
  final Widget back;
  final Widget? waiting;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double inset = math.max(
      media.padding.bottom,
      media.viewPadding.bottom,
    );
    final Widget? waiting = this.waiting;
    final Widget? action = this.action;
    return switch (layout) {
      ShellLayout.bottomBar => Positioned(
        left: _phoneSide,
        right: _phoneSide,
        bottom: inset + _phoneLift,
        height: onboardingCircle,
        child: Row(
          children: <Widget>[
            back,
            const SizedBox(width: _rowGap),
            Expanded(child: Center(child: waiting)),
            const SizedBox(width: _rowGap),
            action ?? const SizedBox.square(dimension: onboardingCircle),
          ],
        ),
      ),
      ShellLayout.sidebar => Positioned(
        left: _macSide,
        right: _macSide,
        bottom: _macLift,
        height: onboardingCircle,
        child: Row(children: <Widget>[back, const Spacer(), ?waiting, ?action]),
      ),
    };
  }
}

class _BackCircle extends StatelessWidget {
  const _BackCircle({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    const BorderRadius round = BorderRadius.all(
      Radius.circular(onboardingCircle / 2),
    );
    return OnboardingGlassCircle(
      child: Pressable(
        key: meadowPickerBackKey,
        label: meadowPickerBackLabel,
        tooltip: meadowPickerBackLabel,
        iconOnly: true,
        onPressed: onPressed,
        surface: FocusRingSurface.dark,
        shape: HoverShape.circle,
        borderRadius: round,
        child: SizedBox.square(
          dimension: onboardingCircle,
          child: Center(
            child: MeadowGlyph(
              path: meadowBackChevron,
              size: _backGlyph,
              color: meadowCream,
              stroke: 2.4,
            ),
          ),
        ),
      ),
    );
  }
}
