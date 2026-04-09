import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../auth/login_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;
        
        // Responsive sizing for landscape mobile
        final iconSize = (screenHeight * 0.15).clamp(60.0, 120.0);
        final titleFontSize = (screenWidth * 0.08).clamp(24.0, 40.0);
        final subtitleFontSize = (screenWidth * 0.035).clamp(14.0, 18.0);
        final buttonWidth = (screenWidth * 0.7).clamp(200.0, 400.0);
        final buttonHeight = (screenHeight * 0.1).clamp(45.0, 70.0);
        final buttonFontSize = (screenWidth * 0.04).clamp(16.0, 24.0);
        final borderRadius = (screenWidth * 0.04).clamp(20.0, 30.0);
        final iconContainerSize = iconSize * 1.6;
        final borderWidth = (screenWidth * 0.006).clamp(2.0, 4.0);
        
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
                  
                  // Taekwondo Icon/Logo Area
                  Container(
                    width: iconContainerSize,
                    height: iconContainerSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.red,
                        width: borderWidth,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withOpacity(0.5),
                          blurRadius: (screenWidth * 0.03).clamp(15.0, 25.0),
                          spreadRadius: (screenWidth * 0.008).clamp(3.0, 6.0),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.sports_martial_arts,
                      size: iconSize,
                      color: Colors.white,
                    ),
                  ),
                  
                  SizedBox(height: screenHeight * 0.02),
                  
                  // Title - Single line
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'POOMSAE SCORING SYSTEM',
                      style: GoogleFonts.acme(
                        fontSize: titleFontSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 2,
                        shadows: [
                          Shadow(
                            color: Colors.red,
                            blurRadius: (screenWidth * 0.015).clamp(8.0, 12.0),
                          ),
                          Shadow(
                            color: Colors.blue,
                            blurRadius: (screenWidth * 0.03).clamp(15.0, 25.0),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  SizedBox(height: screenHeight * 0.01),
                  
                  // Subtitle
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      "J'PURA TAEKWONDO TEAM 24.25",
                      style: GoogleFonts.acme(
                        fontSize: subtitleFontSize,
                        color: Colors.blue.shade300,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  
                  Spacer(flex: 3),
                  
                  // GET STARTED Button
                  Container(
                    width: buttonWidth,
                    height: buttonHeight,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.red, Colors.red.shade700],
                      ),
                      borderRadius: BorderRadius.circular(borderRadius),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withOpacity(0.5),
                          blurRadius: (screenWidth * 0.025).clamp(12.0, 20.0),
                          spreadRadius: (screenWidth * 0.004).clamp(1.0, 3.0),
                          offset: Offset(0, (screenHeight * 0.008).clamp(3.0, 5.0)),
                        ),
                      ],
                    ),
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
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(borderRadius),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'GET STARTED',
                          style: GoogleFonts.acme(
                            fontSize: buttonFontSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  
                  SizedBox(height: screenHeight * 0.02),
                  
                  // Decorative elements
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildDecorativeLine(Colors.red, (screenWidth * 0.12).clamp(40.0, 70.0)),
                      SizedBox(width: screenWidth * 0.03),
                      Icon(
                        Icons.star,
                        color: Colors.blue.shade300,
                        size: (screenWidth * 0.04).clamp(15.0, 22.0),
                      ),
                      SizedBox(width: screenWidth * 0.03),
                      _buildDecorativeLine(Colors.blue, (screenWidth * 0.12).clamp(40.0, 70.0)),
                    ],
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

  Widget _buildDecorativeLine(Color color, double width) {
    return Container(
      width: width,
      height: 2,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, color.withOpacity(0)],
        ),
      ),
    );
  }
}

