import 'package:flutter/material.dart';

class CustomTextField extends StatelessWidget {
  const CustomTextField(
      {super.key,
        required this.hint,
        required this.label,
        this.controller,
        this.isPassword = false});
  final String hint;
  final String label;
  final bool isPassword;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;
        final verticalPadding = (screenHeight * 0.02).clamp(10.0, 20.0);
        final horizontalPadding = (screenWidth * 0.025).clamp(10.0, 20.0);
        final borderRadius = (screenWidth * 0.015).clamp(6.0, 12.0);
        final fontSize = (screenWidth * 0.04).clamp(14.0, 20.0);
        final borderWidth = (screenWidth * 0.003).clamp(1.5, 3.0);
        final focusedBorderWidth = (screenWidth * 0.004).clamp(2.0, 3.5);
        
        return TextField(
          obscureText: isPassword,
          controller: controller,
          style: TextStyle(
            fontSize: fontSize,
            color: Colors.black,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade600),
            contentPadding: EdgeInsets.symmetric(
              vertical: verticalPadding,
              horizontal: horizontalPadding,
            ),
            label: Text(
              label,
              style: TextStyle(color: Colors.black87),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(borderRadius),
              borderSide: BorderSide(color: Colors.blue, width: borderWidth),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(borderRadius),
              borderSide: BorderSide(color: Colors.blue, width: borderWidth),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(borderRadius),
              borderSide: BorderSide(color: Colors.blue.shade700, width: focusedBorderWidth),
            ),
          ),
        );
      },
    );
  }
}