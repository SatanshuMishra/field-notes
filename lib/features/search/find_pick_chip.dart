import 'dart:math' as math;

import 'package:field_notes/design/flowers/flowers.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/log_drawings/log_drawing.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:material_ui/material_ui.dart';

const String findWouldFindNothing = 'would find nothing';

const ValueKey<String> pickChipBadgeKey = ValueKey<String>('pick-chip-badge');
const ValueKey<String> pickChipFaceKey = ValueKey<String>('pick-chip-face');

const double _phoneHeight = 40;
const double _compactHeight = 38;
const double _phoneGap = 9;
const double _compactGap = 6;
const double _phoneDrawing = 24;
const double _compactDrawing = 22;
const double _phoneLeading = 12;
const double _compactLeading = 9;
const double _phoneTrailing = 16;
const double _compactTrailing = 12;
const double _pickedOutlineWidth = 2;
const double _badgeExtent = 15;
const double _badgeOutlineWidth = 1.5;
const double _badgeCheckSize = 10;
const Offset _badgeOverhang = Offset(5, 4);
const double _unavailableOpacity = 0.34;

String findKindLabel(EntryType kind) => switch (kind) {
  EntryType.text => 'Notes',
  EntryType.voice => 'Voice',
  EntryType.video => 'Video',
};

LogDrawingKind findKindDrawing(EntryType kind) => switch (kind) {
  EntryType.text => LogDrawingKind.note,
  EntryType.voice => LogDrawingKind.voice,
  EntryType.video => LogDrawingKind.video,
};

class FindPickDrawing extends StatelessWidget {
  const FindPickDrawing.kind(EntryType this.kind, {super.key, this.size = 22})
    : mood = null;

  const FindPickDrawing.mood(Mood this.mood, {super.key, this.size = 22})
    : kind = null;

  final EntryType? kind;
  final Mood? mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Mood? shownMood = mood;
    final EntryType? shownKind = kind;
    final Widget drawing = shownMood != null
        ? FlowerBloom.forMood(shownMood, size: size)
        : LogDrawing(
            kind: findKindDrawing(shownKind!),
            cut: LogDrawingCut.small,
            height: size,
          );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Center(child: drawing),
      ),
    );
  }
}

class PickChip extends StatelessWidget {
  const PickChip.kind(
    EntryType this.kind, {
    super.key,
    required this.picked,
    required this.available,
    required this.onToggle,
    this.compact = false,
  }) : mood = null;

  const PickChip.mood(
    Mood this.mood, {
    super.key,
    required this.picked,
    required this.available,
    required this.onToggle,
    this.compact = false,
  }) : kind = null;

  final EntryType? kind;
  final Mood? mood;
  final bool picked;
  final bool available;
  final VoidCallback onToggle;
  final bool compact;

  String get label {
    final Mood? shownMood = mood;
    return shownMood != null ? shownMood.label : findKindLabel(kind!);
  }

  bool get _enabled => picked || available;

  @override
  Widget build(BuildContext context) {
    final double height = compact ? _compactHeight : _phoneHeight;
    final double tapHeight = math.max(
      height,
      minTargetOn(Theme.of(context).platform),
    );
    final BorderRadius radius = BorderRadius.circular(height / 2);
    final bool enabled = _enabled;
    return Pressable(
      label: enabled ? label : '$label, $findWouldFindNothing',
      selected: picked,
      onPressed: enabled ? onToggle : null,
      borderRadius: radius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: tapHeight),
        child: Center(
          widthFactor: 1,
          child: Opacity(
            opacity: enabled ? 1 : _unavailableOpacity,
            child: _ChipFace(
              height: height,
              radius: radius,
              compact: compact,
              picked: picked,
              hovered: hovered,
              drawing: _drawing(compact ? _compactDrawing : _phoneDrawing),
              label: label,
            ),
          ),
        ),
      ),
    );
  }

  Widget _drawing(double size) {
    final Mood? shownMood = mood;
    return shownMood != null
        ? FindPickDrawing.mood(shownMood, size: size)
        : FindPickDrawing.kind(kind!, size: size);
  }
}

class _ChipFace extends StatelessWidget {
  const _ChipFace({
    required this.height,
    required this.radius,
    required this.compact,
    required this.picked,
    required this.hovered,
    required this.drawing,
    required this.label,
  });

  final double height;
  final BorderRadius radius;
  final bool compact;
  final bool picked;
  final bool hovered;
  final Widget drawing;
  final String label;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final FieldNotesTextStyles textStyles = context.textStyles;
    final BorderSide outline = picked
        ? const BorderSide(color: Palette.coral, width: _pickedOutlineWidth)
        : BorderSide(color: colors.line, width: Shapes.outlineWidth);
    return DecoratedBox(
      key: pickChipFaceKey,
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.fromBorderSide(outline),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: picked ? Palette.coral12 : colors.cardLight,
          borderRadius: radius,
          boxShadow: context.shadows.chip,
        ),
        child: HoverFill(
          hovered: hovered,
          borderRadius: radius,
          position: DecorationPosition.background,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: compact ? _compactLeading : _phoneLeading,
                end: compact ? _compactTrailing : _phoneTrailing,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      drawing,
                      if (picked)
                        PositionedDirectional(
                          end: -_badgeOverhang.dx,
                          bottom: -_badgeOverhang.dy,
                          child: const _CheckBadge(),
                        ),
                    ],
                  ),
                  SizedBox(width: compact ? _compactGap : _phoneGap),
                  Text(
                    label,
                    maxLines: 1,
                    style: textStyles.labelSans.copyWith(
                      color: picked ? colors.accentInk : colors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckBadge extends StatelessWidget {
  const _CheckBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: pickChipBadgeKey,
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.fromBorderSide(
          BorderSide(color: context.colors.page, width: _badgeOutlineWidth),
        ),
      ),
      child: const DecoratedBox(
        decoration: BoxDecoration(color: Palette.coral, shape: BoxShape.circle),
        child: SizedBox.square(
          dimension: _badgeExtent,
          child: Icon(
            Icons.check_rounded,
            size: _badgeCheckSize,
            color: Palette.onAccent,
          ),
        ),
      ),
    );
  }
}
