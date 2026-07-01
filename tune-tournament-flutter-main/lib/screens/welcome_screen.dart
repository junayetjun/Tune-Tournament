import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    // Design Colors
    const Color bgTintColor = Color(0xFF007358);
    // 100% Color: #96DFE2
    const Color accentColor = Color(0xFF96DFE2);
    // 0% Color: #9BF6AB
    const Color accentGreen = Color(0xFF9BF6AB);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // --- FIX: EXPLICIT BLACK BACKGROUND ---
          // This ensures the bottom half is solid black in Release mode,
          // preventing the green tint from bleeding through or the Scaffold
          // background from failing to render.
          Positioned.fill(
            child: Container(
              color: Colors.black,
            ),
          ),

          // --- BACKGROUND LAYER ---
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: screenHeight * 0.55,
            // Added ClipRect as a defensive measure to prevent the ColorFiltered
            // shader from bleeding outside its bounds on specific GPUs.
            child: ClipRect(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColorFiltered(
                      colorFilter: const ColorFilter.mode(
                        bgTintColor,
                        BlendMode.color,
                      ),
                      child: Image.asset(
                        'assets/images/login_1_bg.png',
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
                            Colors.black.withOpacity(0.8),
                            Colors.black,
                          ],
                          stops: const [0.0, 0.4, 0.8, 1.0],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // --- CONTENT LAYER ---
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 1. Increased Spacer flex from 4 to 6 to push content down
                  const Spacer(flex: 6),

                  // 2. Added extra specific padding
                  const SizedBox(height: 20),

                  Image.asset(
                    'assets/images/login_1_logo.png',
                    width: 90,
                    height: 90,
                  ),

                  const SizedBox(height: 35),

                  Text(
                    "Tune into Millions\nof Tracks!",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),

                  const Spacer(flex: 5),

                  // --- SIGN UP FREE BUTTON ---
                  Container(
                    width: 382,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient: const LinearGradient(
                        colors: [accentGreen, accentColor],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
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
                        onTap: () => context.push('/register'),
                        borderRadius: BorderRadius.circular(10),
                        child: const Center(
                          child: Text(
                            "Sign up free",
                            style: TextStyle(
                              fontFamily: 'Lugfa',
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF191A1F),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // --- LOG IN BUTTON (Gradient Border) ---
                  Container(
                    width: 382,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      // Gradient Background acts as the border
                      gradient: const LinearGradient(
                        colors: [accentGreen, accentColor],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                    ),
                    // Padding creates the border thickness (1px)
                    child: Padding(
                      padding: const EdgeInsets.all(1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF191A1F), // Inner dark color
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              context.push('/login');
                            },
                            borderRadius: BorderRadius.circular(9),
                            child: const Center(
                              child: Text(
                                "Log in",
                                style: TextStyle(
                                  fontFamily: 'Lugfa',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 50),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}