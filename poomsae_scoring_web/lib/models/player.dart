class Player {
  final String id;
  final String name;
  final String teamId;
  final String teamName;
  final String coachName;

  Player({
    required this.id,
    required this.name,
    required this.teamId,
    required this.teamName,
    required this.coachName,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'teamId': teamId,
      'teamName': teamName,
      'coachName': coachName,
    };
  }

  factory Player.fromMap(Map<String, dynamic> map) {
    return Player(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      teamId: map['teamId'] ?? '',
      teamName: map['teamName'] ?? '',
      coachName: map['coachName'] ?? '',
    );
  }

  Player copyWith({
    String? id,
    String? name,
    String? teamId,
    String? teamName,
    String? coachName,
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      teamId: teamId ?? this.teamId,
      teamName: teamName ?? this.teamName,
      coachName: coachName ?? this.coachName,
    );
  }
}

