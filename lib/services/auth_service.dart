import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _db = FirebaseDatabase.instance.ref();


  Future<UserModel?> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
    String regNo = '',
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = credential.user!.uid;

      final newUser = UserModel(
        uid: uid,
        name: name,
        email: email,
        role: role,
        regNo: regNo,
      );


      await _db.child('users').child(uid).set(newUser.toMap());

      return newUser;
    } on FirebaseAuthException catch (e) {
      throw e.message ?? 'Signup failed';
    }
  }

  // Login existing user
  Future<UserModel?> login({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = credential.user!.uid;

      final snapshot = await _db.child('users').child(uid).get();

      if (snapshot.exists) {
        return UserModel.fromMap(snapshot.value as Map<dynamic, dynamic>);
      } else {
        throw 'User data not found';
      }
    } on FirebaseAuthException catch (e) {
      throw e.message ?? 'Login failed';
    }
  }


  Future<void> logout() async {
    await _auth.signOut();
  }
}