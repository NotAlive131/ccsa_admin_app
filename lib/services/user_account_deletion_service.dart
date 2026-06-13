import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class UserAccountDeletionService {
  const UserAccountDeletionService._();

  static Future<void> deleteUserAccount({
    required String uid,
    required String email,
    required String password,
  }) async {
    FirebaseApp? tempApp;

    try {
      tempApp = await Firebase.initializeApp(
        name: 'deleteUserApp_${DateTime.now().microsecondsSinceEpoch}',
        options: Firebase.app().options,
      );

      final tempAuth = FirebaseAuth.instanceFor(app: tempApp);
      final userCredential = await tempAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      await userCredential.user?.delete();
      await FirebaseFirestore.instance.collection('users').doc(uid).delete();
    } on FirebaseAuthException catch (error) {
      throw _buildDeletionError(error);
    } finally {
      if (tempApp != null) {
        await tempApp.delete();
      }
    }
  }

  static String _buildDeletionError(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
        return 'Could not delete the Firebase Auth account automatically. '
            'The saved login credentials no longer match this user.';
      case 'network-request-failed':
        return 'Could not reach Firebase. Check the connection and try again.';
      default:
        return error.message ?? 'Account deletion failed.';
    }
  }
}
