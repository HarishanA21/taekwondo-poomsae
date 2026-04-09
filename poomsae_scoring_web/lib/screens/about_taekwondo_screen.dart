import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AboutTaekwondoScreen extends StatelessWidget {
  const AboutTaekwondoScreen({super.key});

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
                      'ABOUT TAEKWONDO',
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
                      // Taekwondo Icon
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
                            Icons.sports_martial_arts,
                            size: 80,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      
                      // Title
                      Center(
                        child: Text(
                          'TAEKWONDO',
                          style: GoogleFonts.acme(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 40),
                      
                      // What is Taekwondo
                      _buildSectionCard(
                        icon: Icons.info_outline,
                        title: 'What is Taekwondo?',
                        content: 'Taekwondo is a Korean martial art characterized by its emphasis on head-height kicks, jumping and spinning kicks, and fast kicking techniques. The name "Taekwondo" means "the way of the foot and fist" in Korean.',
                      ),
                      const SizedBox(height: 20),
                      
                      // Poomsae Section
                      _buildSectionCard(
                        icon: Icons.format_list_numbered,
                        title: 'Poomsae (Forms)',
                        content: 'Poomsae are a series of movements that represent various offensive and defensive postures. They are performed in a pattern and are essential for developing technique, balance, and mental focus. There are 8 Taegeuk Poomsae and several Black Belt Poomsae.',
                        items: [
                          'Taegeuk 1-8 (Color Belt Forms)',
                          'Koryo, Keumgang, Taebaek (Black Belt Forms)',
                          'Emphasizes technique, power, and expression',
                          'Scored on accuracy, presentation, and execution',
                        ],
                      ),
                      const SizedBox(height: 20),
                      
                      // Sparring Section
                      _buildSectionCard(
                        icon: Icons.sports_kabaddi,
                        title: 'Sparring (Kyorugi)',
                        content: 'Sparring is the competitive aspect of Taekwondo where practitioners engage in controlled combat. Points are awarded for successful strikes to valid target areas.',
                        items: [
                          'Head kicks: 4-5 points',
                          'Body kicks: 2-3 points',
                          'Punching: 1 point',
                          'Emphasizes speed, accuracy, and strategy',
                        ],
                      ),
                      const SizedBox(height: 20),
                      
                      // Rules Section
                      _buildSectionCard(
                        icon: Icons.rule,
                        title: 'Competition Rules',
                        content: 'Taekwondo competitions follow strict rules and regulations set by the World Taekwondo Federation (WTF).',
                        items: [
                          'Matches are scored by judges',
                          'Valid target areas: head and torso',
                          'Prohibited techniques: strikes below the belt, back of head',
                          'Protective gear is mandatory',
                          'Matches consist of 3 rounds of 2 minutes each',
                        ],
                      ),
                      const SizedBox(height: 20),
                      
                      // Scoring Section
                      _buildSectionCard(
                        icon: Icons.score,
                        title: 'Scoring System',
                        content: 'In Poomsae competitions, judges evaluate competitors on:',
                        items: [
                          'Accuracy: Correctness of techniques and stances',
                          'Presentation: Power, speed, rhythm, and balance',
                          'Expression of Energy: Intensity and focus',
                          'Scores range from 0.0 to 10.0',
                          'Highest and lowest scores are dropped',
                          'Average of middle scores determines final score',
                        ],
                      ),
                      const SizedBox(height: 20),
                      
                      // Videos Section
                      _buildVideoSection(),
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

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required String content,
    List<String>? items,
  }) {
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
          Row(
            children: [
              Icon(icon, color: Colors.red, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.acme(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            content,
            style: GoogleFonts.acme(
              fontSize: 14,
              color: Colors.white70,
              height: 1.5,
            ),
          ),
          if (items != null) ...[
            const SizedBox(height: 15),
            ...items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.arrow_right,
                    color: Colors.blue,
                    size: 16,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      item,
                      style: GoogleFonts.acme(
                        fontSize: 13,
                        color: Colors.white60,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            )),
          ],
        ],
      ),
    );
  }

  Widget _buildVideoSection() {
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
          Row(
            children: [
              const Icon(Icons.video_library, color: Colors.red, size: 28),
              const SizedBox(width: 10),
              Text(
                'Training Videos',
                style: GoogleFonts.acme(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            'Watch instructional videos to improve your technique:',
            style: GoogleFonts.acme(
              fontSize: 14,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 15),
          _buildVideoCard('Poomsae Tutorial', 'Learn proper form and technique'),
          const SizedBox(height: 10),
          _buildVideoCard('Sparring Techniques', 'Master offensive and defensive moves'),
          const SizedBox(height: 10),
          _buildVideoCard('Competition Highlights', 'Watch professional matches'),
        ],
      ),
    );
  }

  Widget _buildVideoCard(String title, String description) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.red.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.play_circle_outline,
              color: Colors.red,
              size: 40,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.acme(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: GoogleFonts.acme(
                    fontSize: 12,
                    color: Colors.white60,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios,
            color: Colors.blue,
            size: 16,
          ),
        ],
      ),
    );
  }
}

