import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final String? errorText;
  final String? hintText;
  final FormFieldValidator<String>? validator;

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
    this.errorText,
    this.hintText,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      initialValue: controller == null ? initialValue : null,
      keyboardType: keyboardType,
      inputFormatters: keyboardType == TextInputType.number 
          ? [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))]
          : null,
      obscureText: obscureText,
      onChanged: onChanged,
      enabled: enabled,
      validator: validator,
      decoration: InputDecoration(
        prefixIcon: prefixIcon,
        labelText: label,
        suffixIcon: suffixIcon,
        helperText: helperText,
        errorText: errorText,
        hintText: hintText,
      ),
    );
  }
}
