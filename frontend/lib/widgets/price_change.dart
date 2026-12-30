import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/formatters.dart';

/// Pill with the arrow and amount of a price rise or fall. [difference] must not be zero.
class PriceChange extends StatelessWidget {
  final double difference;
  final String suffix;

  const PriceChange({super.key, required this.difference, this.suffix = ''});

  @override
  Widget build(BuildContext context) {
    final rose = difference > 0;
    final text = '${formatPrice(difference.abs())}$suffix';
    final color = rose ? AppColors.riseText : AppColors.fallText;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${rose ? 'sube' : 'baja'} $text',
      child: Container(
        padding: const EdgeInsets.only(left: 2, right: 8),
        decoration: ShapeDecoration(
          color: rose ? AppColors.riseTint : AppColors.fallTint,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(rose ? Icons.arrow_drop_up : Icons.arrow_drop_down, color: color),
            Flexible(
              child: Text(
                text,
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
