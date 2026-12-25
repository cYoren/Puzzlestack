import 'package:flutter/widgets.dart';

/// Keeps a puzzle whole when the deal card is shorter than it is wide.
///
/// Every puzzle is laid out for a portrait card. In a short desktop window
/// (1280x720 gives a card body of about 560x496) many boards, sized by
/// width, ran off the bottom of the card. When the card is landscape-shaped
/// and shorter than [designHeight], the puzzle is laid out at [designHeight]
/// and scaled down to fit, so nothing is cut off. Portrait cards (phones) are
/// left exactly as they were.
class ShortCardFit extends StatelessWidget {
  const ShortCardFit({super.key, required this.child, this.designHeight = 600});

  final Widget child;
  final double designHeight;

  /// Whether a body of [size] gets scaled.
  static bool scales(Size size, {double designHeight = 600}) =>
      size.height < designHeight && size.height < size.width;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight || !constraints.hasBoundedWidth) {
          return child;
        }
        final size = constraints.biggest;
        if (!scales(size, designHeight: designHeight)) return child;
        return FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: size.width,
            height: designHeight,
            child: child,
          ),
        );
      },
    );
  }
}
