import 'package:flutter/material.dart';

class AppSearchField extends StatelessWidget {
  const AppSearchField({this.controller, this.onChanged, super.key});

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: const InputDecoration(
        hintText: 'ရှာဖွေရန်',
        prefixIcon: Icon(Icons.search),
      ),
    );
  }
}

class AppFormField extends StatelessWidget {
  const AppFormField({required this.label, this.hintText, this.prefixIcon, super.key});

  final String label;
  final String? hintText;
  final IconData? prefixIcon;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
      ),
    );
  }
}
