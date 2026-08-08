import 'dart:math';
import 'package:firebase_database/firebase_database.dart';

class SessionService {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  String _todayDate() {
    final now = DateTime.now();
    return "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
  }


  Future<String> startSession({required int durationMinutes, String? date}) async {
    final sessionDate = date ?? _todayDate();
    final now = DateTime.now();
    final startTime = now.millisecondsSinceEpoch;
    final endTime = startTime + (durationMinutes * 60 * 1000);

    final token = _generateRandomToken();
    final tokenExpiresAt = startTime + 20000;

    await _db.child('sessions').child(sessionDate).set({
      'startTime': startTime,
      'endTime': endTime,
      'date': sessionDate,
      'isActive': true,
      'currentToken': token,
      'tokenExpiresAt': tokenExpiresAt,
    });

    return sessionDate;
  }


  Future<void> refreshToken(String sessionId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final token = _generateRandomToken();
    final tokenExpiresAt = now + 20000;


    await _db.child('sessions').child(sessionId).update({
      'currentToken': token,
      'tokenExpiresAt': tokenExpiresAt,
      'isActive': true,
    });
  }

  Future<void> endSession(String sessionId) async {
    await _db.child('sessions').child(sessionId).update({
      'isActive': false,
    });
  }

  Stream<DatabaseEvent> sessionStream(String sessionId) {
    return _db.child('sessions').child(sessionId).onValue;
  }


  Future<Map<String, dynamic>> verifyToken({
    required String sessionId,
    required String scannedToken,
    required String studentUid,
    required String studentName,
    required String studentRegNo,
  }) async {
    final snapshot = await _db.child('sessions').child(sessionId).get();

    if (!snapshot.exists) {
      return {'success': false, 'message': 'Session not found'};
    }

    final data = Map<String, dynamic>.from(snapshot.value as Map);
    final now = DateTime.now().millisecondsSinceEpoch;

    final isActive = data['isActive'] == true;


    final endTime = (data['endTime'] as num?)?.toInt() ?? 0;
    final tokenExpiresAt = (data['tokenExpiresAt'] as num?)?.toInt() ?? 0;
    final currentToken = data['currentToken'];
    final date = data['date'];

    if (!isActive) {
      return {'success': false, 'message': 'Session is inactive'};
    }

    if (now > endTime) {
      return {'success': false, 'message': 'Session has ended'};
    }

    if (currentToken != scannedToken) {
      return {'success': false, 'message': 'Invalid QR code'};
    }

    if (now > tokenExpiresAt) {
      return {'success': false, 'message': 'QR code expired, ask teacher to refresh'};
    }

    final attendanceRef = _db.child('attendance').child(sessionId).child(studentUid);
    final existing = await attendanceRef.get();

    if (existing.exists) {
      return {'success': false, 'message': 'Attendance already marked'};
    }

    final attendanceData = {
      'studentUid': studentUid,
      'studentName': studentName,
      'studentRegNo': studentRegNo,
      'date': date,
      'markedAt': now,
    };

    await attendanceRef.set(attendanceData);
    await _db.child('student_attendance').child(studentUid).child(sessionId).set(attendanceData);

    return {'success': true, 'date': date};
  }

  Stream<DatabaseEvent> attendanceStream(String sessionId) {
    return _db.child('attendance').child(sessionId).onValue;
  }

  Stream<DatabaseEvent> studentHistoryStream(String studentUid) {
    return _db.child('student_attendance').child(studentUid).onValue;
  }


  Future<List<Map<String, dynamic>>> getAllStudents() async {
    final snapshot = await _db.child('users').get();
    if (!snapshot.exists) return [];

    final map = Map<dynamic, dynamic>.from(snapshot.value as Map);
    final students = map.values
        .map((v) => Map<String, dynamic>.from(v as Map))
        .where((u) => u['role'] == 'student')
        .toList();

    students.sort((a, b) => (a['regNo'] ?? '').toString().compareTo((b['regNo'] ?? '').toString()));
    return students;
  }


  Future<List<String>> getAllSessionDates() async {
    final snapshot = await _db.child('sessions').get();
    if (!snapshot.exists) return [];

    final map = Map<dynamic, dynamic>.from(snapshot.value as Map);
    final dates = map.keys.map((k) => k.toString()).toList();
    dates.sort();
    return dates;
  }


  Future<Set<String>> getPresentStudentUids(String date) async {
    final snapshot = await _db.child('attendance').child(date).get();
    if (!snapshot.exists) return {};

    final map = Map<dynamic, dynamic>.from(snapshot.value as Map);
    return map.keys.map((k) => k.toString()).toSet();
  }

  String _generateRandomToken() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    return List.generate(6, (index) => chars[random.nextInt(chars.length)]).join();
  }
}