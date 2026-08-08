import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../core/constants/app_colors.dart';

class StudentManagementScreen extends StatefulWidget {
  const StudentManagementScreen({super.key});

  @override
  State<StudentManagementScreen> createState() => _StudentManagementScreenState();
}

class _StudentManagementScreenState extends State<StudentManagementScreen> {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  // স্টুডেন্ট ডিলিট করার ফাংশন
  Future<void> _deleteStudent(String uid, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Student?"),
        content: Text("Are you sure you want to delete '$name'? This action cannot be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete", style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {

        await _db.child('users').child(uid).remove();
        await _db.child('student_attendance').child(uid).remove();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Student deleted successfully"),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Failed to delete: $e"),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Manage Students"),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
      ),

      body: StreamBuilder<DatabaseEvent>(
        stream: _db.child('users').onValue,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text("Error: ${snapshot.error}", style: const TextStyle(color: AppColors.error)),
            );
          }

          final data = snapshot.data?.snapshot.value;

          if (data == null) {
            return const Center(
              child: Text("No students found", style: TextStyle(color: AppColors.grey)),
            );
          }

          try {
            final map = Map<dynamic, dynamic>.from(data as Map);
            final students = <Map<String, dynamic>>[];

            map.forEach((key, value) {
              if (value is Map) {
                final user = Map<String, dynamic>.from(value);

                if (user['role'] == 'student') {

                  user['uid'] = user['uid'] ?? key.toString();
                  students.add(user);
                }
              }
            });


            students.sort((a, b) => (a['regNo'] ?? '').toString().compareTo((b['regNo'] ?? '').toString()));

            if (students.isEmpty) {
              return const Center(
                child: Text("No students found", style: TextStyle(color: AppColors.grey)),
              );
            }

            return ListView.builder(
              itemCount: students.length,
              padding: const EdgeInsets.all(8),
              itemBuilder: (context, index) {
                final student = students[index];
                final studentUid = student['uid'] ?? '';
                final studentName = student['name'] ?? 'Unknown';
                final regNo = student['regNo'] ?? '';

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary,
                      child: Text(
                        studentName.isNotEmpty ? studentName[0].toUpperCase() : '?',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    title: Text(studentName, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text("Reg No: $regNo"),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppColors.error),
                      onPressed: () {
                        if (studentUid.isNotEmpty) {
                          _deleteStudent(studentUid, studentName);
                        }
                      },
                    ),
                  ),
                );
              },
            );
          } catch (e) {
            return Center(
              child: Text("Data parsing error: $e", style: const TextStyle(color: AppColors.error)),
            );
          }
        },
      ),
    );
  }
}