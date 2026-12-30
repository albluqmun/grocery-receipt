import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The logo on a white rounded square: its outline is navy, like the header.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      // The drawing only fills two thirds of its canvas.
      child: Transform.scale(
        scale: 1.25,
        child: SvgPicture.asset('assets/logo.svg', excludeFromSemantics: true),
      ),
    );
  }
}
