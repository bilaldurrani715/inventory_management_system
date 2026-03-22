import 'package:flutter/material.dart';

class AppTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String label;
  final TextInputType? keyboardType;
  final bool obscureText;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final bool enabled;
  final String? helperText;

  const AppTextField({
    super.key,
    this.controller,
    required this.label,
    this.keyboardType,
    this.obscureText = false,
    this.initialValue,
    this.onChanged,
    this.suffixIcon,
    this.enabled = true,
    this.prefixIcon,
    this.helperText,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      initialValue: controller == null ? initialValue : null,
      keyboardType: keyboardType,
      obscureText: obscureText,
      onChanged: onChanged,
      enabled: enabled,
      decoration: InputDecoration(
        prefixIcon: prefixIcon,
        labelText: label,
        suffixIcon: suffixIcon,
      ),
    );
  }
}
