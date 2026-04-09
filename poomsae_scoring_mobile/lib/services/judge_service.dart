import 'package:firebase_database/firebase_database.dart';
import 'dart:math';

class JudgeService {
  final DatabaseReference _databaseRef = FirebaseDatabase.instance.ref();

  // Generate unique device ID
  String _generateDeviceId() {
    final random = Random();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final randomNum = random.nextInt(9999);
    return 'device_${timestamp}_$randomNum';
  }

  // Check if email/password is valid judge credential
  Future<Map<String, dynamic>?> validateJudgeCredentials({
    required String email,
    required String password,
  }) async {
    try {
      print('🔍 Validating credentials - Email: $email, Password: $password');
      
      // Search all rooms for matching credentials
      final roomsSnapshot = await _databaseRef.child('rooms').get();
      
      if (!roomsSnapshot.exists) {
        print('❌ No rooms found in database');
        return null;
      }
      
      // Convert to Map<String, dynamic> safely
      final roomsValue = roomsSnapshot.value;
      if (roomsValue == null) {
        print('❌ Rooms snapshot value is null');
        return null;
      }
      
      Map<String, dynamic> rooms;
      if (roomsValue is Map) {
        rooms = roomsValue.map((key, value) => MapEntry(
          key.toString(),
          value is Map ? Map<String, dynamic>.from(value) : value,
        ));
      } else {
        print('❌ Rooms value is not a Map: ${roomsValue.runtimeType}');
        return null;
      }
      
      print('📦 Found ${rooms.length} room(s)');
      
      for (var roomEntry in rooms.entries) {
        final roomId = roomEntry.key.toString();
        final roomData = roomEntry.value;
        
        if (roomData == null || roomData is! Map) {
          print('⚠️ Room $roomId data is not a Map');
          continue;
        }
        
        final roomDataMap = Map<String, dynamic>.from(roomData);
        print('🔎 Checking room: $roomId');
        
        if (roomDataMap['judges'] == null) {
          print('⚠️ Room $roomId has no judges');
          continue;
        }
        
        final judgesValue = roomDataMap['judges'];
        if (judgesValue == null || judgesValue is! Map) {
          print('⚠️ Room $roomId judges is not a Map: ${judgesValue.runtimeType}');
          continue;
        }
        
        // Convert judges to Map<String, dynamic>
        final judges = judgesValue.map((key, value) => MapEntry(
          key.toString(),
          value is Map ? Map<String, dynamic>.from(value) : value,
        ));
        
        print('👥 Room $roomId has ${judges.length} judge(s)');
        
        for (var judgeEntry in judges.entries) {
          final judgeId = judgeEntry.key.toString();
          final judgeDataValue = judgeEntry.value;
          
          if (judgeDataValue == null || judgeDataValue is! Map) {
            print('⚠️ Judge $judgeId data is not a Map');
            continue;
          }
          
          final judgeData = Map<String, dynamic>.from(judgeDataValue);
          
          // Trim and compare email and password
          final judgeEmail = judgeData['email']?.toString().trim() ?? '';
          final judgePassword = judgeData['password']?.toString().trim() ?? '';
          final inputEmail = email.trim();
          final inputPassword = password.trim();
          
          print('🔑 Judge $judgeId - DB Email: "$judgeEmail", Input Email: "$inputEmail"');
          print('🔑 Judge $judgeId - DB Password: "$judgePassword", Input Password: "$inputPassword"');
          
          if (judgeEmail == inputEmail && judgePassword == inputPassword) {
            print('✅ Credentials match! Room: $roomId, Judge: $judgeId');
            return {
              'roomId': roomId,
              'judgeId': judgeId,
              'email': inputEmail,
              'isValid': true,
            };
          } else {
            print('❌ Credentials do not match for judge $judgeId');
          }
        }
      }
      
      print('❌ No matching credentials found');
      return null;
    } catch (e, stackTrace) {
      print('❌ Error validating judge credentials: $e');
      print('Stack trace: $stackTrace');
      return null;
    }
  }

  // Get current judge status
  Future<String?> getJudgeStatus(String roomId, String judgeId) async {
    try {
      final snapshot = await _databaseRef
          .child('rooms')
          .child(roomId)
          .child('judges')
          .child(judgeId)
          .child('status')
          .get();
      
      if (snapshot.exists && snapshot.value != null) {
        return snapshot.value.toString();
      }
      return null;
    } catch (e) {
      print('❌ Error getting judge status: $e');
      return null;
    }
  }

