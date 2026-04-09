class JudgeCredentials {
  final String id;
  final String email;
  final String password;
  final bool isConnected;
  final String? deviceId;
  final DateTime? connectedAt;

  JudgeCredentials({
    required this.id,
    required this.email,
    required this.password,
    this.isConnected = false,
    this.deviceId,
    this.connectedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'password': password,
      'isConnected': isConnected,
      'deviceId': deviceId,
      'connectedAt': connectedAt?.toIso8601String(),
    };
  }

  factory JudgeCredentials.fromMap(Map<String, dynamic> map) {
    return JudgeCredentials(
      id: map['id'] ?? '',
      email: map['email'] ?? '',
      password: map['password'] ?? '',
      isConnected: map['isConnected'] ?? false,
      deviceId: map['deviceId'],
      connectedAt: map['connectedAt'] != null
          ? DateTime.parse(map['connectedAt'])
          : null,
    );
  }

  JudgeCredentials copyWith({
    String? id,
    String? email,
    String? password,
    bool? isConnected,
    String? deviceId,
    DateTime? connectedAt,
  }) {
    return JudgeCredentials(
      id: id ?? this.id,
      email: email ?? this.email,
      password: password ?? this.password,
      isConnected: isConnected ?? this.isConnected,
      deviceId: deviceId ?? this.deviceId,
      connectedAt: connectedAt ?? this.connectedAt,
    );
  }
}

