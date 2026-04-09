import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_profile.dart';

class UserProfileService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get user profile
  Future<UserProfile?> getUserProfile(String uid) async {
    try {
      final doc = await _firestore
          .collection('userProfiles')
          .doc(uid)
          .get(const GetOptions(source: Source.server));
      if (doc.exists) {
        return UserProfile.fromMap(doc.data()!);
      }
      return null;
    } on FirebaseException catch (e) {
      // Handle offline/unavailable errors gracefully
      if (e.code == 'unavailable' || e.code == 'failed-precondition') {
        print('Firestore unavailable, will create profile from Auth user');
        return null; // Return null to trigger profile creation from Auth
      }
      print('Error getting user profile: ${e.code} - ${e.message}');
      return null;
    } catch (e) {
      print('Error getting user profile: $e');
      return null;
    }
  }

  // Create or update user profile
  Future<void> saveUserProfile(UserProfile profile) async {
    try {
      await _firestore
          .collection('userProfiles')
          .doc(profile.uid)
          .set(profile.toMap(), SetOptions(merge: true));
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        print('Permission denied: Make sure Firestore rules are configured. Using Auth user data as fallback.');
        // Don't throw - allow app to continue with Auth user data
        return;
      }
      print('Error saving user profile: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      print('Error saving user profile: $e');
      rethrow;
    }
  }

  // Update user profile
  Future<void> updateUserProfile(String uid, Map<String, dynamic> updates) async {
    try {
      updates['updatedAt'] = DateTime.now().toIso8601String();
      await _firestore
          .collection('userProfiles')
          .doc(uid)
          .update(updates);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        print('Permission denied: Make sure Firestore rules are configured.');
        // Don't throw - allow app to continue
        return;
      }
      print('Error updating user profile: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      print('Error updating user profile: $e');
      rethrow;
    }
  }

  // Initialize user profile from auth user
  Future<UserProfile> initializeUserProfile(User user) async {
    try {
      final existing = await getUserProfile(user.uid);
      if (existing != null) {
        return existing;
      }
    } catch (e) {
      print('Could not get existing profile, creating new one: $e');
    }

    // Create profile from Auth user data
    final profile = UserProfile(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      photoUrl: user.photoURL,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    // Try to save to Firestore, but don't fail if it doesn't work
    try {
      await saveUserProfile(profile);
    } catch (e) {
      print('Could not save profile to Firestore, using Auth data: $e');
      // Continue with profile created from Auth user
    }
    
    return profile;
  }

  // Update email in Firebase Auth and Firestore
  Future<void> updateEmail(String newEmail) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('No user logged in');
      
      await user.updateEmail(newEmail);
      await user.reload();
      
      // Also update in Firestore
      await updateUserProfile(user.uid, {'email': newEmail});
    } catch (e) {
      print('Error updating email: $e');
      rethrow;
    }
  }

  // Update password
  Future<void> updatePassword(String newPassword) async {
    try {
      await _auth.currentUser?.updatePassword(newPassword);
    } catch (e) {
      print('Error updating password: $e');
      rethrow;
    }
  }
}

