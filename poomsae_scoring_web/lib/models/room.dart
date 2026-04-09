import 'judge_credentials.dart';

class Room {
  final String id;
  final String tournamentId;
  final String tournamentName;
  final List<JudgeCredentials> judges;
  final String createdBy;
  final DateTime createdAt;
  final String status; // waiting, active, completed

  Room({
    required this.id,
    required this.tournamentId,
    required this.tournamentName,
    required this.judges,
    required this.createdBy,
    required this.createdAt,
    this.status = 'waiting',
  });

  bool get allJudgesConnected {
    return judges.isNotEmpty && judges.every((judge) => judge.isConnected);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tournamentId': tournamentId,
      'tournamentName': tournamentName,
      'judges': judges.map((judge) => judge.toMap()).toList(),
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
      'status': status,
    };
  }

  factory Room.fromMap(Map<String, dynamic> map, String id) {
    return Room(
      id: id,
      tournamentId: map['tournamentId'] ?? '',
      tournamentName: map['tournamentName'] ?? '',
      judges: (map['judges'] as List<dynamic>?)
              ?.map((judge) => JudgeCredentials.fromMap(judge as Map<String, dynamic>))
              .toList() ??
          [],
      createdBy: map['createdBy'] ?? '',
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : DateTime.now(),
      status: map['status'] ?? 'waiting',
    );
  }
}

