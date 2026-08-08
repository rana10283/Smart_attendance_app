import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../core/constants/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/session_service.dart';
import '../auth/login_screen.dart';
import 'attendance_grid_screen.dart';
import 'student_management_screen.dart';

class TeacherHome extends StatefulWidget {
  final String name;

  const TeacherHome({super.key, required this.name});

  @override
  State<TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<TeacherHome> {
  final _sessionService = SessionService();
  final _durationController = TextEditingController(text: '10');

  DateTime _selectedDate = DateTime.now();
  String? _sessionId;
  bool _sessionActive = false;
  String? _currentToken;
  Timer? _refreshTimer;
  Timer? _countdownTimer;
  int _secondsLeft = 0;

  StreamSubscription<DatabaseEvent>? _attendanceSub;
  List<Map<String, dynamic>> _attendanceList = [];

  Future<void> _startSession() async {
    final minutes = int.tryParse(_durationController.text);
    if (minutes == null || minutes <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('give right duration(minute)')),
      );
      return;
    }

    final dateStr =
        "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";

    final sessionId = await _sessionService.startSession(durationMinutes: minutes, date: dateStr);

    setState(() {
      _sessionId = sessionId;
      _sessionActive = true;
      _secondsLeft = minutes * 60;
      _attendanceList = [];
    });

    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (timer) async {
      if (_secondsLeft <= 0 || _sessionId == null) {
        _stopSession();
        return;
      }
      await _sessionService.refreshToken(_sessionId!);
    });

    _sessionService.sessionStream(_sessionId!).listen((event) {
      final data = event.snapshot.value;
      if (data != null && mounted) {
        final map = Map<String, dynamic>.from(data as Map);
        setState(() {
          _currentToken = map['currentToken'];
        });
      }
    });

    _attendanceSub = _sessionService.attendanceStream(_sessionId!).listen((event) {
      final data = event.snapshot.value;
      if (mounted) {
        if (data == null) {
          setState(() => _attendanceList = []);
        } else {
          final map = Map<dynamic, dynamic>.from(data as Map);
          final list = map.values
              .map((v) => Map<String, dynamic>.from(v as Map))
              .toList();
          list.sort((a, b) => (a['markedAt'] as int).compareTo(b['markedAt'] as int));
          setState(() => _attendanceList = list);
        }
      }
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft <= 0) {
        timer.cancel();
        _stopSession();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _stopSession() {
    _refreshTimer?.cancel();
    _countdownTimer?.cancel();
    if (_sessionId != null) {
      _sessionService.endSession(_sessionId!);
    }
    setState(() {
      _sessionActive = false;
      _currentToken = null;
    });
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return "$m:$s";
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _countdownTimer?.cancel();
    _attendanceSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: _sessionActive
            ? IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text("Stop Session?"),
                content: const Text("Do you want to exit?"),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
                  TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Yes")),
                ],
              ),
            );
            if (confirm == true) _stopSession();
          },
        )
            : null,
        title: const Text("Teacher Dashboard"),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.people_outline),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const StudentManagementScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.grid_on),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AttendanceGridScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await AuthService().logout();
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                      (route) => false,
                );
              }
            },
          ),
        ],
      ),
      body: _sessionActive ? _buildActiveSession() : _buildStartForm(),
    );
  }

  Widget _buildStartForm() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "Welcome, ${widget.name}!",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today, color: AppColors.primary),
              title: Text(
                "Date: ${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}",
              ),
              trailing: TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2025),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => _selectedDate = picked);
                  }
                },
                child: const Text("Change"),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: "Session Duration (minutes)",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _startSession,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 32),
              ),
              child: const Text("Start Session"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveSession() {
    return Column(
      children: [
        const SizedBox(height: 16),
        Text(
          "Time Left: ${_formatTime(_secondsLeft)}",
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 16),
        if (_currentToken != null && _sessionId != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 10,
                ),
              ],
            ),
            child: QrImageView(
              data: "$_sessionId:$_currentToken", // sessionId এবং token একসাথে এনকোড করা হলো
              size: 160,
            ),
          ),
        const SizedBox(height: 8),
        Text("Token: $_currentToken", style: const TextStyle(color: AppColors.grey)),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _stopSession,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: AppColors.white,
          ),
          child: const Text("Stop Session"),
        ),
        const Divider(height: 32),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Icon(Icons.people, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                "Present: ${_attendanceList.length}",
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _attendanceList.isEmpty
              ? const Center(child: Text("No students yet", style: TextStyle(color: AppColors.grey)))
              : ListView.builder(
            itemCount: _attendanceList.length,
            itemBuilder: (context, index) {
              final student = _attendanceList[index];
              return ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.success,
                  child: Icon(Icons.check, color: Colors.white),
                ),
                title: Text(student['studentName'] ?? ''),
                subtitle: Text(student['date'] ?? ''),
              );
            },
          ),
        ),
      ],
    );
  }
}