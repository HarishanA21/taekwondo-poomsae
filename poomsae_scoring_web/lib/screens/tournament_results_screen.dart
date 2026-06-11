import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/tournament_service.dart';

/// One player's final standing in the tournament.
class PlayerResult {
  final String name;
  final String teamName;
  final double score;

  const PlayerResult({
    required this.name,
    required this.teamName,
    required this.score,
  });
}

/// Full-screen results page: a podium for the top three (1st in the biggest
/// font) and a column listing the remaining places, with a Finish action that
/// marks the tournament completed and quits back to the home screen.
class TournamentResultsScreen extends StatefulWidget {
  final String tournamentId;
  final String tournamentName;
  final List<PlayerResult> results; // already sorted highest score first

  const TournamentResultsScreen({
    super.key,
    required this.tournamentId,
    required this.tournamentName,
    required this.results,
  });

  @override
  State<TournamentResultsScreen> createState() =>
      _TournamentResultsScreenState();
}

class _TournamentResultsScreenState extends State<TournamentResultsScreen> {
  final TournamentService _tournamentService = TournamentService();
  bool _isFinishing = false;

  static const Color _gold = Color(0xFFFFD700);
  static const Color _silver = Color(0xFFC0C0C0);
  static const Color _bronze = Color(0xFFCD7F32);

  Color _medalColor(int place) {
    switch (place) {
      case 1:
        return _gold;
      case 2:
        return _silver;
      case 3:
        return _bronze;
      default:
        return Colors.white70;
    }
  }

  Future<void> _confirmFinish() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          'Finish Tournament?',
          style: GoogleFonts.acme(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'This will mark "${widget.tournamentName}" as completed and close it.',
          style: GoogleFonts.acme(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.acme(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'Finish',
              style: GoogleFonts.acme(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isFinishing = true);
    try {
      await _tournamentService.updateTournament(
        widget.tournamentId,
        {'status': 'completed'},
      );
      if (!mounted) return;
      // Quit all the way back to the home/dashboard screen.
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() => _isFinishing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error finishing tournament: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = widget.results;
    final podium = results.take(3).toList();
    final rest = results.length > 3 ? results.sublist(3) : <PlayerResult>[];

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0D1B3E), Colors.black],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(Icons.emoji_events, color: _gold, size: 40),
                          const SizedBox(height: 6),
                          Text(
                            'TOURNAMENT RESULTS',
                            style: GoogleFonts.acme(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 2,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.tournamentName,
                            style: GoogleFonts.acme(
                              fontSize: 16,
                              color: Colors.white70,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 48), // balance the back button
                  ],
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),
                      if (podium.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(40),
                          child: Text(
                            'No results to show yet.',
                            style: GoogleFonts.acme(color: Colors.white70, fontSize: 18),
                          ),
                        )
                      else
                        _buildPodium(podium),
                      if (rest.isNotEmpty) ...[
                        const SizedBox(height: 36),
                        _buildOtherPlaces(rest),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),

              // Finish / Quit
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: _isFinishing ? null : _confirmFinish,
                    icon: _isFinishing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Icon(Icons.flag),
                    label: Text(
                      _isFinishing ? 'FINISHING...' : 'FINISH TOURNAMENT',
                      style: GoogleFonts.acme(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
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

  // Classic podium: 2nd | 1st | 3rd, with 1st tallest and biggest.
  Widget _buildPodium(List<PlayerResult> podium) {
    final first = podium[0];
    final second = podium.length > 1 ? podium[1] : null;
    final third = podium.length > 2 ? podium[2] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (second != null)
          Expanded(child: _podiumColumn(second, 2, height: 130)),
        if (second != null) const SizedBox(width: 8),
        Expanded(child: _podiumColumn(first, 1, height: 180)),
        if (third != null) const SizedBox(width: 8),
        if (third != null)
          Expanded(child: _podiumColumn(third, 3, height: 100)),
      ],
    );
  }

  Widget _podiumColumn(PlayerResult player, int place, {required double height}) {
    final color = _medalColor(place);
    final bool isFirst = place == 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isFirst)
          Icon(Icons.emoji_events, color: color, size: 44)
        else
          Icon(Icons.workspace_premium, color: color, size: 32),
        const SizedBox(height: 6),
        // Player name
        Text(
          player.name,
          style: GoogleFonts.acme(
            fontSize: isFirst ? 20 : 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (player.teamName.isNotEmpty)
          Text(
            player.teamName,
            style: GoogleFonts.acme(
              fontSize: isFirst ? 13 : 11,
              color: Colors.white60,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        const SizedBox(height: 8),
        // Big score
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            player.score.toStringAsFixed(2),
            style: GoogleFonts.acme(
              fontSize: isFirst ? 44 : 30,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Pedestal
        Container(
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withOpacity(0.85), color.withOpacity(0.35)],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
            border: Border.all(color: color, width: 1.5),
          ),
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            _ordinal(place),
            style: GoogleFonts.acme(
              fontSize: isFirst ? 40 : 28,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOtherPlaces(List<PlayerResult> rest) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'OTHER PLACES',
          style: GoogleFonts.acme(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 12),
        ...List.generate(rest.length, (i) {
          final place = i + 4; // first three are on the podium
          final player = rest[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  alignment: Alignment.center,
                  child: Text(
                    _ordinal(place),
                    style: GoogleFonts.acme(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        player.name,
                        style: GoogleFonts.acme(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (player.teamName.isNotEmpty)
                        Text(
                          player.teamName,
                          style: GoogleFonts.acme(
                            fontSize: 12,
                            color: Colors.white60,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                Text(
                  player.score.toStringAsFixed(2),
                  style: GoogleFonts.acme(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.amberAccent,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  String _ordinal(int n) {
    if (n >= 11 && n <= 13) return '${n}th';
    switch (n % 10) {
      case 1:
        return '${n}st';
      case 2:
        return '${n}nd';
      case 3:
        return '${n}rd';
      default:
        return '${n}th';
    }
  }
}
