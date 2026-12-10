import 'package:flutter/widgets.dart';

const Duration glyphCrossFadeDuration = Duration(milliseconds: 160);

class GlyphCrossFade extends StatelessWidget {
  const GlyphCrossFade({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return AnimatedSwitcher(duration: glyphCrossFadeDuration, child: child);
  }
}
