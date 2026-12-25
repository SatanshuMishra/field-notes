import 'dart:math' as math;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/entry.dart';
import 'package:field_notes/domain/models/entry_type.dart';
import 'package:field_notes/features/entry_cards/compact/compact_log_card.dart';
import 'package:field_notes/features/entry_cards/media/media_resolver.dart';
import 'package:field_notes/features/onboarding/first_entry.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/onboarding/onboarding_frame.dart';
import 'package:field_notes/features/today/today_entry_feed.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String firstLogHeading = 'Your first log.';
const String firstLogMoreWays =
    'And there’s more than one way to keep a memory.';
const String firstLogFoot = 'You’ll find both on Today, once you’re set up.';
const String _kicker = 'a moment';
const String _draftEntryId = 'onboarding-first-log';

const Key firstLogPageKey = ValueKey<String>('first-log-page');
const Key firstLogCardKey = ValueKey<String>('first-log-card');

const Duration _rise = Duration(milliseconds: 500);
const Duration _cardDelay = Duration(milliseconds: 120);
const Duration _lineDelay = Duration(milliseconds: 300);
const Duration _footDelay = Duration(milliseconds: 1600);
const double _riseDistance = 12;
const double _roomyHeight = 680;
const double _cardMaxWidth = 708;

@immutable
class _FirstLogMetrics {
  const _FirstLogMetrics({
    required this.side,
    required this.top,
    required this.kickerSize,
    required this.titleSize,
    required this.cardGap,
    required this.lineGap,
    required this.lineSize,
    required this.footBottom,
    required this.footSize,
    required this.centred,
  });

  static const _FirstLogMetrics roomy = _FirstLogMetrics(
    side: 40,
    top: onboardingTitleTop,
    kickerSize: 21,
    titleSize: 44,
    cardGap: 34,
    lineGap: 48,
    lineSize: 25,
    footBottom: 74,
    footSize: 15,
    centred: true,
  );

  static const _FirstLogMetrics compact = _FirstLogMetrics(
    side: 40,
    top: 40,
    kickerSize: 18,
    titleSize: 34,
    cardGap: 20,
    lineGap: 20,
    lineSize: 23,
    footBottom: 70,
    footSize: 15,
    centred: true,
  );

  static const _FirstLogMetrics phone = _FirstLogMetrics(
    side: 16,
    top: onboardingPhoneTitleTop,
    kickerSize: 16,
    titleSize: 28,
    cardGap: 14,
    lineGap: 46,
    lineSize: 22,
    footBottom: 92,
    footSize: 15.5,
    centred: false,
  );

  static _FirstLogMetrics of(ShellLayout layout, double height) =>
      switch (layout) {
        ShellLayout.sidebar when height < _roomyHeight => compact,
        ShellLayout.sidebar => roomy,
        ShellLayout.bottomBar => phone,
      };

  final double side;
  final double top;
  final double kickerSize;
  final double titleSize;
  final double cardGap;
  final double lineGap;
  final double lineSize;
  final double footBottom;
  final double footSize;
  final bool centred;
}

final class _NoMedia implements MediaResolver {
  const _NoMedia();

  @override
  Future<ResolvedMedia> resolve(String? mediaId) async =>
      const ResolvedMedia.missing();

  @override
  ResolvedMedia? resolved(String? mediaId) => const ResolvedMedia.missing();
}

void _nothing() {}

Entry firstLogEntry(OnboardingDraft draft, DateTime keptAt) {
  final int at = keptAt.millisecondsSinceEpoch;
  return Entry(
    id: draft.noteEntryId ?? _draftEntryId,
    dayId: draft.entryDate,
    type: EntryType.text,
    createdAt: at,
    updatedAt: at,
    textContent: draft.noteText,
    title: firstNoteTitle,
  );
}

class FirstLogPage extends ConsumerStatefulWidget {
  const FirstLogPage({super.key, required this.layout});

  final ShellLayout layout;

  @override
  ConsumerState<FirstLogPage> createState() => _FirstLogPageState();
}

