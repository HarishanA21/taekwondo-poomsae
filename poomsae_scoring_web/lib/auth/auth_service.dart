import 'dart:developer';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final _auth = FirebaseAuth.instance;

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Stream of auth state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Create new user with email and password
  Future<User?> createUserWithEmailAndPassword(
      String email, String password) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
          email: email, password: password);
      log("User created successfully: ${cred.user?.email}");
      return cred.user;
    } on FirebaseAuthException catch (e) {
      log("Error creating user: ${e.code} - ${e.message}");
      rethrow;
    } catch (e) {
      log("Unexpected error creating user: $e");
      rethrow;
    }
  }

  // Login with email and password
  Future<User?> loginUserWithEmailAndPassword(
      String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
          email: email, password: password);
      log("User logged in successfully: ${cred.user?.email}");
      return cred.user;
    } on FirebaseAuthException catch (e) {
      log("Error logging in: ${e.code} - ${e.message}");
      rethrow;
    } catch (e) {
      log("Unexpected error logging in: $e");
      rethrow;
    }
  }

  // Send password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      // Use actionCodeSettings for better email delivery
      await _auth.sendPasswordResetEmail(
        email: email,
        actionCodeSettings: ActionCodeSettings(
          url: 'https://poomsaescoringjpura.firebaseapp.com',
          handleCodeInApp: false,
        ),
      );
      log("Password reset email sent successfully to: $email");
    } on FirebaseAuthException catch (e) {
      log("Error sending password reset: ${e.code} - ${e.message}");
      // Add more specific error handling
      if (e.code == 'user-not-found') {
        // Firebase doesn't reveal if email exists, but we can still show success
        // to prevent email enumeration attacks
        log("Note: Firebase may not send email if user doesn't exist (security feature)");
      }
      rethrow;
    } catch (e) {
      log("Unexpected error sending password reset: $e");
      rethrow;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      log("User signed out successfully");
    } catch (e) {
      log("Error signing out: $e");
      rethrow;
    }
  }

  // Get error message from Firebase Auth Exception
  String getErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'weak-password':
        return 'The password provided is too weak.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'user-not-found':
        return 'No user found for that email.';
      case 'wrong-password':
        return 'Wrong password provided.';
      case 'invalid-email':
        return 'The email address is invalid.';
      case 'user-disabled':
        return 'This user account has been disabled.';
      case 'too-many-requests':
        return 'Too many requests. Please try again later.';
      case 'operation-not-allowed':
        return 'This operation is not allowed.';
      default:
        return 'An error occurred: ${e.message}';
    }
  }
}

