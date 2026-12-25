import 'package:flutter/material.dart';

import '../theme.dart';

/// The look of the text fields of the app.
InputDecoration fieldDecoration({String? hint, Widget? suffix}) {
  OutlineInputBorder border(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(CnvSizes.buttonRadius), borderSide: BorderSide(color: c));
  return InputDecoration(
    hintText: hint,
    hintStyle: CnvText.body.copyWith(color: CnvColors.textMuted),
    filled: true,
    fillColor: CnvColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    suffixIcon: suffix,
    enabledBorder: border(CnvColors.border),
    focusedBorder: border(CnvColors.accent),
    border: border(CnvColors.border),
  );
}

/// A field with its name written above it, as in the Accedi page.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Semantics(label: label, child: child),
      ],
    );
  }
}
