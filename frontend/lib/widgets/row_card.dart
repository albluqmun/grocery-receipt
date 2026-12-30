import 'package:flutter/material.dart';

/// White card of rows, with an optional heading and row count.
class RowCard extends StatelessWidget {
  final String? title;
  final int? count;
  final List<Widget> rows;

  const RowCard({super.key, this.title, this.count, required this.rows});

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    final title = this.title;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(header: true, child: Text(title, style: titleStyle)),
                  ),
                  if (count != null) Text('$count', style: titleStyle),
                ],
              ),
            ),
            const Divider(height: 1),
          ],
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(height: 1, indent: 12, endIndent: 12),
            row,
          ],
        ],
      ),
    );
  }
}