class _FirstLogPageState extends ConsumerState<FirstLogPage> {
  late final DateTime _keptAt = ref.read(todayClockProvider)();

  @override
  Widget build(BuildContext context) {
    final OnboardingFlow flow = ref.watch(onboardingControllerProvider);
    if (flow is! OnboardingFlowRunning) {
      return const SizedBox.expand();
    }
    final OnboardingDraft draft = flow.draft;
    final ShellLayout layout = widget.layout;
    final bool phone = layout == ShellLayout.bottomBar;
    final MediaQueryData media = MediaQuery.of(context);
    final FieldNotesColors colors = context.colors;
    return LayoutBuilder(
      key: firstLogPageKey,
      builder: (BuildContext context, BoxConstraints constraints) {
        final _FirstLogMetrics metrics = _FirstLogMetrics.of(
          layout,
          constraints.maxHeight,
        );
        final double cardWidth = math.min(
          _cardMaxWidth,
          constraints.maxWidth - metrics.side * 2,
        );
        final double bottomInset = phone
            ? math.max(media.padding.bottom, media.viewPadding.bottom)
            : 0;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.only(
                top: (phone ? media.padding.top : 0) + metrics.top,
              ),
              child: Column(
                crossAxisAlignment: metrics.centred
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.stretch,
                children: <Widget>[
                  _Rise(
                    delay: Duration.zero,
                    child: _Heading(metrics: metrics),
                  ),
                  SizedBox(height: metrics.cardGap),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: metrics.side),
                    child: Center(
                      child: SizedBox(
                        width: cardWidth,
                        child: _Rise(
                          delay: _cardDelay,
                          child: _KeptCard(
                            entry: firstLogEntry(draft, _keptAt),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: metrics.lineGap),
                  _Rise(
                    delay: _lineDelay,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: metrics.side + (phone ? 40 : 0),
                      ),
                      child: Text(
                        firstLogMoreWays,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: TypographyTokens.accent,
                          fontSize: metrics.lineSize,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                          color: colors.sage,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: metrics.side + (phone ? 40 : 0),
              right: metrics.side + (phone ? 40 : 0),
              bottom: bottomInset + metrics.footBottom,
              child: _Rise(
                delay: _footDelay,
                child: Text(
                  firstLogFoot,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: TypographyTokens.sans,
                    fontSize: metrics.footSize,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                    color: Palette.creamOnSoil,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _KeptCard extends StatelessWidget {
  const _KeptCard({required this.entry});

  final Entry entry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: firstLogCardKey,
      container: true,
      label: <String>[?entry.title, ?entry.textContent].join('\n'),
      excludeSemantics: true,
      child: ExcludeFocus(
        child: IgnorePointer(
          child: TodayFeedCardScope(
            child: CompactLogCard(
              entry: entry,
              resolver: const _NoMedia(),
              density: CompactLogDensity.feed,
              actions: CompactLogActions.none,
              onOpen: _nothing,
              onDelete: _nothing,
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.metrics});

  final _FirstLogMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final TextAlign align = metrics.centred
        ? TextAlign.center
        : TextAlign.start;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: metrics.side),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: metrics.centred
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _kicker,
            textAlign: align,
            style: TextStyle(
              fontFamily: TypographyTokens.accent,
              fontSize: metrics.kickerSize,
              fontWeight: FontWeight.w600,
              height: 1,
              color: colors.accentInk,
            ),
          ),
          Semantics(
            header: true,
            child: Text(
              firstLogHeading,
              textAlign: align,
              style: TextStyle(
                fontFamily: TypographyTokens.serif,
                fontSize: metrics.titleSize,
                fontWeight: FontWeight.w500,
                height: 1.05,
                color: colors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Rise extends StatefulWidget {
  const _Rise({required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: widget.delay + _rise,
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _clock,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double total = (widget.delay + _rise).inMicroseconds.toDouble();
        final double shown = Curves.ease.transform(
          ((_clock.value * total - widget.delay.inMicroseconds) /
                  _rise.inMicroseconds)
              .clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: shown,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, _riseDistance * (1 - shown)),
            child: child,
          ),
        );
      },
    );
  }
}
