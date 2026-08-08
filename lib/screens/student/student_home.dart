import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../core/constants/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/session_service.dart';
import '../auth/login_screen.dart';
import '../teacher/attendance_grid_screen.dart';

class StudentHome extends StatefulWidget {
  final String uid;
  final String name;
  final String regNo;

  const StudentHome({
    super.key,
    required this.uid,
    required this.name,
    required this.regNo,
  });

  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  final _sessionService = SessionService();
  bool _isProcessing = false;

  Future<void> _onQRDetected(String rawData) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      String sessionId;
      String scannedToken;


      if (rawData.contains(':')) {
        final parts = rawData.split(':');
        sessionId = parts[0];
        scannedToken = parts[1];
      } else {
        final now = DateTime.now();
        sessionId = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
        scannedToken = rawData;
      }

      final result = await _sessionService.verifyToken(
        sessionId: sessionId,
        scannedToken: scannedToken,
        studentUid: widget.uid,
        studentName: widget.name,
        studentRegNo: widget.regNo,
      );

      if (mounted) {
        if (result['success'] == true) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              title: const Text("✅ Attendance Marked"),
              content: Text("Present for Date: ${result['date']}"),
              actions: [
                TextButton(
                  onPressed: () {
                    setState(() => _isProcessing = false);
                    Navigator.pop(context);
                    Navigator.pop(context);
                  },
                  child: const Text("OK"),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Scan failed'),
              duration: const Duration(seconds: 2),
            ),
          );

          await Future.delayed(const Duration(seconds: 2));
          if (mounted) {
            setState(() => _isProcessing = false);
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _openScanner() {
    setState(() => _isProcessing = false);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _ScannerScreen(onDetected: _onQRDetected),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Student Dashboard"),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        actions: [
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
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: AppColors.primary),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    widget.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner, color: AppColors.primary),
              title: const Text("Scan QR"),
              onTap: () {
                Navigator.pop(context);
                _openScanner();
              },
            ),
            ListTile(
              leading: const Icon(Icons.history, color: AppColors.primary),
              title: const Text("Attendance History"),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => _AttendanceHistoryScreen(uid: widget.uid),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.grid_on, color: AppColors.primary),
              title: const Text("Attendance Grid"),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AttendanceGridScreen()),
                );
              },
            ),
          ],
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "Welcome, ${widget.name}!",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text("Scan QR to Mark Attendance"),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
              ),
              onPressed: _openScanner,
            ),
          ],
        ),
      ),
    );
  }
}

class _ScannerScreen extends StatelessWidget {
  final Function(String) onDetected;

  const _ScannerScreen({required this.onDetected});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Scan QR Code"),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
      ),
      body: MobileScanner(
        onDetect: (capture) {
          final barcodes = capture.barcodes;
          if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
            onDetected(barcodes.first.rawValue!);
          }
        },
      ),
    );
  }
}

class _AttendanceHistoryScreen extends StatelessWidget {
  final String uid;

  const _AttendanceHistoryScreen({required this.uid});

  @override
  Widget build(BuildContext context) {
    final sessionService = SessionService();

    return Scaffold(
      appBar: AppBar(
        title: const Text("Attendance History"),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
      ),
      body: StreamBuilder<DatabaseEvent>(
        stream: sessionService.studentHistoryStream(uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data?.snapshot.value;

          if (data == null) {
            return const Center(
              child: Text("No attendance record yet", style: TextStyle(color: AppColors.grey)),
            );
          }

          final map = Map<dynamic, dynamic>.from(data as Map);
          final records = map.values
              .map((v) => Map<String, dynamic>.from(v as Map))
              .toList();
          records.sort((a, b) => (b['markedAt'] as int).compareTo(a['markedAt'] as int));

          return ListView.builder(
            itemCount: records.length,
            itemBuilder: (context, index) {
              final record = records[index];
              return ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.success,
                  child: Icon(Icons.check, color: Colors.white),
                ),
                title: const Text("Present"),
                subtitle: Text("Date: ${record['date']}"),
              );
            },
          );
        },
      ),
    );
  }
}