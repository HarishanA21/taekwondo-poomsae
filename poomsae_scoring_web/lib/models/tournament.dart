import 'team.dart';
import 'player.dart';

class Tournament {
  final String id;
  final String tournamentName;
  final DateTime tournamentDate;
  final String competitionType;
  final List<Team> teams;
  final List<Player> players;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? status; // draft, active, completed

  Tournament({
    required this.id,
    required this.tournamentName,
    required this.tournamentDate,
    required this.competitionType,
    required this.teams,
    required this.players,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.status = 'draft',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tournamentName': tournamentName,
      'tournamentDate': tournamentDate.toIso8601String(),
      'competitionType': competitionType,
      'teams': teams.map((team) => team.toMap()).toList(),
      'players': players.map((player) => player.toMap()).toList(),
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'status': status ?? 'draft',
    };
  }

  factory Tournament.fromMap(Map<String, dynamic> map, String id) {
    return Tournament(
      id: id,
      tournamentName: map['tournamentName'] ?? '',
      tournamentDate: map['tournamentDate'] != null
          ? DateTime.parse(map['tournamentDate'])
          : DateTime.now(),
      competitionType: map['competitionType'] ?? '',
      teams: (map['teams'] as List<dynamic>?)
              ?.map((team) => Team.fromMap(team as Map<String, dynamic>))
              .toList() ??
          [],
      players: (map['players'] as List<dynamic>?)
              ?.map((player) => Player.fromMap(player as Map<String, dynamic>))
              .toList() ??
          [],
      createdBy: map['createdBy'] ?? '',
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'])
          : DateTime.now(),
      status: map['status'] ?? 'draft',
    );
  }
}

