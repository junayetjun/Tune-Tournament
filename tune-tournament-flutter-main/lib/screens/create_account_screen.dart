import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';

class CreateAccountScreen extends ConsumerStatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  ConsumerState<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends ConsumerState<CreateAccountScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // --- Design Constants ---
  final Color bgTintColor = const Color(0xFF007358);
  // 100% Color: #96DFE2
  final Color accentColor = const Color(0xFF96DFE2);
  // 0% Color: #9BF6AB (Updated to match your request)
  final Color accentGreen = const Color(0xFF9BF6AB);
  final Color darkFieldColor = const Color(0xFF191A1F);

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirm = _confirmPasswordController.text.trim();

    if (name.isEmpty || email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields')),
      );
      return;
    }

    if (password != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match')),
      );
      return;
    }

    final nameParts = name.split(' ');
    final firstName = nameParts.first;
    final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';

    final success = await ref.read(authProvider.notifier).register(
      username: email.split('@').first,
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
    );

    if (success) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account created! Please verify your email.')),
        );
        context.push('/otp-verification', extra: {'email': email, 'purpose': 'registration'});
      }
    } else {
      if (mounted) {
        final error = ref.read(authProvider).error;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error ?? 'Registration failed'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _handleSocialLogin(String provider) async {
    await ref.read(authProvider.notifier).startSocialLogin(
      provider,
      onSuccess: () {
        if (mounted) context.go('/home');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SingleChildScrollView(
        child: SizedBox(
          height: screenHeight,
          child: Stack(
            children: [
              // --- 1. BACKGROUND LAYER ---
              // --- 1. BACKGROUND LAYER ---
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: screenHeight * 0.45,
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    bgTintColor,
                    BlendMode.color,
                  ),
                  child: Image.asset(
                    'assets/images/login_3_bg.png',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        bgTintColor.withOpacity(0.2),
                        Colors.transparent,
                        Colors.black,
                        Colors.black,
                      ],
                      stops: const [0.0, 0.3, 0.45, 1.0],
                    ),
                  ),
                ),
              ),

              // --- 2. CONTENT LAYER ---
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 100),

                      // Title
                      Text(
                        "Create Account",
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),

                      const Spacer(flex: 1),

                      // Fields
                      _buildTextField(_nameController, "Name"),
                      const SizedBox(height: 16),
                      _buildTextField(_emailController, "Email"),
                      const SizedBox(height: 16),
                      _buildTextField(_passwordController, "Password", obscureText: true),
                      const SizedBox(height: 16),
                      _buildTextField(_confirmPasswordController, "Confirm password", obscureText: true),

                      const SizedBox(height: 32),

                      // --- SIGN UP BUTTON (UPDATED) ---
                      Container(
                        height: 56,
                        decoration: BoxDecoration(
                          // 1. Updated Gradient: Left (#9BF6AB) -> Right (#96DFE2)
                          gradient: LinearGradient(
                            colors: [accentGreen, accentColor],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: accentColor.withOpacity(0.25),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            )
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: authState.isLoading ? null : _handleRegister,
                            borderRadius: BorderRadius.circular(12),
                            child: Center(
                              child: authState.isLoading
                                  ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.black,
                                  strokeWidth: 2,
                                ),
                              )
                                  : const Text(
                                "Sign up",
                                style: TextStyle(
                                  fontFamily: 'Lugfa',
                                  color: Color(0xFF191A1F), // Dark Text
                                  fontWeight: FontWeight.w600,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 32),

                      // "Or sign up with"
                      const Text(
                        "Or sign up with",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Lugfa',
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),

                      const SizedBox(height: 25),

                      // Social Icons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildSocialButton(
                            'assets/images/google.png',
                            () => _handleSocialLogin('google-oauth2'),
                          ),
                          const SizedBox(width: 25),
                          _buildSocialButton(
                            'assets/images/facebook.png',
                            () => _handleSocialLogin('facebook'),
                          ),
                          if (kIsWeb || Platform.isIOS) ...[
                            const SizedBox(width: 25),
                            _buildSocialButton(
                              'assets/images/apple.png',
                              () => _handleSocialLogin('apple-id'),
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 25),

                      // Footer
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "Already have an account? / ",
                            style: TextStyle(
                              fontFamily: 'Lugfa',
                              color: Colors.grey[400],
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => context.go('/login'),
                            child: Text(
                              "LOG IN",
                              style: GoogleFonts.poppins(
                                color: accentColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const Spacer(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSocialButton(String assetPath, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Image.asset(
          assetPath,
          height: 42,
          width: 42,
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint, {bool obscureText = false}) {
    return Container(
      decoration: BoxDecoration(
        color: darkFieldColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: accentColor,
          width: 1,
        ),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        style: GoogleFonts.poppins(
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.poppins(color: Colors.white),
          filled: false,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          border: InputBorder.none,
        ),
      ),
    );
  }
}