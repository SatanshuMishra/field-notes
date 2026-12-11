import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/icons/nav_icons.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/icon_sticker_button.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/features/capture/core/capture.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'today_capture_buttons.dart';

const String todayNewLogLabel = 'New log';
const Key todayNewLogButtonKey = ValueKey<String>('today-new-log');

const double _newLogIconSize = 17;
const double _newLogFace = 40;
const double _newLogTarget = 48;
const BorderRadius _newLogRadius = BorderRadius.all(
  Radius.circular(_newLogFace / 2),
);

class TodayHeader extends StatelessWidget {
  const TodayHeader({
    super.key,
    required this.greeting,
    required this.longDate,
    this.actions = const <Widget>[],
  });

  final String greeting;
  final String longDate;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return PageHeader(title: longDate, eyebrow: greeting, actions: actions);
  }
}

class TodayNewLogButton extends ConsumerWidget {
  const TodayNewLogButton({super.key, required this.date});

  final String date;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    try {
      await openCapture(context, ref, date: date);
    } catch (_) {
      if (context.mounted) {
        showTransientToast(
          context,
          captureOpenErrorMessage,
          glyph: IconStickerGlyph.close,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Pressable(
      key: todayNewLogButtonKey,
      label: todayNewLogLabel,
      iconOnly: true,
      onPressed: () => _open(context, ref),
      shape: HoverShape.circle,
      borderRadius: _newLogRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => SizedBox.square(
        dimension: _newLogTarget,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Palette.coral,
              shape: BoxShape.circle,
              border: context.shadows.outline,
              boxShadow: context.shadows.emphasis,
            ),
            child: HoverFill(
              hovered: hovered,
              surface: FocusRingSurface.dark,
              shape: HoverShape.circle,
              borderRadius: _newLogRadius,
              child: const SizedBox.square(
                dimension: _newLogFace,
                child: Center(
                  child: NavIcon(
                    glyph: NavGlyph.plus,
                    color: Palette.onAccent,
                    size: _newLogIconSize,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
