import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart'; // Ensure this is in pubspec.yaml
import 'patient_dashboard.dart';
import 'patient_profile_setup_page.dart';
import 'custom_snackbar_util.dart';
import 'forgot_password_page.dart';

class PatientAuthPage extends StatefulWidget {
  const PatientAuthPage({super.key});

  @override
  State<PatientAuthPage> createState() => _PatientAuthPageState();
}

class _PatientAuthPageState extends State<PatientAuthPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLogin = true;
  bool loading = false;
  bool _obscurePassword = true; // Track password visibility

  Future<void> submit() async {
    if (emailController.text.isEmpty || passwordController.text.isEmpty) {
      _showError("Please fill in all fields");
      return;
    }

    setState(() => loading = true);
    try {
      if (isLogin) {
        final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: emailController.text.trim(),
          password: passwordController.text.trim(),
        );

        final doc = await FirebaseFirestore.instance
            .collection('patient_users')
            .doc(cred.user!.uid)
            .get();

        if (!mounted) return;
        if (!doc.exists) {
          // No patient user doc - new registration, go to profile setup
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientProfileSetupPage()));
        } else {
          // Check if profile is complete
          final hasPatientId = doc.data()?['patientId'] != null;
          if (!hasPatientId) {
            // User registered but didn't complete profile
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientProfileSetupPage()));
          } else {
            // Existing user with complete profile
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientDashboard()));
          }
        }
      } else {
        // New registration - create auth account and redirect to profile setup
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: emailController.text.trim(),
          password: passwordController.text.trim(),
        );
        
        // Navigate to profile setup
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientProfileSetupPage()));
      }
    } catch (e) {
      _showError(e.toString());
    }
    setState(() => loading = false);
  }

  void _showError(String msg) {
    CustomSnackBarUtil.error(
      context: context,
      message: msg,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Matching background theme
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          // Background Gradient Element
         Container(
  height: MediaQuery.of(context).size.height * 0.4,
  decoration: BoxDecoration( // Removed 'const' because of runtime opacity calls
    gradient: LinearGradient(
      colors: [
        const Color(0xFF2196F3).withOpacity(0.8),
        const Color(0xFF64B5F6).withOpacity(0.8),
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    borderRadius: const BorderRadius.only(
      bottomLeft: Radius.circular(50),
      bottomRight: Radius.circular(50),
    ),
  ),
),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // --- APP ICON SECTION ---
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      shape: BoxShape.circle,
                      // boxShadow: [
                      //   BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 10))
                      // ],
                    ),
                    child: Image.asset(
                      'assets/icons/app_icon.png', // Replace with your actual asset path
                      height: 70,
                      width: 70,
                      errorBuilder: (context, error, stackTrace) => const Icon(Icons.health_and_safety, size: 60, color: Color(0xFF2563EB)),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // --- MAIN AUTH CARD ---
                  Container(
                    width: 450,
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 25,
                          offset: const Offset(0, 15),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isLogin ? "Welcome Back" : "Join Health Connect",
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isLogin ? "Login to manage your care" : "Create a high-class medical profile",
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(fontSize: 14, color: Colors.grey.shade500),
                        ),
                        const SizedBox(height: 35),

                        // --- EMAIL FIELD ---
                        _buildTextField(
                          controller: emailController,
                          label: "Email Address",
                          icon: Icons.alternate_email_rounded,
                          type: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 20),

                        // --- PASSWORD FIELD ---
                        _buildTextField(
                          controller: passwordController,
                          label: "Password",
                          icon: Icons.lock_outline_rounded,
                          isPassword: true,
                          obscureText: _obscurePassword,
                          onToggleVisibility: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        const SizedBox(height: 35),

                        // --- SUBMIT BUTTON ---
                        // Use a Container or DecoratedBox to apply the high-class gradient
Container(
  width: double.infinity, // Ensures button takes full width of the card
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(16),
    gradient: LinearGradient(
      colors: [
        const Color(0xFF2196F3).withOpacity(0.9), // Slightly higher opacity for text readability
        const Color(0xFF64B5F6).withOpacity(0.9),
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    boxShadow: [
      BoxShadow(
        color: const Color(0xFF2196F3).withOpacity(0.3),
        blurRadius: 12,
        offset: const Offset(0, 6),
      ),
    ],
  ),

  child: ElevatedButton(
    onPressed: loading ? null : submit,
    style: ElevatedButton.styleFrom(
      backgroundColor: Colors.transparent, // Required to see the gradient
      shadowColor: Colors.transparent,     // Using Container shadow instead
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
    ),
    child: loading
        ? const SizedBox(
            height: 20, 
            width: 20, 
            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
          )
        : Text(
            isLogin ? "Sign In" : "Register Now",
            style: const TextStyle(
              fontSize: 16, 
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5, // Adds a touch of class to the text
            ),
          ),
  ),
),
                        const SizedBox(height: 25),

                        // --- FORGOT PASSWORD LINK ---
                        if (isLogin)
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ForgotPasswordPage(),
                                ),
                              );
                            },
                            child: const Text(
                              "Forgot Password?",
                              style: TextStyle(
                                color: Color(0xFF2196F3),
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ),

                        // --- TOGGLE FLOW ---
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isLogin ? "New to platform?" : "Already a member?", 
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                            ),
                            TextButton(
                              onPressed: () => setState(() => isLogin = !isLogin),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                isLogin ? "Create Account" : "Sign In",
                                style: const TextStyle(
                                  // --- UPDATED TO MATCH YOUR THEME BLUE ---
                                  color: Color(0xFF2196F3), 
                                  fontWeight: FontWeight.bold, 
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isPassword = false,
    TextInputType type = TextInputType.text,
    bool obscureText = false,
    VoidCallback? onToggleVisibility,
  }) {
    return TextField(
      controller: controller,
      obscureText: isPassword ? obscureText : false,
      keyboardType: type,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF2563EB), size: 22),
        suffixIcon: isPassword
            ? IconButton(
                icon: Icon(
                  obscureText ? Icons.visibility_off : Icons.visibility,
                  color: const Color(0xFF94A3B8),
                ),
                onPressed: onToggleVisibility,
              )
            : null,
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(vertical: 18),
      ),
    );
  }
}