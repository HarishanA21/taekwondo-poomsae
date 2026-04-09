import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AboutJpuraScreen extends StatelessWidget {
  const AboutJpuraScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.2),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.red.withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'ABOUT J\'PURA TAEKWONDO TEAM',
                      style: GoogleFonts.acme(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
              
              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Team Logo/Icon
                      Center(
                        child: Container(
                          width: 150,
                          height: 150,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.red, width: 4),
                            color: Colors.blue.shade900,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.red.withOpacity(0.5),
                                blurRadius: 20,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.group,
                            size: 80,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      
                      // Title
                      Center(
                        child: Text(
                          'J\'PURA TAEKWONDO TEAM',
                          style: GoogleFonts.acme(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 2,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: Text(
                          '24.25',
                          style: GoogleFonts.acme(
                            fontSize: 20,
                            color: Colors.blue.shade300,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 40),
                      
                      // Information Cards
                      _buildInfoCard(
                        title: 'About Our Team',
                        content: 'The J\'Pura Taekwondo Team is a dedicated group of martial artists committed to excellence in Taekwondo. We train with passion, discipline, and respect for the art.',
                      ),
                      const SizedBox(height: 20),
                      
                      _buildInfoCard(
                        title: 'Our Mission',
                        content: 'To promote Taekwondo as both a sport and a way of life, fostering discipline, respect, and physical excellence among our members.',
                      ),
                      const SizedBox(height: 20),
                      
                      _buildInfoCard(
                        title: 'Training',
                        content: 'We offer comprehensive training in Poomsae (forms), Sparring (Kyorugi), and self-defense techniques. Our training sessions focus on technique, strength, and mental discipline.',
                      ),
                      const SizedBox(height: 20),
                      
                      _buildInfoCard(
                        title: 'Competitions',
                        content: 'Our team actively participates in local and national competitions, showcasing our skills in Poomsae and Sparring events.',
                      ),
                      const SizedBox(height: 20),
                      
                      _buildInfoCard(
                        title: 'Community',
                        content: 'We believe in building a strong community of Taekwondo practitioners who support each other in their journey of growth and excellence.',
                      ),
                      const SizedBox(height: 30),
                      
                      // Social Media Link
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: Colors.blue.withOpacity(0.5),
                              width: 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.facebook,
                                size: 40,
                                color: Colors.blue,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Follow us on Facebook',
                                style: GoogleFonts.acme(
                                  fontSize: 16,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'J\'Pura Taekwondo Team',
                                style: GoogleFonts.acme(
                                  fontSize: 14,
                                  color: Colors.blue.shade300,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard({required String title, required String content}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.blue.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.acme(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.red,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            content,
            style: GoogleFonts.acme(
              fontSize: 14,
              color: Colors.white70,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

