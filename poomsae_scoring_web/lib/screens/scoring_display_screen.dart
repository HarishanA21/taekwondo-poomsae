import 'package:flutter/material.dart';
import '../mainInterface.dart';
import '../models/tournament.dart';

class ScoringDisplayScreen extends StatelessWidget {
  final Tournament tournament;
  final String roomId;
  final String playerId;
  final String playerName;
  final String teamName;
  final String coachName;
  final String? poomsae01;
  final String? poomsae02;
  final int roundTimeSeconds;
  final int breakTimeSeconds;

  const ScoringDisplayScreen({
    super.key,
    required this.tournament,
    required this.roomId,
    required this.playerId,
    required this.playerName,
    required this.teamName,
    required this.coachName,
    this.poomsae01,
    this.poomsae02,
    this.roundTimeSeconds = 60,
    this.breakTimeSeconds = 30,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MainInterface(
        selectedPoomsae1: poomsae01,
        selectedPoomsae2: poomsae02,
        playerName: playerName,
        teamName: teamName,
        coachName: coachName,
        roomId: roomId,
        playerId: playerId,
        tournament: tournament,
        roundTimeSeconds: roundTimeSeconds,
        breakTimeSeconds: breakTimeSeconds,
      ),
    );
  }
}

