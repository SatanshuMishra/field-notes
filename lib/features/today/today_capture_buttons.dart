import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/design/log_drawings/log_drawing.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/core/capture.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String captureOpenErrorMessage =
    "Couldn't open capture. Please try again.";

const String todayCaptureTitle = 'capture a moment';

const double _titleGap = 10;
const double _rowGap = 8;
const double _drawingHeight = 28;

LogDrawingKind _drawingKindFor(EntryType type) => switch (type) {
  EntryType.text => LogDrawingKind.note,
  EntryType.voice => LogDrawingKind.voice,
  EntryType.video => LogDrawingKind.video,
};

LogDrawingCut _drawingCutFor(StickerButtonVariant variant) =>
    variant == StickerButtonVariant.primary
    ? LogDrawingCut.smallOnRose
    : LogDrawingCut.small;

StickerButtonVariant _captureVariantFor(EntryType type) {
  return type == EntryType.text
      ? StickerButtonVariant.primary
      : StickerButtonVariant.secondary;
}

class TodayCaptureButtons extends ConsumerStatefulWidget {
  const TodayCaptureButtons({
    super.key,
    required this.date,
    this.title = todayCaptureTitle,
  });

  final String date;
  final String title;

  @override
  ConsumerState<TodayCaptureButtons> createState() =>
      _TodayCaptureButtonsState();
}

class _TodayCaptureButtonsState extends ConsumerState<TodayCaptureButtons> {
  String? _error;

  void _clearError() {
    if (!mounted || _error == null) {
      return;
    }
    setState(() => _error = null);
  }

  void _reportError() {
    if (!mounted) {
      return;
    }
    setState(() => _error = captureOpenErrorMessage);
  }

  Future<void> _openRoute(CaptureRoute route) async {
    try {
      await route.open(context, widget.date);
      _clearError();
    } catch (_) {
      _reportError();
    }
  }

  Widget _captureRow(CaptureOption option, CaptureRoute route) {
    final StickerButtonVariant variant = _captureVariantFor(option.type);
    final Widget button = StickerButton(
      label: option.label,
      variant: variant,
      icon: LogDrawing(
        kind: _drawingKindFor(option.type),
        cut: _drawingCutFor(variant),
        height: _drawingHeight,
      ),
      labelStyle: context.textStyles.captureLabelSans,
      onPressed: () => _openRoute(route),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: minTargetOn(Theme.of(context).platform),
      ),
      child: button,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CaptureRouteRegistry registry = ref.watch(captureRoutesProvider);
    final List<(CaptureOption, CaptureRoute)> orderedRoutes =
        <(CaptureOption, CaptureRoute)>[
          for (final CaptureOption option in captureOptions)
            if (registry.routeFor(option.type) case final CaptureRoute route)
              (option, route),
        ];
    final String? error = _error;
    final FieldNotesTextStyles textStyles = context.textStyles;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(widget.title, style: textStyles.sectionHeaderAccent),
        const SizedBox(height: _titleGap),
        for (final (int index, (CaptureOption option, CaptureRoute route))
            in orderedRoutes.indexed) ...<Widget>[
          if (index > 0) const SizedBox(height: _rowGap),
          _captureRow(option, route),
        ],
        if (error != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            error,
            style: textStyles.captionSans.copyWith(
              color: context.colors.dangerInk,
            ),
          ),
        ],
      ],
    );
  }
}
