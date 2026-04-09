import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/project.dart';

class ProjectService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get all projects for a user
  Stream<List<Project>> getProjects(String userId) {
    return _firestore
        .collection('projects')
        .where('createdBy', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      try {
        final projects = snapshot.docs
            .map((doc) => Project.fromMap(doc.data(), doc.id))
            .toList();
        // Sort by creation time (most recent first) and limit to 7
        projects.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return projects.take(7).toList();
      } catch (e) {
        print('Error parsing projects: $e');
        return <Project>[];
      }
    }).handleError((error) {
      // Log error
      print('Error loading projects: $error');
    }).transform(StreamTransformer<List<Project>, List<Project>>.fromHandlers(
      handleError: (error, stackTrace, sink) {
        // On error, emit empty list instead of crashing
        print('Stream error handled, returning empty list: $error');
        sink.add(<Project>[]);
      },
    ));
  }

  // Get recent projects (all users, for admin)
  Stream<List<Project>> getRecentProjects({int limit = 7}) {
    return _firestore
        .collection('projects')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      try {
        return snapshot.docs
            .map((doc) => Project.fromMap(doc.data(), doc.id))
            .toList();
      } catch (e) {
        print('Error parsing recent projects: $e');
        return <Project>[];
      }
    }).handleError((error) {
      // Log error
      print('Error loading recent projects: $error');
    }).transform(StreamTransformer<List<Project>, List<Project>>.fromHandlers(
      handleError: (error, stackTrace, sink) {
        // On error, emit empty list instead of crashing
        print('Stream error handled, returning empty list: $error');
        sink.add(<Project>[]);
      },
    ));
  }

  // Create a new project
  Future<String> createProject(Project project) async {
    try {
      final docRef = await _firestore.collection('projects').add(project.toMap());
      return docRef.id;
    } catch (e) {
      print('Error creating project: $e');
      rethrow;
    }
  }

  // Delete a project
  Future<void> deleteProject(String projectId) async {
    try {
      await _firestore.collection('projects').doc(projectId).delete();
    } catch (e) {
      print('Error deleting project: $e');
      rethrow;
    }
  }

  // Update a project
  Future<void> updateProject(String projectId, Map<String, dynamic> updates) async {
    try {
      updates['updatedAt'] = DateTime.now().toIso8601String();
      await _firestore.collection('projects').doc(projectId).update(updates);
    } catch (e) {
      print('Error updating project: $e');
      rethrow;
    }
  }
}

