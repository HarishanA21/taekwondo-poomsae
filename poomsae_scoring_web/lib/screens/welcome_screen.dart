import 'package:flutter/material.dart';
import '../auth/login_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;
        
        // Responsive sizing with clamping
        final iconSize = (screenWidth * 0.15).clamp(60.0, 120.0);
        final titleFontSize = (screenWidth * 0.08).clamp(24.0, 48.0);
        final buttonWidth = (screenWidth * 0.4).clamp(200.0, 400.0);
        final buttonHeight = (screenHeight * 0.08).clamp(50.0, 80.0);
        final buttonFontSize = (screenWidth * 0.04).clamp(16.0, 24.0);
        final borderRadius = (screenWidth * 0.02).clamp(10.0, 20.0);
        final elevation = (screenWidth * 0.01).clamp(6.0, 12.0);
        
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
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Spacer(flex: 2),
                  
                  // Icon
                  Icon(
                    Icons.sports_martial_arts,
                    size: iconSize,
                    color: Colors.white,
                  ),
                  
                  SizedBox(height: screenHeight * 0.03),
                  
                  // Title - Single line
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'POOMSAE SCORING SYSTEM',
                      style: TextStyle(
                        fontSize: titleFontSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  
                  Spacer(flex: 3),
                  
                  // Get Started Button
                  SizedBox(
                    width: buttonWidth,
                    height: buttonHeight,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const LoginScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(borderRadius),
                        ),
                        elevation: elevation,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'GET STARTED',
                          style: TextStyle(
                            fontSize: buttonFontSize,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  
                  Spacer(flex: 2),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

