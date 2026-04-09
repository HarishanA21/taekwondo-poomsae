import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../auth/auth_service.dart';
import '../services/user_profile_service.dart';
import '../services/project_service.dart';
import '../services/tournament_service.dart';
import '../models/user_profile.dart';
import '../models/project.dart';
import '../models/tournament.dart';
import 'user_profile_screen.dart';
import 'create_project_screen.dart';
import 'about_jpura_screen.dart';
import 'about_taekwondo_screen.dart';
import 'welcome_screen.dart';
import 'tournament_list_screen.dart';
import 'tournament_start_screen.dart';
import 'edit_tournament_screen.dart';
import 'dart:collection';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AuthService _authService = AuthService();
  final UserProfileService _profileService = UserProfileService();
  final ProjectService _projectService = ProjectService();
  final TournamentService _tournamentService = TournamentService();
  
  User? _currentUser;
  UserProfile? _userProfile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user = _authService.currentUser;
    if (user != null) {
      setState(() {
        _currentUser = user;
      });
      
      try {
        final profile = await _profileService.initializeUserProfile(user);
        setState(() {
          _userProfile = profile;
          _isLoading = false;
        });
      } catch (e) {
        setState(() {
          _isLoading = false;
        });
      }
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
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
          child: const Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ),
      );
    }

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
        child: Row(
          children: [
            // Left Sidebar
            _buildSidebar(),
            
            // Right Content Area
            Expanded(
              child: _buildContentArea(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 350,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.8),
        border: Border(
          right: BorderSide(
            color: Colors.red.withOpacity(0.5),
            width: 2,
          ),
        ),
      ),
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
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.red, width: 2),
                    color: Colors.blue.shade900,
                  ),
                  child: const Icon(
                    Icons.sports_martial_arts,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'POOMSAE SCORING SYSTEM',
                        style: GoogleFonts.acme(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),
                      Text(
                        'JPURA TAEKWONDO TEAM 24.25',
                        style: GoogleFonts.acme(
                          fontSize: 11,
                          color: Colors.blue.shade300,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          // User Profile Section
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  
                  // User Profile Card
                  _buildUserProfileCard(),
                  
                  const SizedBox(height: 20),
                  
                  // Action Buttons
                  _buildActionButtons(),
                  
                  const SizedBox(height: 20),
                  
                  // Tournament Calendar
                  _buildTournamentCalendar(),
                  
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          
          // Logout Button
          Container(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton(
                onPressed: () async {
                  await _authService.signOut();
                  if (mounted) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const WelcomeScreen(),
                      ),
                      (route) => false,
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'LOGOUT',
                  style: GoogleFonts.acme(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserProfileCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 15),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.blue.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // Profile Picture
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.red, width: 2),
              color: Colors.blue.shade900,
            ),
            child: _userProfile?.photoUrl != null && _userProfile!.photoUrl!.isNotEmpty
                ? ClipOval(
                    child: Image.network(
                      _userProfile!.photoUrl!,
                      fit: BoxFit.cover,
                    ),
                  )
                : Icon(
                    Icons.person,
                    size: 30,
                    color: Colors.white,
                  ),
          ),
          const SizedBox(width: 12),
          
          // User Name
          Expanded(
            child: Text(
              _userProfile?.displayName ?? _currentUser?.email?.split('@')[0] ?? 'User',
              style: GoogleFonts.acme(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          
          // Edit Profile Button
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => UserProfileScreen(
                    userProfile: _userProfile,
                    onProfileUpdated: () {
                      _loadUserData();
                    },
                  ),
                ),
              );
            },
            icon: const Icon(Icons.edit, size: 18, color: Colors.blue),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Column(
        children: [
          _buildActionButton(
            icon: Icons.add_circle_outline,
            label: 'Create New Project',
            color: Colors.green,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CreateProjectScreen(),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _buildActionButton(
            icon: Icons.play_circle_outline,
            label: 'Start Tournament',
            color: Colors.cyan,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TournamentListScreen(),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _buildActionButton(
            icon: Icons.group,
            label: 'About J\'Pura Taekwondo Team',
            color: Colors.blue,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AboutJpuraScreen(),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _buildActionButton(
            icon: Icons.sports_martial_arts,
            label: 'About Taekwondo',
            color: Colors.purple,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AboutTaekwondoScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 45,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(
          label,
          style: GoogleFonts.acme(
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 15),
        ),
      ),
    );
  }

  Widget _buildContentArea() {
    return Container(
      padding: const EdgeInsets.all(30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Text(
            'RECENT TOURNAMENTS',
            style: GoogleFonts.acme(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 30),
          
          // Combined Projects and Tournaments List
          Expanded(
            child: StreamBuilder<List<Project>>(
              stream: _currentUser != null
                  ? _projectService.getProjects(_currentUser!.uid)
                  : const Stream.empty(),
              builder: (context, projectsSnapshot) {
                return StreamBuilder<List<Tournament>>(
                  stream: _currentUser != null
                      ? _tournamentService.getTournaments(_currentUser!.uid)
                      : const Stream.empty(),
                  builder: (context, tournamentsSnapshot) {
                    // Show loading if either is loading
                    if (projectsSnapshot.connectionState == ConnectionState.waiting ||
                        tournamentsSnapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      );
                    }

                    // Handle errors gracefully
                    if (projectsSnapshot.hasError) {
                      debugPrint('Error loading projects: ${projectsSnapshot.error}');
                    }
                    if (tournamentsSnapshot.hasError) {
                      debugPrint('Error loading tournaments: ${tournamentsSnapshot.error}');
                    }

                    final projects = projectsSnapshot.data ?? [];
                    final tournaments = tournamentsSnapshot.data ?? [];

                    // Combine and sort by creation time
                    final List<dynamic> allItems = [];
                    
                    // Add projects
                    for (var project in projects) {
                      allItems.add({
                        'type': 'project',
                        'data': project,
                        'createdAt': project.createdAt,
                      });
                    }
                    
                    // Add tournaments
                    for (var tournament in tournaments) {
                      allItems.add({
                        'type': 'tournament',
                        'data': tournament,
                        'createdAt': tournament.createdAt,
                      });
                    }
                    
                    // Sort by creation time (most recent first)
                    allItems.sort((a, b) => 
                      (b['createdAt'] as DateTime).compareTo(a['createdAt'] as DateTime)
                    );

                    // Show empty state if no items
                    if (allItems.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.folder_open,
                              size: 100,
                              color: Colors.white.withOpacity(0.3),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'No Existing Projects',
                              style: GoogleFonts.acme(
                                fontSize: 24,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Create your first project or tournament to get started',
                              style: GoogleFonts.acme(
                                fontSize: 16,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      itemCount: allItems.length,
                      itemBuilder: (context, index) {
                        final item = allItems[index];
                        if (item['type'] == 'project') {
                          return _buildProjectCard(item['data'] as Project);
                        } else {
                          return _buildTournamentCard(item['data'] as Tournament);
                        }
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectCard(Project project) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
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
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.folder,
                  color: Colors.red,
                  size: 24,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.title,
                      style: GoogleFonts.acme(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      project.description,
                      style: GoogleFonts.acme(
                        fontSize: 14,
                        color: Colors.white70,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Icon(
                Icons.calendar_today,
                size: 14,
                color: Colors.blue.shade300,
              ),
              const SizedBox(width: 5),
              Text(
                'Created: ${_formatDate(project.createdAt)}',
                style: GoogleFonts.acme(
                  fontSize: 12,
                  color: Colors.blue.shade300,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _getStatusColor(project.status).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  project.status?.toUpperCase() ?? 'ACTIVE',
                  style: GoogleFonts.acme(
                    fontSize: 10,
                    color: _getStatusColor(project.status),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'active':
        return Colors.green;
      case 'completed':
        return Colors.blue;
      case 'archived':
        return Colors.grey;
      default:
        return Colors.green;
    }
  }

  Widget _buildTournamentCard(Tournament tournament) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.cyan.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.cyan.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.event,
                  color: Colors.cyan,
                  size: 24,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tournament.tournamentName,
                      style: GoogleFonts.acme(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      tournament.competitionType,
                      style: GoogleFonts.acme(
                        fontSize: 14,
                        color: Colors.cyan.shade300,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Icon(
                Icons.calendar_today,
                size: 14,
                color: Colors.blue.shade300,
              ),
              const SizedBox(width: 5),
              Text(
                'Date: ${_formatDate(tournament.tournamentDate)}',
                style: GoogleFonts.acme(
                  fontSize: 12,
                  color: Colors.blue.shade300,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Icon(
                    Icons.group,
                    size: 14,
                    color: Colors.orange.shade300,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${tournament.teams.length} Teams',
                    style: GoogleFonts.acme(
                      fontSize: 12,
                      color: Colors.orange.shade300,
                    ),
                  ),
                  const SizedBox(width: 15),
                  Icon(
                    Icons.person,
                    size: 14,
                    color: Colors.green.shade300,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${tournament.players.length} Players',
                    style: GoogleFonts.acme(
                      fontSize: 12,
                      color: Colors.green.shade300,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            height: 35,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => TournamentStartScreen(
                      tournament: tournament,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.play_arrow, size: 16),
              label: Text(
                'VIEW TOURNAMENT',
                style: GoogleFonts.acme(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyan,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _buildTournamentCalendar() {
    return StreamBuilder<List<Tournament>>(
      stream: _currentUser != null
          ? _tournamentService.getTournaments(_currentUser!.uid)
          : const Stream.empty(),
      builder: (context, snapshot) {
        final tournaments = snapshot.data ?? [];
        final tournamentDates = tournaments
            .map((t) => DateTime(
                  t.tournamentDate.year,
                  t.tournamentDate.month,
                  t.tournamentDate.day,
                ))
            .toSet();

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 15),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: Colors.cyan.withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    color: Colors.cyan,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'TOURNAMENT CALENDAR',
                    style: GoogleFonts.acme(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _buildCalendarWidget(tournamentDates, tournaments),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCalendarWidget(Set<DateTime> tournamentDates, List<Tournament> tournaments) {
    return TournamentCalendarWidget(
      tournamentDates: tournamentDates,
      tournaments: tournaments,
      onTournamentTap: (tournament) => _showTournamentDateInfo(context, tournament),
    );
  }

  void _showTournamentDateInfo(BuildContext context, Tournament tournament) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.blue.shade900,
        title: Row(
          children: [
            Icon(Icons.event, color: Colors.cyan),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tournament.tournamentName,
                style: GoogleFonts.acme(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Date: ${_formatDate(tournament.tournamentDate)}',
              style: GoogleFonts.acme(color: Colors.white70),
            ),
            const SizedBox(height: 5),
            Text(
              'Type: ${tournament.competitionType}',
              style: GoogleFonts.acme(color: Colors.white70),
            ),
            const SizedBox(height: 5),
            Text(
              'Teams: ${tournament.teams.length}',
              style: GoogleFonts.acme(color: Colors.white70),
            ),
            const SizedBox(height: 5),
            Text(
              'Players: ${tournament.players.length}',
              style: GoogleFonts.acme(color: Colors.white70),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'CLOSE',
              style: GoogleFonts.acme(color: Colors.cyan),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => TournamentStartScreen(
                    tournament: tournament,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.cyan,
            ),
            child: Text(
              'VIEW',
              style: GoogleFonts.acme(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TournamentCalendarWidget extends StatefulWidget {
  final Set<DateTime> tournamentDates;
  final List<Tournament> tournaments;
  final Function(Tournament) onTournamentTap;

  const TournamentCalendarWidget({
    super.key,
    required this.tournamentDates,
    required this.tournaments,
    required this.onTournamentTap,
  });

  @override
  State<TournamentCalendarWidget> createState() => _TournamentCalendarWidgetState();
}

class _TournamentCalendarWidgetState extends State<TournamentCalendarWidget> {
  late DateTime _currentMonth;

  @override
  void initState() {
    super.initState();
    _currentMonth = DateTime.now();
  }

  void _previousMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1);
    });
  }

  String _getMonthName(int month) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return months[month - 1];
  }


  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final firstWeekday = firstDay.weekday;
    final daysInMonth = lastDay.day;
    final now = DateTime.now();
    final isCurrentMonth = _currentMonth.year == now.year && _currentMonth.month == now.month;
    final tournamentDates = widget.tournamentDates;
    final tournaments = widget.tournaments;

    return Column(
      children: [
        // Month and Year Header with Navigation
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: _previousMonth,
              icon: const Icon(Icons.chevron_left, color: Colors.white),
              iconSize: 20,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.cyan.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_getMonthName(_currentMonth.month)} ${_currentMonth.year}',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.acme(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: _nextMonth,
              icon: const Icon(Icons.chevron_right, color: Colors.white),
              iconSize: 20,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        const SizedBox(height: 10),
        
        // Weekday Headers
        Row(
          children: ['S', 'M', 'T', 'W', 'T', 'F', 'S']
              .map((day) => Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: GoogleFonts.acme(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 8),
        
        // Calendar Grid
        ...List.generate(6, (weekIndex) {
          return Row(
            children: List.generate(7, (dayIndex) {
              final dayNumber = weekIndex * 7 + dayIndex - firstWeekday + 1;
              
              if (dayNumber < 1 || dayNumber > daysInMonth) {
                return Expanded(child: Container());
              }
              
              final currentDate = DateTime(_currentMonth.year, _currentMonth.month, dayNumber);
              final isTournamentDate = widget.tournamentDates.contains(currentDate);
              final isToday = isCurrentMonth && dayNumber == now.day;
              
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.all(2),
                  child: GestureDetector(
                    onTap: isTournamentDate
                        ? () {
                            final tournament = widget.tournaments.firstWhere(
                              (t) =>
                                  t.tournamentDate.year == currentDate.year &&
                                  t.tournamentDate.month == currentDate.month &&
                                  t.tournamentDate.day == currentDate.day,
                            );
                            widget.onTournamentTap(tournament);
                          }
                        : null,
                    child: Container(
                      height: 32,
                      decoration: BoxDecoration(
                        color: isTournamentDate
                            ? Colors.cyan.withOpacity(0.3)
                            : isToday
                                ? Colors.blue.withOpacity(0.2)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isTournamentDate
                              ? Colors.cyan
                              : isToday
                                  ? Colors.blue
                                  : Colors.transparent,
                          width: isTournamentDate || isToday ? 1.5 : 0,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$dayNumber',
                            style: GoogleFonts.acme(
                              fontSize: 11,
                              fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                              color: isTournamentDate
                                  ? Colors.cyan
                                  : isToday
                                      ? Colors.blue.shade300
                                      : Colors.white,
                            ),
                          ),
                          if (isTournamentDate)
                            Container(
                              width: 4,
                              height: 4,
                              margin: const EdgeInsets.only(top: 1),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.cyan,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          );
        }),
        
        // Legend
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildLegendItem(Colors.cyan, 'Tournament'),
            const SizedBox(width: 15),
            _buildLegendItem(Colors.blue, 'Today'),
          ],
        ),
      ],
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.acme(
            fontSize: 10,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  void _showTournamentDateInfo(BuildContext context, Tournament tournament) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.blue.shade900,
        title: Row(
          children: [
            Icon(Icons.event, color: Colors.cyan),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tournament.tournamentName,
                style: GoogleFonts.acme(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Date: ${tournament.tournamentDate.day}/${tournament.tournamentDate.month}/${tournament.tournamentDate.year}',
              style: GoogleFonts.acme(color: Colors.white70),
            ),
            const SizedBox(height: 5),
            Text(
              'Type: ${tournament.competitionType}',
              style: GoogleFonts.acme(color: Colors.white70),
            ),
            const SizedBox(height: 5),
            Text(
              'Teams: ${tournament.teams.length}',
              style: GoogleFonts.acme(color: Colors.white70),
            ),
            const SizedBox(height: 5),
            Text(
              'Players: ${tournament.players.length}',
              style: GoogleFonts.acme(color: Colors.white70),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'CLOSE',
              style: GoogleFonts.acme(color: Colors.cyan),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => TournamentStartScreen(
                    tournament: tournament,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.cyan,
            ),
            child: Text(
              'VIEW',
              style: GoogleFonts.acme(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

