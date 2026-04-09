import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../screens/status_selection_screen.dart';
import '../services/judge_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _judgeService = JudgeService();

  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    super.dispose();
    _email.dispose();
    _password.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;
        
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black,
                  Colors.blue.shade900,
                  Colors.black,
                ],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: Form(
                  key: _formKey,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: (screenWidth * 0.5).clamp(400.0, 600.0),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Spacer(flex: 2),
                        
                        // Title with Shadow
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'JUDGE LOGIN',
                              style: GoogleFonts.acme(
                                fontSize: (screenWidth * 0.06).clamp(32.0, 48.0),
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 2,
                                shadows: [
                                  Shadow(
                                    color: Colors.blue.withOpacity(0.8),
                                    blurRadius: (screenWidth * 0.02).clamp(10.0, 20.0),
                                  ),
                                  Shadow(
                                    color: Colors.black.withOpacity(0.5),
                                    blurRadius: (screenWidth * 0.01).clamp(5.0, 10.0),
                                    offset: const Offset(2, 2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(height: (screenHeight * 0.06).clamp(40.0, 60.0)),
                          
                          // Email Field
                          _buildTextField(
                            screenWidth: screenWidth,
                            controller: _email,
                            label: 'Email',
                            hint: 'Enter your email',
                            icon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your email';
                              }
                              if (!value.contains('@')) {
                                return 'Please enter a valid email';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: (screenHeight * 0.025).clamp(20.0, 30.0)),
                          
                          // Password Field
                          _buildTextField(
                            screenWidth: screenWidth,
                            controller: _password,
                            label: 'Password',
                            hint: 'Enter your password',
                            icon: Icons.lock_outline,
                            obscureText: _obscurePassword,
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: Colors.white70,
                              ),
                              onPressed: () {
                                setState(() => _obscurePassword = !_obscurePassword);
                              },
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your password';
                              }
                              if (value.length < 6) {
                                return 'Password must be at least 6 characters';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: (screenHeight * 0.05).clamp(30.0, 50.0)),
                          
                          // Login Button with Gradient
                          Container(
                            width: double.infinity,
                            height: (screenHeight * 0.07).clamp(50.0, 70.0),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Colors.blue, Colors.blue.shade700],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(
                                (screenWidth * 0.02).clamp(15.0, 25.0),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.blue.withOpacity(0.5),
                                  blurRadius: (screenWidth * 0.015).clamp(10.0, 20.0),
                                  spreadRadius: (screenWidth * 0.003).clamp(2.0, 5.0),
                                  offset: Offset(0, (screenHeight * 0.005).clamp(3.0, 6.0)),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _login,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    (screenWidth * 0.02).clamp(15.0, 25.0),
                                  ),
                                ),
                              ),
                              child: _isLoading
                                  ? SizedBox(
                                      width: (screenWidth * 0.03).clamp(20.0, 30.0),
                                      height: (screenWidth * 0.03).clamp(20.0, 30.0),
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          Colors.white,
                                        ),
                                      ),
                                    )
                                  : FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'LOGIN',
                                        style: GoogleFonts.acme(
                                          fontSize: (screenWidth * 0.025).clamp(16.0, 22.0),
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 1.5,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                          
                          Spacer(flex: 3),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        );
      },
    );
  }


  _login() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isLoading = true);

    try {
      // First, check if it's a judge credential
      final judgeCredential = await _judgeService.validateJudgeCredentials(
        email: _email.text.trim(),
        password: _password.text.trim(),
      );

      if (judgeCredential != null && judgeCredential['isValid'] == true) {
        // It's a judge login
        log("Judge Login Detected");
        
        // Navigate to status selection screen (don't auto-connect)
        if (mounted) {
          setState(() => _isLoading = false);
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => StatusSelectionScreen(
                roomId: judgeCredential['roomId'],
                judgeId: judgeCredential['judgeId'],
                email: _email.text.trim(),
              ),
            ),
          );
        }
      } else {
        // Regular user login not supported on mobile
        if (mounted) {
          setState(() => _isLoading = false);
          _showError('Invalid judge credentials. Only judges can login on mobile app.');
        }
      }
    } catch (e) {
      log("Login Error: $e");
      if (mounted) {
        setState(() => _isLoading = false);
        _showError('Login failed: $e');
      }
    }
  }

  Widget _buildTextField({
    required double screenWidth,
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    final borderRadius = (screenWidth * 0.015).clamp(12.0, 20.0);
    final fontSize = (screenWidth * 0.018).clamp(14.0, 18.0);
    final iconSize = (screenWidth * 0.04).clamp(20.0, 28.0);
    final padding = (screenWidth * 0.02).clamp(15.0, 20.0);
    
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      style: TextStyle(
        color: Colors.white,
        fontSize: fontSize,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: TextStyle(
          color: Colors.white54,
          fontSize: fontSize,
        ),
        labelStyle: TextStyle(
          color: Colors.white70,
          fontSize: fontSize,
        ),
        prefixIcon: Icon(icon, color: Colors.white70, size: iconSize),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white.withOpacity(0.2),
        contentPadding: EdgeInsets.symmetric(
          horizontal: padding,
          vertical: padding * 1.2,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          borderSide: BorderSide(
            color: Colors.white.withOpacity(0.4),
            width: 2,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          borderSide: BorderSide(
            color: Colors.white.withOpacity(0.4),
            width: 2,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          borderSide: const BorderSide(
            color: Colors.blue,
            width: 3,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          borderSide: const BorderSide(
            color: Colors.red,
            width: 1.5,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          borderSide: const BorderSide(
            color: Colors.red,
            width: 2.5,
          ),
        ),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }
}