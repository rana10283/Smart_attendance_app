import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../widgets/custom_button.dart';
import '../../services/auth_service.dart';
import '../../services/biometric_service.dart';
import 'signup_screen.dart';
import '../student/student_home.dart';
import '../teacher/teacher_home.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  final _biometricService = BiometricService();
  bool _isLoading = false;
  bool _checkingBiometric = true;

  @override
  void initState() {
    super.initState();
    _tryBiometricLogin();
  }


  Future<void> _tryBiometricLogin() async {
    final enabled = await _biometricService.isBiometricEnabled();

    if (enabled) {
      final available = await _biometricService.isBiometricAvailable();
      if (available) {
        final success = await _biometricService.authenticate();
        if (success) {
          final creds = await _biometricService.getSavedCredentials();
          if (creds != null) {
            try {
              await _loginWithCredentials(
                creds['email']!,
                creds['password']!,
                skipBiometricPrompt: true,
              );
              return;
            } catch (e) {

              await _biometricService.setBiometricEnabled(false);
            }
          }
        }
      }
    }

    if (mounted) {
      setState(() => _checkingBiometric = false);
    }
  }

  Future<void> _handleLogin() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields')),
      );
      return;
    }
    await _loginWithCredentials(_emailController.text.trim(), _passwordController.text.trim());
  }

  Future<void> _loginWithCredentials(String email, String password, {bool skipBiometricPrompt = false}) async {
    setState(() => _isLoading = true);

    try {
      final user = await _authService.login(email: email, password: password);

      if (mounted && user != null) {
        if (user.role == 'teacher') {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => TeacherHome(name: user.name)),
                (route) => false,
          );
        } else {

          if (!skipBiometricPrompt) {
            final savedCreds = await _biometricService.getSavedCredentials();

            final isSameUser = savedCreds != null && savedCreds['email'] == email;


            if (!isSameUser && mounted) {
              await _askEnableBiometric(email, password);
            }
          }

          if (mounted) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (context) => StudentHome(uid: user.uid, name: user.name, regNo: user.regNo),
              ),
                  (route) => false,
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
      rethrow;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _askEnableBiometric(String email, String password) async {
    final available = await _biometricService.isBiometricAvailable();
    if (!available || !mounted) return;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Enable Fingerprint Login?"),
        content: const Text("Would you like to enable fingerprint login for quick access next time?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Skip"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Enable"),
          ),
        ],
      ),
    );

    if (result == true) {

      await _biometricService.setBiometricEnabled(true, email: email, password: password);
    } else {

      await _biometricService.setBiometricEnabled(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingBiometric) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Card(
              elevation: 2,
              color: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      "Smart Attendance",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 30),

                    TextField(
                      controller: _emailController,
                      decoration: InputDecoration(
                        labelText: "Email",
                        prefixIcon: const Icon(Icons.email_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: "Password",
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    CustomButton(
                      text: "Login",
                      isLoading: _isLoading,
                      onPressed: _handleLogin,
                    ),
                    const SizedBox(height: 20),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          "Don't have an account? ",
                          style: TextStyle(color: AppColors.grey),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const SignupScreen(),
                              ),
                            );
                          },
                          child: const Text(
                            "Sign Up",
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}