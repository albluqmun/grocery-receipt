import 'dart:async';

import 'package:flutter/material.dart';

/// Search field that reports the text once the typing pauses, and an empty text at once.
class DebouncedSearchField extends StatefulWidget {
  /// Owned by the caller, so it can read and clear the text.
  final TextEditingController controller;
  final void Function(String) onChanged;
  final Duration debounce;

  const DebouncedSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.debounce = const Duration(milliseconds: 300),
  });

  @override
  State<DebouncedSearchField> createState() => _DebouncedSearchFieldState();
}

class _DebouncedSearchFieldState extends State<DebouncedSearchField> {
  Timer? _timer;
  late String _text = widget.controller.text;

  @override
  void initState() {
    super.initState();
    // Not TextField.onChanged, which misses a text cleared from outside.
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _timer?.cancel();
    super.dispose();
  }

  void _onControllerChanged() {
    final text = widget.controller.text;
    if (text == _text) return; // only the cursor moved
    setState(() => _text = text);
    _timer?.cancel();
    if (text.isEmpty) {
      widget.onChanged(text);
    } else {
      _timer = Timer(widget.debounce, () => widget.onChanged(text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color),
        );
    return TextField(
      controller: widget.controller,
      decoration: InputDecoration(
        filled: true,
        fillColor: colors.surface,
        hintText: 'Buscar productos…',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Borrar',
                onPressed: widget.controller.clear,
              ),
        enabledBorder: border(colors.outlineVariant),
        focusedBorder: border(colors.primary),
      ),
    );
  }
}
