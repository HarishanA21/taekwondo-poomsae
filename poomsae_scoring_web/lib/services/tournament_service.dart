import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import '../models/tournament.dart';

class TournamentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get all tournaments for a user
  Stream<List<Tournament>> getTournaments(String userId) {
    return _firestore
        .collection('tournaments')
        .where('createdBy', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      try {
        final tournaments = snapshot.docs
            .map((doc) => Tournament.fromMap(doc.data(), doc.id))
            .toList();
        // Sort by creation time (most recent first)
        tournaments.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return tournaments;
      } catch (e) {
        print('Error parsing tournaments: $e');
        return <Tournament>[];
      }
    }).handleError((error) {
      print('Error loading tournaments: $error');
    }).transform(StreamTransformer<List<Tournament>, List<Tournament>>.fromHandlers(
      handleError: (error, stackTrace, sink) {
        print('Stream error handled, returning empty list: $error');
        sink.add(<Tournament>[]);
      },
    ));
  }

  // Create a new tournament
  Future<String> createTournament(Tournament tournament) async {
    try {
      final tournamentData = tournament.toMap();
      // Ensure createdBy is set
      if (tournamentData['createdBy'] == null || tournamentData['createdBy'].toString().isEmpty) {
        throw Exception('createdBy field is required');
      }
      
      print('Creating tournament with data: ${tournamentData.keys}');
      print('createdBy: ${tournamentData['createdBy']}');
      
      final docRef = await _firestore.collection('tournaments').add(tournamentData);
      print('Tournament created successfully with ID: ${docRef.id}');
      return docRef.id;
    } on FirebaseException catch (e) {
      print('Firebase error creating tournament: ${e.code} - ${e.message}');
      if (e.code == 'permission-denied') {
        throw Exception('Permission denied. Please check Firestore security rules are published in Firebase Console.');
      }
      rethrow;
    } catch (e) {
      print('Error creating tournament: $e');
      rethrow;
    }
  }

  // Update a tournament
  Future<void> updateTournament(String tournamentId, Map<String, dynamic> updates) async {
    try {
      updates['updatedAt'] = DateTime.now().toIso8601String();
      await _firestore.collection('tournaments').doc(tournamentId).update(updates);
    } catch (e) {
      print('Error updating tournament: $e');
      rethrow;
    }
  }

  // Delete a tournament
  Future<void> deleteTournament(String tournamentId) async {
    try {
      await _firestore.collection('tournaments').doc(tournamentId).delete();
    } catch (e) {
      print('Error deleting tournament: $e');
      rethrow;
    }
  }

  // Get a single tournament
  Future<Tournament?> getTournament(String tournamentId) async {
    try {
      final doc = await _firestore.collection('tournaments').doc(tournamentId).get();
      if (doc.exists) {
        return Tournament.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      print('Error getting tournament: $e');
      return null;
    }
  }
}

