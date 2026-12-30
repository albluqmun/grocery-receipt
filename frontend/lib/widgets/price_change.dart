import 'package:flutter/material.dart';

import '../utils/formatters.dart';

const _fallColor = Color(0xFF2E6B2F);

/// Arrow and amount of a price rise or fall. [difference] must not be zero.
class PriceChange extends StatelessWidget {
  final double difference;
  final String suffix;

  const PriceChange({super.key, required this.difference, this.suffix = ''});

  @override
  Widget build(BuildContext context) {
    final rose = difference > 0;
    final text = '${formatPrice(difference.abs())}$suffix';
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${rose ? 'sube' : 'baja'} $text',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            rose ? Icons.arrow_drop_up : Icons.arrow_drop_down,
            color: rose ? Theme.of(context).colorScheme.error : _fallColor,
          ),
          Flexible(child: Text(text)),
        ],
      ),
    );
  }
}
