import 'dart:math' as math;

import 'package:field_notes/design/motion/motion_tokens.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'find_filter.dart';
import 'find_phone_page.dart';
import 'find_pick_chip.dart';
import 'find_picks_summary.dart';
import 'find_results_list.dart';
import 'find_session.dart';
import 'find_zero_line.dart';

const String findKindOfLog = 'kind of log';
const String findHowTheDayFelt = 'how the day felt';
const String findChangeHint = 'Opens the filters';

const ValueKey<String> findPillKey = ValueKey<String>('find-pill');
const ValueKey<String> findCardKey = ValueKey<String>('find-card');
const ValueKey<String> findDesktopFiltersKey = ValueKey<String>(
  'find-desktop-filters',
);
const ValueKey<String> findDesktopMoodsKey = ValueKey<String>(
  'find-desktop-moods',
);

const EdgeInsets _pagePadding = EdgeInsets.fromLTRB(16, 16, 16, 10);
const double _headerGap = 14;
const double _fieldHeight = 46;
const double _showWidth = 190;
const double _cardShowWidth = 200;
const double _fieldToShow = 10;
const double _sectionGap = 18;
const double _kickerGap = 8;
const double _chipSpacing = 6;
const double _chipRunSpacing = 8;
const double _pillMaxWidth = 620;
const double _resultsTopGap = 18;
const double _listMaxWidth = 740;
const double _cardWidth = 720;
const double _cardEdge = 16;
const double _cardPadding = 20;
const double _cardRadius = Shapes.radiusSheet;
const int _desktopCrowdLimit = 4;
const EdgeInsets _pillPadding = EdgeInsets.symmetric(
  horizontal: 16,
  vertical: 10,
);

class FindDesktopPage extends ConsumerStatefulWidget {
  const FindDesktopPage({super.key});

  @override
  ConsumerState<FindDesktopPage> createState() => _FindDesktopPageState();
}

class _FindDesktopPageState extends ConsumerState<FindDesktopPage> {
  final FocusNode _pillFocus = FocusNode(debugLabel: 'find pill');
  final GlobalKey _pillAnchor = GlobalKey(debugLabel: 'find pill anchor');

  @override
  void dispose() {
    _pillFocus.dispose();
    super.dispose();
  }

  void _show() {
    final FindSession session = ref.read(findSessionProvider.notifier);
    session.show();
    if (ref.read(findSessionProvider).mode == FindMode.results) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  Rect _pillRect() {
    final RenderBox box =
        _pillAnchor.currentContext!.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _change() async {
    final FindSession session = ref.read(findSessionProvider.notifier);
    final Rect anchor = _pillRect();
    session.startChanging();
    final Duration motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Motion.modalPop;
    final bool? applied = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: findKeepPicksLabel,
      barrierColor: findDimScrim(context),
      transitionDuration: motion,
      pageBuilder: (
        BuildContext dialogContext,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
      ) => _CardPlacement(anchor: anchor),
      transitionBuilder:
          (
            BuildContext dialogContext,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.98, end: 1).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOut),
              ),
              alignment: Alignment.topLeft,
              child: child,
            ),
          ),
    );
    if (!mounted) {
      return;
    }
    if (applied != true &&
        ref.read(findSessionProvider).mode == FindMode.changing) {
      session.cancelChanging();
    }
    _pillFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final FindMode mode = ref.watch(
      findSessionProvider.select((FindSessionState state) => state.mode),
    );
    return Padding(
      padding: _pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          findPageHeader,
          const SizedBox(height: _headerGap),
          Expanded(
            child: switch (mode) {
              FindMode.opening => SingleChildScrollView(
                child: _DesktopFilters(onShow: _show),
              ),
              FindMode.results || FindMode.changing => _DesktopResults(
                pill: _Pill(
                  anchorKey: _pillAnchor,
                  focusNode: _pillFocus,
                  onChange: _change,
                ),
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _DesktopResults extends ConsumerWidget {
  const _DesktopResults({required this.pill});

  final Widget pill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FindSessionState state = ref.watch(findSessionProvider);
    final FindResults? results = ref.watch(findAppliedResultsProvider).value;
    final DateTime today = ref.watch(todayClockProvider)();
    if (results == null) {
      return const SizedBox.shrink();
    }
    if (results.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          pill,
          const SizedBox(height: _sectionGap),
          Text(
            findNoLongerMatchLine,
            key: findNoLongerMatchKey,
            style: context.textStyles.bodySans.copyWith(
              color: context.colors.mutedDeep,
            ),
          ),
        ],
      );
    }
    final FindSession session = ref.read(findSessionProvider.notifier);
    return FindResultsList(
      results: results,
      words: state.applied.words,
      today: today,
      sort: state.sort,
      onSort: session.setSort,
      onClearAll: session.clearAll,
      onOpenLog: (String id) => findOpenLog(context, results, id),
      leading: pill,
      listTopGap: _resultsTopGap,
      maxListWidth: _listMaxWidth,
    );
  }
}

class _Pill extends ConsumerWidget {
  const _Pill({
    required this.anchorKey,
    required this.focusNode,
    required this.onChange,
  });

  final GlobalKey anchorKey;
  final FocusNode focusNode;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FindPicks applied = ref.watch(
      findSessionProvider.select((FindSessionState state) => state.applied),
    );
    final FieldNotesColors colors = context.colors;
    const BorderRadius radius = BorderRadius.all(
      Radius.circular(Shapes.radiusLg),
    );
    return ConstrainedBox(
      key: anchorKey,
      constraints: const BoxConstraints(maxWidth: _pillMaxWidth),
      child: DecoratedBox(
        key: findPillKey,
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.fromBorderSide(
            BorderSide(color: colors.line, width: Shapes.outlineWidth),
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.cardLight,
            borderRadius: radius,
            boxShadow: context.shadows.chip,
          ),
          child: FindPicksSummary(
            picks: applied,
            crowdLimit: _desktopCrowdLimit,
            onChange: onChange,
            padding: _pillPadding,
            borderRadius: radius,
            hint: findChangeHint,
            focusNode: focusNode,
            width: FindSummaryWidth.hugsPicks,
          ),
        ),
      ),
    );
  }
}

