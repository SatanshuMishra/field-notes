import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:flutter/widgets.dart';

const ValueKey<String> fieldFocusRingKey = ValueKey<String>('field-focus-ring');

const double _ringGap = 2;
const FocusRingSurface _ringSurface = FocusRingSurface.light;

class FieldFocusRing extends StatefulWidget {
  const FieldFocusRing({super.key, required this.child});

  final Widget child;

  @override
  State<FieldFocusRing> createState() => _FieldFocusRingState();
}

class _FieldFocusRingState extends State<FieldFocusRing> {
  bool _focused = false;

  void _handleFocusChange(bool focused) {
    if (focused != _focused) {
      setState(() => _focused = focused);
    }
  }

  @override
  Widget build(BuildContext context) {
    final double reach = _ringGap + _ringSurface.width;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: _handleFocusChange,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          widget.child,
          if (_focused)
            Positioned(
              left: -reach,
              top: -reach,
              right: -reach,
              bottom: -reach,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: fieldFocusRingKey,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _ringSurface.colorIn(context.colors),
                      width: _ringSurface.width,
                    ),
                    borderRadius:
                        Shapes.buttonBorderRadius +
                        BorderRadius.all(Radius.circular(reach)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
