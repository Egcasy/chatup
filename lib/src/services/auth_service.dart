import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<void> signInWithEmailAndPassword(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
    await _updateOnlineStatus(true);
  }

  Future<void> signUpWithEmailAndPassword({
    required String email,
    required String password,
    required String username,
  }) async {
    UserCredential cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    if (cred.user != null) {
      // Create user in Firestore
      UserModel newUser = UserModel(
        uid: cred.user!.uid,
        username: username,
        displayName: username, // Default to username
        searchIndex: _generateSearchIndex(username),
        onlineStatus: 'online',
        lastSeen: DateTime.now().millisecondsSinceEpoch,
        photoURL: null, // Default
      );

      await _firestore
          .collection('users')
          .doc(newUser.uid)
          .set(newUser.toMap());
    }
  }

  Future<void> signOut() async {
    await _updateOnlineStatus(false);
    await _auth.signOut();
  }

  Future<void> _updateOnlineStatus(bool isOnline) async {
    if (currentUser != null) {
      await _firestore.collection('users').doc(currentUser!.uid).update({
        'onlineStatus': isOnline ? 'online' : 'offline',
        'lastSeen': DateTime.now().millisecondsSinceEpoch,
      });
    }
  }

  List<String> _generateSearchIndex(String term) {
    List<String> index = [];
    String temp = "";
    for (int i = 0; i < term.length; i++) {
      temp = temp + term[i].toLowerCase();
      index.add(temp);
    }
    return index;
  }
}
