import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/tournament.dart';
import '../models/player.dart';
import '../services/tournament_service.dart';
import 'edit_tournament_screen.dart';
import 'tournament_execution_screen.dart';
import 'room_setup_screen.dart';

class TournamentStartScreen extends StatefulWidget {
  final Tournament tournament;

  const TournamentStartScreen({
    super.key,
    required this.tournament,
  });

  @override
  State<TournamentStartScreen> createState() => _TournamentStartScreenState();
}

class _TournamentStartScreenState extends State<TournamentStartScreen> {
  final TournamentService _tournamentService = TournamentService();
  final TextEditingController _deleteConfirmController = TextEditingController();
  bool _isDeleting = false;

  @override
  void dispose() {
    _deleteConfirmController.dispose();
    super.dispose();
  }

  Future<void> _showDeleteDialog() async {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: Text(
          'Delete Tournament',
          style: GoogleFonts.acme(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This action cannot be undone. To confirm deletion, please enter the tournament name:',
              style: GoogleFonts.acme(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 15),
            Text(
              widget.tournament.tournamentName,
              style: GoogleFonts.acme(
                color: Colors.red,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _deleteConfirmController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Enter tournament name',
                labelStyle: TextStyle(color: Colors.white70),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              _deleteConfirmController.clear();
              Navigator.pop(context);
            },
            child: Text(
              'CANCEL',
              style: GoogleFonts.acme(
                color: Colors.white70,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              if (_deleteConfirmController.text.trim() == widget.tournament.tournamentName) {
                Navigator.pop(context);
                await _deleteTournament();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Tournament name does not match',
                      style: GoogleFonts.acme(),
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'DELETE',
              style: GoogleFonts.acme(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteTournament() async {
    setState(() => _isDeleting = true);

    try {
      await _tournamentService.deleteTournament(widget.tournament.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tournament deleted successfully',
              style: GoogleFonts.acme(),
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context); // Go back to dashboard
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error deleting tournament: $e',
              style: GoogleFonts.acme(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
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
              Colors.cyan.shade900,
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
                  color: Colors.cyan.withOpacity(0.2),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.cyan.withOpacity(0.5),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.tournament.tournamentName.toUpperCase(),
                            style: GoogleFonts.acme(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                          Text(
                            '${_formatDate(widget.tournament.tournamentDate)} • ${widget.tournament.competitionType}',
                            style: GoogleFonts.acme(
                              fontSize: 12,
                              color: Colors.cyan.shade300,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              
              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Tournament Info Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.cyan.withOpacity(0.5),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildInfoItem(
                                Icons.group,
                                'Teams',
                                widget.tournament.teams.length.toString(),
                                Colors.orange,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 50,
                              color: Colors.white.withOpacity(0.2),
                            ),
                            Expanded(
                              child: _buildInfoItem(
                                Icons.person,
                                'Players',
                                widget.tournament.players.length.toString(),
                                Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),
                      
                      // Edit and Delete Buttons
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 45,
                              child: ElevatedButton.icon(
                                onPressed: _isDeleting
                                    ? null
                                    : () async {
                                        final result = await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => EditTournamentScreen(
                                              tournament: widget.tournament,
                                            ),
                                          ),
                                        );
                                        // If tournament was updated, refresh by popping and pushing again
                                        if (result == true && mounted) {
                                          // Reload tournament data
                                          final updatedTournament = await _tournamentService.getTournament(widget.tournament.id);
                                          if (updatedTournament != null && mounted) {
                                            Navigator.pushReplacement(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => TournamentStartScreen(
                                                  tournament: updatedTournament,
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                icon: const Icon(Icons.edit),
                                label: Text(
                                  'EDIT',
                                  style: GoogleFonts.acme(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orange,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 45,
                              child: ElevatedButton.icon(
                                onPressed: _isDeleting ? null : _showDeleteDialog,
                                icon: _isDeleting
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                        ),
                                      )
                                    : const Icon(Icons.delete),
                                label: Text(
                                  _isDeleting ? 'DELETING...' : 'DELETE',
                                  style: GoogleFonts.acme(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      
                      // Start Tournament Button (Goes to Room Setup)
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => RoomSetupScreen(
                                  tournament: widget.tournament,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.play_circle_filled),
                          label: Text(
                            'START TOURNAMENT',
                            style: GoogleFonts.acme(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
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
                      const SizedBox(height: 30),
                      
                      // Participants Section
                      Text(
                        'PARTICIPANTS',
                        style: GoogleFonts.acme(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 20),
                      
                      // Players List (View Only - No Buttons)
                      ...widget.tournament.players.map((player) {
                        return _buildPlayerCard(context, player);
                      }).toList(),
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

  Widget _buildInfoItem(IconData icon, String label, String value, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 30),
        const SizedBox(height: 10),
        Text(
          value,
          style: GoogleFonts.acme(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.acme(
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildPlayerCard(BuildContext context, Player player) {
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
      child: Row(
        children: [
          // Player Icon
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.cyan.withOpacity(0.2),
              border: Border.all(
                color: Colors.cyan,
                width: 2,
              ),
            ),
            child: const Icon(
              Icons.person,
              color: Colors.cyan,
              size: 30,
            ),
          ),
          const SizedBox(width: 15),
          
          // Player Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.name,
                  style: GoogleFonts.acme(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.group,
                      size: 14,
                      color: Colors.orange.shade300,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      player.teamName,
                      style: GoogleFonts.acme(
                        fontSize: 13,
                        color: Colors.orange.shade300,
                      ),
                    ),
                    const SizedBox(width: 15),
                    Icon(
                      Icons.person_outline,
                      size: 14,
                      color: Colors.blue.shade300,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      player.coachName,
                      style: GoogleFonts.acme(
                        fontSize: 13,
                        color: Colors.blue.shade300,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

