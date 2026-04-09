import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/competition_type.dart';
import '../models/team.dart';
import '../models/player.dart';
import '../models/tournament.dart';
import '../services/tournament_service.dart';
import '../auth/auth_service.dart';
import 'competition_type_screens/widgets/add_team_dialog.dart';
import 'competition_type_screens/widgets/add_player_dialog.dart';

class EditTournamentScreen extends StatefulWidget {
  final Tournament tournament;

  const EditTournamentScreen({
    super.key,
    required this.tournament,
  });

  @override
  State<EditTournamentScreen> createState() => _EditTournamentScreenState();
}

class _EditTournamentScreenState extends State<EditTournamentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tournamentNameController = TextEditingController();
  DateTime? _selectedDate;
  List<Team> _teams = [];
  List<Player> _players = [];
  final TournamentService _tournamentService = TournamentService();
  final AuthService _authService = AuthService();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _tournamentNameController.text = widget.tournament.tournamentName;
    _selectedDate = widget.tournament.tournamentDate;
    _teams = List.from(widget.tournament.teams);
    _players = List.from(widget.tournament.players);
  }

  @override
  void dispose() {
    _tournamentNameController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: ColorScheme.dark(
              primary: Colors.blue,
              onPrimary: Colors.white,
              surface: Colors.blue.shade900,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _addTeam() async {
    final result = await showDialog<Team>(
      context: context,
      builder: (context) => const AddTeamDialog(),
    );

    if (result != null) {
      setState(() {
        _teams.add(result);
      });
    }
  }

  void _editTeam(int index) async {
    final team = _teams[index];
    final result = await showDialog<Team>(
      context: context,
      builder: (context) => AddTeamDialog(
        initialTeam: team,
      ),
    );

    if (result != null) {
      setState(() {
        _teams[index] = result;
        // Update players associated with this team
        for (var i = 0; i < _players.length; i++) {
          if (_players[i].teamId == team.id) {
            _players[i] = _players[i].copyWith(
              teamName: result.name,
              coachName: result.coachName,
            );
          }
        }
      });
    }
  }

  void _removeTeam(int index) {
    setState(() {
      // Also remove players associated with this team
      final teamId = _teams[index].id;
      _players.removeWhere((player) => player.teamId == teamId);
      _teams.removeAt(index);
    });
  }

  Future<void> _addPlayer() async {
    if (_teams.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please add teams first',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final result = await showDialog<Player>(
      context: context,
      builder: (context) => AddPlayerDialog(teams: _teams),
    );

    if (result != null) {
      setState(() {
        _players.add(result);
      });
    }
  }

  void _editPlayer(int index) async {
    final player = _players[index];
    final result = await showDialog<Player>(
      context: context,
      builder: (context) => AddPlayerDialog(
        teams: _teams,
        initialPlayer: player,
      ),
    );

    if (result != null) {
      setState(() {
        _players[index] = result;
      });
    }
  }

  void _removePlayer(int index) {
    setState(() {
      _players.removeAt(index);
    });
  }

  Future<void> _updateTournament() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_teams.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please add at least one team',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_players.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please add at least one player',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final updatedTournament = Tournament(
        id: widget.tournament.id,
        tournamentName: _tournamentNameController.text.trim(),
        tournamentDate: _selectedDate ?? DateTime.now(),
        competitionType: widget.tournament.competitionType,
        teams: _teams,
        players: _players,
        createdBy: widget.tournament.createdBy,
        createdAt: widget.tournament.createdAt,
        updatedAt: DateTime.now(),
        status: widget.tournament.status,
      );

      await _tournamentService.updateTournament(
        widget.tournament.id,
        updatedTournament.toMap(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tournament updated successfully!',
              style: GoogleFonts.acme(),
            ),
            backgroundColor: Colors.green,
          ),
        );
        // Return true to indicate successful update
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = 'Error updating tournament: $e';
        if (e.toString().contains('permission-denied')) {
          errorMessage = 'Permission denied. Please check Firestore security rules are published in Firebase Console.';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              errorMessage,
              style: GoogleFonts.acme(),
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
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
                  color: Colors.blue.withOpacity(0.2),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.blue.withOpacity(0.5),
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
                        'EDIT TOURNAMENT',
                        style: GoogleFonts.acme(
                          fontSize: 18,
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
                child: Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Tournament Name
                        _buildSectionTitle('1. Tournament Name'),
                        const SizedBox(height: 15),
                        _buildTextField(
                          controller: _tournamentNameController,
                          label: 'Enter Tournament Name',
                          icon: Icons.event,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter tournament name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 30),
                        
                        // Tournament Date
                        _buildSectionTitle('2. Tournament Date'),
                        const SizedBox(height: 15),
                        GestureDetector(
                          onTap: _selectDate,
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.calendar_today, color: Colors.white70),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: Text(
                                    _selectedDate != null
                                        ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                                        : 'Select Tournament Date',
                                    style: GoogleFonts.acme(
                                      fontSize: 16,
                                      color: _selectedDate != null
                                          ? Colors.white
                                          : Colors.white54,
                                    ),
                                  ),
                                ),
                                Icon(Icons.arrow_drop_down, color: Colors.white70),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        
                        // Team Details
                        _buildSectionTitle('3. Team Details'),
                        const SizedBox(height: 15),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _addTeam,
                            icon: const Icon(Icons.add_circle_outline),
                            label: Text(
                              'Add Team Details',
                              style: GoogleFonts.acme(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 15),
                        
                        // Teams List
                        if (_teams.isNotEmpty) ...[
                          ...List.generate(_teams.length, (index) {
                            return _buildTeamCard(_teams[index], index);
                          }),
                          const SizedBox(height: 20),
                        ],
                        
                        // Player Details
                        _buildSectionTitle('4. Player Details'),
                        const SizedBox(height: 15),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _addPlayer,
                            icon: const Icon(Icons.person_add),
                            label: Text(
                              'Add Player',
                              style: GoogleFonts.acme(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 15),
                        
                        // Players Table
                        if (_players.isNotEmpty) ...[
                          _buildPlayersTable(),
                          const SizedBox(height: 20),
                        ],
                        
                        // Update Button
                        SizedBox(
                          width: double.infinity,
                          height: 55,
                          child: ElevatedButton(
                            onPressed: _isSaving ? null : _updateTournament,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              elevation: 5,
                            ),
                            child: _isSaving
                                ? const CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  )
                                : Text(
                                    'UPDATE TOURNAMENT',
                                    style: GoogleFonts.acme(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.acme(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: Colors.white,
        letterSpacing: 1,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.white70),
        prefixIcon: Icon(icon, color: Colors.white70),
        filled: true,
        fillColor: Colors.white.withOpacity(0.1),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Colors.blue, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Colors.red),
        ),
      ),
    );
  }

  Widget _buildTeamCard(Team team, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.orange.withOpacity(0.5),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  team.name,
                  style: GoogleFonts.acme(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'District: ${team.district}',
                  style: GoogleFonts.acme(
                    fontSize: 13,
                    color: Colors.white70,
                  ),
                ),
                Text(
                  'Coach: ${team.coachName}',
                  style: GoogleFonts.acme(
                    fontSize: 13,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _editTeam(index),
            icon: const Icon(Icons.edit, color: Colors.blue),
          ),
          IconButton(
            onPressed: () => _removeTeam(index),
            icon: const Icon(Icons.delete, color: Colors.red),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayersTable() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.white.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.3),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(15),
                topRight: Radius.circular(15),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    'Player Name',
                    style: GoogleFonts.acme(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Team Name',
                    style: GoogleFonts.acme(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Coach Name',
                    style: GoogleFonts.acme(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 100), // Space for action buttons
              ],
            ),
          ),
          // Rows
          ...List.generate(_players.length, (index) {
            final player = _players[index];
            return Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      player.name,
                      style: GoogleFonts.acme(
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      player.teamName,
                      style: GoogleFonts.acme(
                        fontSize: 14,
                        color: Colors.blue.shade300,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      player.coachName,
                      style: GoogleFonts.acme(
                        fontSize: 14,
                        color: Colors.orange.shade300,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _editPlayer(index),
                    icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                  ),
                  IconButton(
                    onPressed: () => _removePlayer(index),
                    icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