class _CardPlacement extends StatelessWidget {
  const _CardPlacement({required this.anchor});

  final Rect anchor;

  @override
  Widget build(BuildContext context) {
    final Size window = MediaQuery.sizeOf(context);
    final double left = math.max(
      _cardEdge,
      math.min(anchor.left, window.width - _cardWidth - _cardEdge),
    );
    final double width = math.min(_cardWidth, window.width - 2 * _cardEdge);
    final double maxHeight = math.max(
      0,
      window.height - anchor.top - _cardEdge,
    );
    return Stack(
      children: <Widget>[
        Positioned(
          left: left,
          top: anchor.top,
          width: width,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: const _FilterCard(),
          ),
        ),
      ],
    );
  }
}

class _FilterCard extends StatelessWidget {
  const _FilterCard();

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    const BorderRadius radius = BorderRadius.all(Radius.circular(_cardRadius));
    return FocusScope(
      autofocus: true,
      child: DecoratedBox(
        key: findCardKey,
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.fromBorderSide(
            BorderSide(color: colors.line, width: Shapes.outlineWidth),
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.cardWarm,
            borderRadius: radius,
            boxShadow: context.shadows.emphasis,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(_cardPadding),
              child: _DesktopFilters(
                inCard: true,
                onShow: () => Navigator.of(context).pop(true),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopFilters extends ConsumerWidget {
  const _DesktopFilters({required this.onShow, this.inCard = false});

  final VoidCallback onShow;
  final bool inCard;

  void _show(WidgetRef ref) {
    if (!inCard) {
      onShow();
      return;
    }
    ref.read(findSessionProvider.notifier).show();
    if (ref.read(findSessionProvider).mode == FindMode.results) {
      onShow();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FindPicks chosen = ref.watch(
      findSessionProvider.select((FindSessionState state) => state.chosen),
    );
    final FindResults? found = ref.watch(findChosenResultsProvider).value;
    final FindAvailability availability =
        ref.watch(findChipAvailabilityProvider).value ?? FindAvailability.all;
    final FindSession session = ref.read(findSessionProvider.notifier);
    final TextStyle kicker = context.textStyles.sectionHeaderAccent;
    final Widget field = FindWordsField(
      height: _fieldHeight,
      autofocus: inCard,
      onSubmitted: () => _show(ref),
    );
    final Widget showButton = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: inCard ? _cardShowWidth : _showWidth,
      ),
      child: FindShowButton(onShow: () => _show(ref)),
    );
    return Column(
      key: findDesktopFiltersKey,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (inCard)
          field
        else
          Row(
            children: <Widget>[
              Expanded(child: field),
              const SizedBox(width: _fieldToShow),
              showButton,
            ],
          ),
        const SizedBox(height: _sectionGap),
        Row(
          children: <Widget>[
            Expanded(child: Text(findKindOfLog, style: kicker)),
            if (!chosen.isEmpty) const FindClearChosenButton(),
          ],
        ),
        const SizedBox(height: _kickerGap),
        Wrap(
          key: findKindsRowKey,
          spacing: _chipSpacing,
          runSpacing: _chipRunSpacing,
          children: <Widget>[
            for (final EntryType kind in EntryType.values)
              PickChip.kind(
                kind,
                compact: true,
                picked: chosen.kinds.contains(kind),
                available: availability.isKindAvailable(kind),
                onToggle: () => session.toggleKind(kind),
              ),
          ],
        ),
        const SizedBox(height: _sectionGap),
        Text(findHowTheDayFelt, style: kicker),
        const SizedBox(height: _kickerGap),
        Wrap(
          key: findDesktopMoodsKey,
          spacing: _chipSpacing,
          runSpacing: _chipRunSpacing,
          children: <Widget>[
            for (final Mood mood in moodOrder)
              PickChip.mood(
                mood,
                compact: true,
                picked: chosen.moods.contains(mood),
                available: availability.isMoodAvailable(mood),
                onToggle: () => session.toggleMood(mood),
              ),
          ],
        ),
        if (findNothingMatches(chosen, found)) ...<Widget>[
          const SizedBox(height: _sectionGap),
          FindZeroLine(picks: chosen, onRemove: session.removeChosen),
        ],
        if (inCard) ...<Widget>[
          const SizedBox(height: _sectionGap),
          Align(alignment: AlignmentDirectional.centerEnd, child: showButton),
        ],
      ],
    );
  }
}
