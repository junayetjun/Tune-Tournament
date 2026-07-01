import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'dart:io' show Platform;
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _rememberMe = true;

  // --- Design Constants ---
  final Color bgTintColor = const Color(0xFF007358);
  // 100% Color: #96DFE2
  final Color accentColor = const Color(0xFF96DFE2);
  // 0% Color: #9BF6AB (Updated to match your request)
  final Color accentGreen = const Color(0xFF9BF6AB);
  final Color darkFieldColor = const Color(0xFF191A1F);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both email and password')),
      );
      return;
    }

    FocusScope.of(context).unfocus();

    final success = await ref.read(authProvider.notifier).login(email, password);
    if (success) {
      if (mounted) context.go('/home');
    } else {
      if (mounted) {
        final error = ref.read(authProvider).error;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error ?? 'Login failed'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _handleSocialLogin(String provider) async {
    // Map provider names to backend expectations if needed
    // google-oauth2 -> google-oauth2
    // facebook -> facebook
    // apple-id -> apple-id
    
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
      resizeToAvoidBottomInset: false,
      body: SizedBox(
        height: screenHeight,
        width: double.infinity,
        child: Stack(
          children: [
            // --- 1. BACKGROUND LAYER ---
            // --- 1. BACKGROUND LAYER ---
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: screenHeight * 0.55, // Increased slightly
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(
                  bgTintColor,
                  BlendMode.color,
                ),
                child: Image.asset(
                  'assets/images/login_2_bg.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            // Gradient Overlay - Full Screen to ensure bottom is black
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
                    stops: const [0.0, 0.3, 0.55, 1.0],
                  ),
                ),
              ),
            ),

            // --- 2. CONTENT LAYER ---
            Positioned.fill(
              child: SingleChildScrollView(
                child: SizedBox(
                  height: screenHeight,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Spacer(flex: 3),

                          // --- FORM ---

                          // Email
                          _buildLabel("Email or username"),
                          const SizedBox(height: 8),
                          _buildTextField(
                              controller: _emailController,
                              hint: "Email or username"
                          ),

                          const SizedBox(height: 24),

                          // Password
                          _buildLabel("Password"),
                          const SizedBox(height: 8),
                          _buildTextField(
                              controller: _passwordController,
                              hint: "Password",
                              isPassword: true
                          ),

                          const SizedBox(height: 16),

                          // Remember Me
                          Row(
                            children: [
                              Transform.scale(
                                scale: 0.7,
                                child: Switch(
                                  value: _rememberMe,
                                  onChanged: (val) => setState(() => _rememberMe = val),
                                  activeColor: Colors.black,
                                  activeTrackColor: accentColor,
                                  inactiveThumbColor: Colors.white,
                                  inactiveTrackColor: Colors.grey[800],
                                  trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
                                ),
                              ),
                              Text(
                                "Remember me",
                                style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w500,
                                    fontSize: 14
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 32),

                          // --- LOG IN BUTTON (UPDATED COLORS) ---
                          Container(
                            height: 56,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              // 1. Updated Gradient: #9BF6AB to #96DFE2
                              gradient: LinearGradient(
                                colors: [accentGreen, accentColor],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accentColor.withOpacity(0.3),
                                  blurRadius: 20,
                                  offset: const Offset(0, 4),
                                )
                              ],
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: authState.isLoading ? null : _handleLogin,
                                borderRadius: BorderRadius.circular(12),
                                child: Center(
                                  child: authState.isLoading
                                      ? const SizedBox(
                                      height: 24,
                                      width: 24,
                                      child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2)
                                  )
                                      : const Text(
                                    "Log in",
                                    style: TextStyle(
                                      fontFamily: 'Lugfa',
                                      color: Color(0xFF191A1F),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Forgot Password
                          Center(
                            child: TextButton(
                              onPressed: () => context.push('/forgot-password'),
                              child: const Text(
                                "Forgot your password?",
                                style: TextStyle(
                                  fontFamily: 'Lugfa',
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                  decoration: TextDecoration.underline,
                                  decorationColor: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),

                          const Spacer(),

                          // --- Social Login ---
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildSocialButton(
                                asset: 'assets/images/google.png',
                                onTap: () => _handleSocialLogin('google-oauth2'),
                              ),
                              const SizedBox(width: 20),
                              _buildSocialButton(
                                asset: 'assets/images/facebook.png',
                                onTap: () => _handleSocialLogin('facebook'),
                              ),
                              if (kIsWeb || Platform.isIOS) ...[
                                const SizedBox(width: 20),
                                _buildSocialButton(
                                  asset: 'assets/images/apple.png',
                                  onTap: () => _handleSocialLogin('apple-id'),
                                ),
                              ],
                            ],
                          ),

                          const SizedBox(height: 24),

                          const Spacer(),

                          // Sign Up Link
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                  "Don't have an account? ",
                                  style: TextStyle(
                                      fontFamily: 'Lugfa',
                                      color: Colors.grey,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500
                                  )
                              ),
                              GestureDetector(
                                onTap: () => context.push('/register'),
                                child: const Text(
                                  "Sign up now",
                                  style: TextStyle(
                                    fontFamily: 'Lugfa',
                                    color: Colors.white,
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
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        color: const Color(0xFFACACAC),
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    bool isPassword = false
  }) {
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
        obscureText: isPassword,
        style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w500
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

  Widget _buildSocialButton({required String asset, required VoidCallback onTap}) {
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
          asset,
          height: 42,
          width: 42,
        ),
      ),
    );
  }
}