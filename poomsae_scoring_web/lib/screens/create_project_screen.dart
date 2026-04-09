import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/competition_type.dart';
import 'competition_type_screens/single_one_poomsae_screen.dart';
import 'competition_type_screens/single_two_poomsae_screen.dart';
import 'competition_type_screens/team_one_poomsae_screen.dart';
import 'competition_type_screens/team_two_poomsae_screen.dart';
import 'competition_type_screens/pair_poomsae_screen.dart';

class CreateProjectScreen extends StatefulWidget {
  const CreateProjectScreen({super.key});

  @override
  State<CreateProjectScreen> createState() => _CreateProjectScreenState();
}

class _CreateProjectScreenState extends State<CreateProjectScreen> {
  CompetitionType? _selectedType;

  void _navigateToTypeScreen() {
    if (_selectedType == null) return;

    Widget? screen;
    switch (_selectedType!) {
      case CompetitionType.singleOnePoomsae:
        screen = SingleOnePoomsaeScreen(competitionType: _selectedType!);
        break;
      case CompetitionType.singleTwoPoomsae:
        screen = SingleTwoPoomsaeScreen(competitionType: _selectedType!);
        break;
      case CompetitionType.teamOnePoomsae:
        screen = TeamOnePoomsaeScreen(competitionType: _selectedType!);
        break;
      case CompetitionType.teamTwoPoomsae:
        screen = TeamTwoPoomsaeScreen(competitionType: _selectedType!);
        break;
      case CompetitionType.pairPoomsae:
        screen = PairPoomsaeScreen(competitionType: _selectedType!);
        break;
    }

    if (screen != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => screen!),
      );
    }
  }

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
                    Expanded(
                      child: Text(
                        'CREATE NEW PROJECT',
                        style: GoogleFonts.acme(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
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
                      // Title
                      Center(
                        child: Column(
                          children: [
                            Container(
                              width: 100,
                              height: 100,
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
                                Icons.add_circle_outline,
                                size: 50,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'POOMSAE COMPETITION METHOD',
                              style: GoogleFonts.acme(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 2,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Select a competition type to continue',
                              style: GoogleFonts.acme(
                                fontSize: 16,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 40),
                      
                      // Competition Type Cards
                      _buildCompetitionTypeCard(
                        CompetitionType.singleOnePoomsae,
                        Icons.person,
                        Colors.green,
                      ),
                      const SizedBox(height: 15),
                      _buildCompetitionTypeCard(
                        CompetitionType.singleTwoPoomsae,
                        Icons.person_outline,
                        Colors.blue,
                      ),
                      const SizedBox(height: 15),
                      _buildCompetitionTypeCard(
                        CompetitionType.teamOnePoomsae,
                        Icons.group,
                        Colors.orange,
                      ),
                      const SizedBox(height: 15),
                      _buildCompetitionTypeCard(
                        CompetitionType.teamTwoPoomsae,
                        Icons.groups,
                        Colors.purple,
                      ),
                      const SizedBox(height: 15),
                      _buildCompetitionTypeCard(
                        CompetitionType.pairPoomsae,
                        Icons.people,
                        Colors.pink,
                      ),
                      const SizedBox(height: 30),
                      
                      // Continue Button
                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _selectedType != null ? _navigateToTypeScreen : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _selectedType != null 
                                ? Colors.red 
                                : Colors.grey.shade700,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                            elevation: _selectedType != null ? 5 : 0,
                          ),
                          child: Text(
                            'CONTINUE',
                            style: GoogleFonts.acme(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2,
                            ),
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

  Widget _buildCompetitionTypeCard(
    CompetitionType type,
    IconData icon,
    Color color,
  ) {
    final isSelected = _selectedType == type;
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedType = isSelected ? null : type;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected 
              ? color.withOpacity(0.3) 
              : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected ? color : Colors.white.withOpacity(0.3),
            width: isSelected ? 3 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withOpacity(0.5),
                    blurRadius: 15,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            // Icon
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(0.2),
                border: Border.all(
                  color: color,
                  width: 2,
                ),
              ),
              child: Icon(
                icon,
                color: color,
                size: 30,
              ),
            ),
            const SizedBox(width: 20),
            
            // Text
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          type.title,
                          style: GoogleFonts.acme(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      if (isSelected)
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color,
                          ),
                          child: const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    type.description,
                    style: GoogleFonts.acme(
                      fontSize: 13,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
