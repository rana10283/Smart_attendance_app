import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../core/constants/app_colors.dart';
import '../../services/session_service.dart';

class AttendanceGridScreen extends StatefulWidget {
  const AttendanceGridScreen({super.key});

  @override
  State<AttendanceGridScreen> createState() => _AttendanceGridScreenState();
}

class _AttendanceGridScreenState extends State<AttendanceGridScreen> {
  final _sessionService = SessionService();
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  bool _loading = true;
  String? _error;

  List<Map<String, dynamic>> _students = [];
  List<String> _dates = [];
  Map<String, Set<String>> _presentByDate = {};

  StreamSubscription<DatabaseEvent>? _attendanceSub;

  @override
  void initState() {
    super.initState();
    _loadData();
    _attendanceSub = _db.child('attendance').onValue.listen((_) {
      _loadData();
    });
  }

  @override
  void dispose() {
    _attendanceSub?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final students = await _sessionService.getAllStudents();
      final dates = await _sessionService.getAllSessionDates();

      final presentMap = <String, Set<String>>{};
      for (final date in dates) {
        presentMap[date] = await _sessionService.getPresentStudentUids(date);
      }

      if (mounted) {
        setState(() {
          _students = students;
          _dates = dates;
          _presentByDate = presentMap;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Attendance Grid"),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text("Error: $_error", style: const TextStyle(color: AppColors.error)),
        ),
      )
          : _students.isEmpty
          ? const Center(
        child: Text("No students found", style: TextStyle(color: AppColors.grey)),
      )
          : _dates.isEmpty
          ? const Center(
        child: Text("No sessions yet", style: TextStyle(color: AppColors.grey)),
      )
          : SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(AppColors.primary),
            columns: [
              const DataColumn(
                label: Text("Reg No", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              const DataColumn(
                label: Text("Name", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              ..._dates.map(
                    (date) => DataColumn(
                  label: Text(
                    date.length >= 5 ? date.substring(5) : date,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const DataColumn(
                label: Text("Total", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
            rows: _students.map((student) {
              final uid = student['uid'];
              int total = 0;

              final cells = _dates.map((date) {
                final present = _presentByDate[date]?.contains(uid) ?? false;
                if (present) total++;
                return DataCell(
                  present
                      ? const Icon(Icons.check_circle, color: AppColors.success)
                      : const Icon(Icons.remove, color: AppColors.grey),
                );
              }).toList();

              return DataRow(
                cells: [
                  DataCell(Text(student['regNo'] ?? '')),
                  DataCell(Text(student['name'] ?? '')),
                  ...cells,
                  DataCell(
                    Text(
                      "$total",
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}