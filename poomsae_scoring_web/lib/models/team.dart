class Team {
  final String id;
  final String name;
  final String district;
  final String coachName;

  Team({
    required this.id,
    required this.name,
    required this.district,
    required this.coachName,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'district': district,
      'coachName': coachName,
    };
  }

  factory Team.fromMap(Map<String, dynamic> map) {
    return Team(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      district: map['district'] ?? '',
      coachName: map['coachName'] ?? '',
    );
  }

  Team copyWith({
    String? id,
    String? name,
    String? district,
    String? coachName,
  }) {
    return Team(
      id: id ?? this.id,
      name: name ?? this.name,
      district: district ?? this.district,
      coachName: coachName ?? this.coachName,
    );
  }
}

