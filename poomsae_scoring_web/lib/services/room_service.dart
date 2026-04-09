import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'dart:async';
import 'dart:math';
import '../models/room.dart';
import '../models/judge_credentials.dart';

class RoomService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final DatabaseReference _databaseRef = FirebaseDatabase.instance.ref();

  // Generate random email and password
  String _generateRandomEmail(int index) {
    final random = Random();
    final randomNum = random.nextInt(9999);
    return 'judge${index}_${randomNum}@poomsae.com';
  }

  String _generateRandomPassword() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random();
    return String.fromCharCodes(Iterable.generate(
      8,
      (_) => chars.codeUnitAt(random.nextInt(chars.length)),
    ));
  }

  // Generate judge credentials
  List<JudgeCredentials> generateJudgeCredentials(int count) {
    final List<JudgeCredentials> credentials = [];
    for (int i = 1; i <= count; i++) {
      credentials.add(
        JudgeCredentials(
          id: DateTime.now().millisecondsSinceEpoch.toString() + '_$i',
          email: _generateRandomEmail(i),
          password: _generateRandomPassword(),
        ),
      );
    }
    return credentials;
  }

  // Create a room
  Future<String> createRoom({
    required String tournamentId,
    required String tournamentName,
    required List<JudgeCredentials> judges,
    required String createdBy,
  }) async {
    try {
      final room = Room(
        id: '',
        tournamentId: tournamentId,
        tournamentName: tournamentName,
        judges: judges,
        createdBy: createdBy,
        createdAt: DateTime.now(),
        status: 'waiting',
      );

      final docRef = await _firestore.collection('rooms').add(room.toMap());
      final roomId = docRef.id;

      // Also create in Realtime Database for real-time device tracking
      await _databaseRef.child('rooms').child(roomId).set({
        'tournamentId': tournamentId,
        'tournamentName': tournamentName,
        'status': 'waiting',
        'createdAt': DateTime.now().toIso8601String(),
        'totalJudges': judges.length,
      });

      // Create judge nodes in Realtime Database
      for (var judge in judges) {
        await _databaseRef.child('rooms').child(roomId).child('judges').child(judge.id).set({
          'email': judge.email,
          'password': judge.password,
          'isConnected': false,
          'deviceId': null,
          'connectedAt': null,
        });
      }

      return roomId;
    } catch (e) {
      print('Error creating room: $e');
      rethrow;
    }
  }

  // Get room stream
  Stream<Room?> getRoomStream(String roomId) {
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .snapshots()
        .map((snapshot) {
      if (snapshot.exists) {
        return Room.fromMap(snapshot.data()!, snapshot.id);
      }
      return null;
    });
  }

  // Get connected devices from Realtime Database
  Stream<Map<String, dynamic>> getConnectedDevicesStream(String roomId) {
    return _databaseRef
        .child('rooms')
        .child(roomId)
        .child('judges')
        .onValue
        .map((event) {
      final data = event.snapshot.value;
      if (data != null) {
        // Convert to Map<String, dynamic> safely
        if (data is Map) {
          return data.map((key, value) {
            if (value is Map) {
              return MapEntry(
                key.toString(),
                Map<String, dynamic>.from(value),
              );
            }
            return MapEntry(key.toString(), value);
          });
        }
      }
      return <String, dynamic>{};
    });
  }

  // Update judge connection status
  Future<void> updateJudgeConnection({
    required String roomId,
    required String judgeId,
    required bool isConnected,
    String? deviceId,
  }) async {
    try {
      // Update Firestore
      final roomDoc = await _firestore.collection('rooms').doc(roomId).get();
      if (roomDoc.exists) {
        final data = roomDoc.data()!;
        final judges = (data['judges'] as List)
            .map((j) => JudgeCredentials.fromMap(j as Map<String, dynamic>))
            .toList();
        
        final judgeIndex = judges.indexWhere((j) => j.id == judgeId);
        if (judgeIndex != -1) {
          judges[judgeIndex] = judges[judgeIndex].copyWith(
            isConnected: isConnected,
            deviceId: deviceId,
            connectedAt: isConnected ? DateTime.now() : null,
          );
          
          await _firestore.collection('rooms').doc(roomId).update({
            'judges': judges.map((j) => j.toMap()).toList(),
          });
        }
      }

      // Update Realtime Database
      await _databaseRef.child('rooms').child(roomId).child('judges').child(judgeId).update({
        'isConnected': isConnected,
        'deviceId': deviceId,
        'connectedAt': isConnected ? DateTime.now().toIso8601String() : null,
      });
    } catch (e) {
      print('Error updating judge connection: $e');
      rethrow;
    }
  }

  // Add device to room
  Future<void> addDeviceToRoom({
    required String roomId,
    required String judgeId,
    required String deviceId,
  }) async {
    await updateJudgeConnection(
      roomId: roomId,
      judgeId: judgeId,
      isConnected: true,
      deviceId: deviceId,
    );
  }

  // Update room status
  Future<void> updateRoomStatus(String roomId, String status) async {
    try {
      await _firestore.collection('rooms').doc(roomId).update({'status': status});
      await _databaseRef.child('rooms').child(roomId).update({'status': status});
    } catch (e) {
      print('Error updating room status: $e');
      rethrow;
    }
  }

  // Get existing room ID for a tournament
  Future<String?> getExistingRoomId(String tournamentId) async {
    try {
      final querySnapshot = await _firestore
          .collection('rooms')
          .where('tournamentId', isEqualTo: tournamentId)
          .limit(1)
          .get();
      
      if (querySnapshot.docs.isNotEmpty) {
        return querySnapshot.docs.first.id;
      }
      return null;
    } catch (e) {
      print('Error getting existing room ID: $e');
      return null;
    }
  }

  // Get existing room data
  Future<Map<String, dynamic>?> getExistingRoomData(String roomId) async {
    try {
      // Get from Firestore
      final firestoreDoc = await _firestore.collection('rooms').doc(roomId).get();
      if (!firestoreDoc.exists) return null;
      
      final firestoreData = firestoreDoc.data()!;
      
      // Get from Realtime Database
      final realtimeSnapshot = await _databaseRef.child('rooms').child(roomId).get();
      Map<String, dynamic>? realtimeData;
      if (realtimeSnapshot.exists) {
        final value = realtimeSnapshot.value;
        if (value is Map) {
          realtimeData = Map<String, dynamic>.from(value);
        }
      }
      
      return {
        'firestore': firestoreData,
        'realtime': realtimeData,
        'roomId': roomId,
      };
    } catch (e) {
      print('Error getting existing room data: $e');
      return null;
    }
  }

  // Check if credentials should be refreshed (after 24 hours)
  bool shouldRefreshCredentials(DateTime? createdAt) {
    if (createdAt == null) return true;
    final now = DateTime.now();
    final difference = now.difference(createdAt);
    return difference.inHours >= 24;
  }

  // Refresh room credentials
  Future<void> refreshRoomCredentials(
    String roomId,
    List<JudgeCredentials> newCredentials,
  ) async {
    try {
      print('🔄 Refreshing credentials for room: $roomId');
      print('📝 New credentials count: ${newCredentials.length}');
      
      // Step 1: Update Firestore first
      await _firestore.collection('rooms').doc(roomId).update({
        'judges': newCredentials.map((j) => j.toMap()).toList(),
        'credentialsCreatedAt': DateTime.now().toIso8601String(),
      });
      print('✅ Firestore updated');

      // Step 2: Get existing judge IDs from Realtime Database to remove old ones
      final judgesSnapshot = await _databaseRef.child('rooms').child(roomId).child('judges').get();
      if (judgesSnapshot.exists && judgesSnapshot.value is Map) {
        final oldJudges = judgesSnapshot.value as Map;
        print('🗑️ Removing ${oldJudges.length} old judge nodes');
        
        // Remove all old judge nodes (including invalid ones like "Judge 01" without credentials)
        for (var oldJudgeId in oldJudges.keys) {
          await _databaseRef.child('rooms').child(roomId).child('judges').child(oldJudgeId.toString()).remove();
        }
        print('✅ Old judge nodes removed (including any invalid assignment nodes)');
      }

      // Step 3: Update room metadata
      await _databaseRef.child('rooms').child(roomId).update({
        'totalJudges': newCredentials.length,
      });
      print('✅ Room metadata updated');
      
      // Step 4: Create new judge nodes with new credentials
      for (var judge in newCredentials) {
        await _databaseRef.child('rooms').child(roomId).child('judges').child(judge.id).set({
          'email': judge.email,
          'password': judge.password,
          'isConnected': false,
          'deviceId': null,
          'connectedAt': null,
          'status': 'Offline',
        });
        print('✅ Created judge node: ${judge.id} with email: ${judge.email}');
      }
      
      print('✅ All credentials refreshed successfully');
    } catch (e, stackTrace) {
      print('❌ Error refreshing room credentials: $e');
      print('Stack trace: $stackTrace');
      rethrow;
    }
  }

  // Assign judge ID to a device
  Future<void> assignJudgeId({
    required String roomId,
    required String deviceId,
    required String assignedJudgeIdLabel,
  }) async {
    try {
      print('🔗 Assigning judge ID "$assignedJudgeIdLabel" to device $deviceId');
      
      // Find the actual judge node ID by matching deviceId
      final judgesSnapshot = await _databaseRef.child('rooms').child(roomId).child('judges').get();
      if (!judgesSnapshot.exists || judgesSnapshot.value == null) {
        throw Exception('No judges found in room');
      }
      
      final judges = judgesSnapshot.value as Map;
      String? actualJudgeId;
      
      // Find the judge node that has this deviceId
      for (var entry in judges.entries) {
        final judgeData = entry.value;
        if (judgeData is Map) {
          final judgeDataMap = Map<String, dynamic>.from(judgeData);
          if (judgeDataMap['deviceId']?.toString() == deviceId) {
            actualJudgeId = entry.key.toString();
            break;
          }
        }
      }
      
      if (actualJudgeId == null) {
        throw Exception('Judge node not found for deviceId: $deviceId');
      }
      
      // Check if this judge ID is already assigned to another device
      String? previousDeviceId;
      for (var entry in judges.entries) {
        final judgeData = entry.value;
        if (judgeData is Map) {
          final judgeDataMap = Map<String, dynamic>.from(judgeData);
          if (judgeDataMap['assignedJudgeId'] == assignedJudgeIdLabel &&
              judgeDataMap['deviceId']?.toString() != deviceId) {
            previousDeviceId = judgeDataMap['deviceId']?.toString();
            break;
          }
        }
      }
      
      // If previously assigned to another device, clear that assignment
      if (previousDeviceId != null) {
        print('🔄 Judge ID "$assignedJudgeIdLabel" was previously assigned to device $previousDeviceId, clearing...');
        for (var entry in judges.entries) {
          final judgeData = entry.value;
          if (judgeData is Map) {
            final judgeDataMap = Map<String, dynamic>.from(judgeData);
            if (judgeDataMap['deviceId']?.toString() == previousDeviceId) {
              await _databaseRef
                  .child('rooms')
                  .child(roomId)
                  .child('judges')
                  .child(entry.key.toString())
                  .update({
                'assignedJudgeId': null,
              });
              print('✅ Cleared previous assignment');
              break;
            }
          }
        }
      }
      
      // Update the actual judge node with the assigned judge ID label
      await _databaseRef
          .child('rooms')
          .child(roomId)
          .child('judges')
          .child(actualJudgeId)
          .update({
        'assignedJudgeId': assignedJudgeIdLabel,
      });
      
      print('✅ Assigned judge ID "$assignedJudgeIdLabel" to device $deviceId (judge node: $actualJudgeId)');
    } catch (e) {
      print('❌ Error assigning judge ID: $e');
      rethrow;
    }
  }
  
  // Clear judge ID assignment from a device
  Future<void> clearJudgeIdAssignment({
    required String roomId,
    required String deviceId,
  }) async {
    try {
      // Find the actual judge node ID by matching deviceId
      final judgesSnapshot = await _databaseRef.child('rooms').child(roomId).child('judges').get();
      if (!judgesSnapshot.exists || judgesSnapshot.value == null) {
        return; // No judges found, nothing to clear
      }
      
      final judges = judgesSnapshot.value as Map;
      
      // Find the judge node that has this deviceId and clear assignment
      for (var entry in judges.entries) {
        final judgeData = entry.value;
        if (judgeData is Map) {
          final judgeDataMap = Map<String, dynamic>.from(judgeData);
          if (judgeDataMap['deviceId']?.toString() == deviceId) {
            await _databaseRef
                .child('rooms')
                .child(roomId)
                .child('judges')
                .child(entry.key.toString())
                .update({
              'assignedJudgeId': null,
            });
            print('✅ Cleared judge ID assignment from device $deviceId');
            return;
          }
        }
      }
    } catch (e) {
      print('❌ Error clearing judge ID assignment: $e');
      // Don't rethrow - this is not critical
    }
  }

  // Verify and sync credentials from Firestore to Realtime Database
  Future<void> syncCredentialsToRealtimeDatabase(String roomId) async {
    try {
      print('🔄 Syncing credentials from Firestore to Realtime Database for room: $roomId');
      
      // Get credentials from Firestore
      final firestoreDoc = await _firestore.collection('rooms').doc(roomId).get();
      if (!firestoreDoc.exists) {
        print('❌ Room not found in Firestore');
        return;
      }
      
      final firestoreData = firestoreDoc.data()!;
      if (firestoreData['judges'] == null) {
        print('❌ No judges found in Firestore');
        return;
      }
      
      final judges = (firestoreData['judges'] as List)
          .map((j) => JudgeCredentials.fromMap(j as Map<String, dynamic>))
          .toList();
      
      print('📝 Found ${judges.length} judges in Firestore');
      
      // Get current judges from Realtime Database
      final judgesSnapshot = await _databaseRef.child('rooms').child(roomId).child('judges').get();
      final realtimeJudges = <String, Map<String, dynamic>>{};
      
      if (judgesSnapshot.exists && judgesSnapshot.value is Map) {
        final judgesMap = judgesSnapshot.value as Map;
        for (var entry in judgesMap.entries) {
          if (entry.value is Map) {
            realtimeJudges[entry.key.toString()] = Map<String, dynamic>.from(entry.value as Map);
          }
        }
      }
      
      print('📝 Found ${realtimeJudges.length} judges in Realtime Database');
      
      // Check if credentials match
      bool needsSync = false;
      for (var judge in judges) {
        final realtimeJudge = realtimeJudges.values.firstWhere(
          (rj) => rj['email'] == judge.email,
          orElse: () => <String, dynamic>{},
        );
        
        if (realtimeJudge.isEmpty || realtimeJudge['password'] != judge.password) {
          needsSync = true;
          print('⚠️ Mismatch found for ${judge.email}');
          break;
        }
      }
      
      if (needsSync || realtimeJudges.length != judges.length) {
        print('🔄 Syncing credentials to Realtime Database...');
        
        // Remove all existing judge nodes
        for (var judgeId in realtimeJudges.keys) {
          await _databaseRef.child('rooms').child(roomId).child('judges').child(judgeId).remove();
        }
        
        // Update totalJudges
        await _databaseRef.child('rooms').child(roomId).update({
          'totalJudges': judges.length,
        });
        
        // Create new judge nodes with credentials from Firestore
        for (var judge in judges) {
          await _databaseRef.child('rooms').child(roomId).child('judges').child(judge.id).set({
            'email': judge.email,
            'password': judge.password,
            'isConnected': false,
            'deviceId': null,
            'connectedAt': null,
            'status': 'Offline',
          });
          print('✅ Synced judge: ${judge.email}');
        }
        
        print('✅ Credentials synced successfully');
      } else {
        print('✅ Credentials are already in sync');
      }
    } catch (e, stackTrace) {
      print('❌ Error syncing credentials: $e');
      print('Stack trace: $stackTrace');
      rethrow;
    }
  }

  // Clean up invalid judge nodes (nodes without email/password)
  Future<void> cleanupInvalidJudgeNodes(String roomId) async {
    try {
      final judgesSnapshot = await _databaseRef.child('rooms').child(roomId).child('judges').get();
      if (!judgesSnapshot.exists || judgesSnapshot.value == null) return;
      
      final judges = judgesSnapshot.value as Map;
      final nodesToRemove = <String>[];
      
      // Find invalid nodes (without email/password)
      for (var entry in judges.entries) {
        final judgeData = entry.value;
        if (judgeData is Map) {
          final judgeDataMap = Map<String, dynamic>.from(judgeData);
          final hasEmail = judgeDataMap.containsKey('email') && 
                         judgeDataMap['email'] != null && 
                         judgeDataMap['email'].toString().isNotEmpty;
          final hasPassword = judgeDataMap.containsKey('password') && 
                            judgeDataMap['password'] != null && 
                            judgeDataMap['password'].toString().isNotEmpty;
          
          if (!hasEmail || !hasPassword) {
            nodesToRemove.add(entry.key.toString());
          }
        }
      }
      
      // Remove invalid nodes
      if (nodesToRemove.isNotEmpty) {
        print('🧹 Cleaning up ${nodesToRemove.length} invalid judge nodes');
        for (var nodeId in nodesToRemove) {
          await _databaseRef.child('rooms').child(roomId).child('judges').child(nodeId).remove();
        }
        print('✅ Invalid judge nodes removed');
      }
    } catch (e) {
      print('Error cleaning up invalid judge nodes: $e');
      // Don't rethrow - this is not critical
    }
  }

  // Update total judges count in Realtime Database
  Future<void> updateTotalJudgesCount(String roomId, int count) async {
    try {
      await _databaseRef.child('rooms').child(roomId).update({
        'totalJudges': count,
      });
    } catch (e) {
      print('Error updating total judges count: $e');
      // Don't rethrow - this is not critical
    }
  }

  // Send start signal to mobile apps
  Future<void> sendStartSignal({
    required String roomId,
    String? judgeId,
    required Map<String, dynamic> currentPlayer,
    String? poomsae01,
    String? poomsae02,
    String? round, // 'firstRound' or 'secondRound'
  }) async {
    try {
      print('📤 Sending start signal to room: $roomId');
      print('Player: ${currentPlayer['name']}');
      print('Poomsae 01: $poomsae01');
      print('Poomsae 02: $poomsae02');
      print('Round: $round');
      
      await _databaseRef
          .child('rooms')
          .child(roomId)
          .child('startSignal')
          .set({
        'judgeId': judgeId, // null means signal is for all judges
        'currentPlayer': currentPlayer,
        'poomsae01': poomsae01,
        'poomsae02': poomsae02,
        'round': round ?? 'firstRound', // Include round information
        'timestamp': DateTime.now().toIso8601String(),
      });
      
      print('✅ Start signal sent successfully');
    } catch (e) {
      print('❌ Error sending start signal: $e');
      rethrow;
    }
  }
}