  // Update judge status (Active/Offline)
  Future<void> updateJudgeStatus({
    required String roomId,
    required String judgeId,
    required String status,
  }) async {
    try {
      final deviceId = _generateDeviceId();
      
      if (status == 'Active') {
        // When setting to Active, add device ID
        await _databaseRef.child('rooms').child(roomId).child('judges').child(judgeId).update({
          'status': status,
          'deviceId': deviceId,
          'connectedAt': DateTime.now().toIso8601String(),
        });
      } else {
        // When setting to Offline, remove device ID
        await _databaseRef.child('rooms').child(roomId).child('judges').child(judgeId).update({
          'status': status,
          'deviceId': null,
          'connectedAt': null,
        });
      }
    } catch (e) {
      print('Error updating judge status: $e');
      rethrow;
    }
  }

  // Get all judges status stream
  Stream<Map<String, dynamic>> getAllJudgesStatusStream(String roomId) {
    return _databaseRef
        .child('rooms')
        .child(roomId)
        .child('judges')
        .onValue
        .map((event) {
      final data = event.snapshot.value;
      if (data != null && data is Map) {
        // Filter to only include judges with email and password (actual created judges)
        final filtered = <String, dynamic>{};
        data.forEach((key, value) {
          if (value is Map) {
            final judgeData = Map<String, dynamic>.from(value);
            // Only include if it has email and password (actual judge credentials)
            // Exclude nodes that are just assignment labels (like "Judge 01" without credentials)
            final hasEmail = judgeData.containsKey('email') && 
                           judgeData['email'] != null && 
                           judgeData['email'].toString().isNotEmpty;
            final hasPassword = judgeData.containsKey('password') && 
                              judgeData['password'] != null && 
                              judgeData['password'].toString().isNotEmpty;
            
            if (hasEmail && hasPassword) {
              filtered[key.toString()] = judgeData;
            } else {
              // Log invalid nodes for debugging
              print('⚠️ Skipping invalid judge node: $key (missing email/password)');
            }
          }
        });
        return filtered;
      }
      return <String, dynamic>{};
    });
  }
  
  // Get total judges count from room metadata
  Future<int> getTotalJudgesCount(String roomId) async {
    try {
      final snapshot = await _databaseRef.child('rooms').child(roomId).child('totalJudges').get();
      if (snapshot.exists && snapshot.value != null) {
        return (snapshot.value as num).toInt();
      }
      // Fallback: count judges with email/password
      final judgesSnapshot = await _databaseRef.child('rooms').child(roomId).child('judges').get();
      if (judgesSnapshot.exists && judgesSnapshot.value is Map) {
        final judges = judgesSnapshot.value as Map;
        return judges.values.where((judge) {
          if (judge is Map) {
            final judgeData = Map<String, dynamic>.from(judge);
            return judgeData.containsKey('email') && judgeData.containsKey('password');
          }
          return false;
        }).length;
      }
      return 0;
    } catch (e) {
      print('Error getting total judges count: $e');
      return 0;
    }
  }
  
  // Get total judges count stream
  Stream<int> getTotalJudgesCountStream(String roomId) {
    return _databaseRef
        .child('rooms')
        .child(roomId)
        .child('totalJudges')
        .onValue
        .map((event) {
      if (event.snapshot.exists && event.snapshot.value != null) {
        return (event.snapshot.value as num).toInt();
      }
      return 0;
    });
  }

  // Listen for start signal from web admin
  Stream<Map<String, dynamic>?> getStartSignalStream(String roomId, String judgeId) {
    return _databaseRef
        .child('rooms')
        .child(roomId)
        .child('startSignal')
        .onValue
        .map((event) {
      if (event.snapshot.exists) {
        final signal = event.snapshot.value;
        if (signal is Map) {
          final signalData = Map<String, dynamic>.from(signal);
          // Check if signal is for this judge or for all judges (null or empty string)
          final signalJudgeId = signalData['judgeId'];
          if (signalJudgeId == null || 
              signalJudgeId.toString().isEmpty || 
              signalJudgeId == judgeId) {
            print('✅ Start signal received for judge $judgeId');
            print('Signal data: $signalData');
            return signalData;
          }
        }
      }
      return null;
    });
  }

  // Listen to room status
  Stream<Map<String, dynamic>?> getRoomStatusStream(String roomId) {
    return _databaseRef.child('rooms').child(roomId).onValue.map((event) {
      if (event.snapshot.exists) {
        return Map<String, dynamic>.from(event.snapshot.value as Map);
      }
      return null;
    });
  }
}

