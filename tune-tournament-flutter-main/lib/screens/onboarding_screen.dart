import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The specific "Mint Green" accent color
    const Color accentColor = Color(0xFF99F5CD);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ---------------------------------------------------------
          // 1. BACKGROUND IMAGE
          // ---------------------------------------------------------
          Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/images/welcome_screen_bg.png'),
                fit: BoxFit.cover,
              ),
            ),
          ),

          // ---------------------------------------------------------
          // 2. CONTENT
          // ---------------------------------------------------------
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20), // ✅ Added top spacing

                // SKIP Button
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () async {
                          await ref.read(authProvider.notifier).completeOnboarding();
                          if (context.mounted) {
                            context.go('/home');
                          }
                        },
                        child: const Text(
                          "SKIP",
                          style: TextStyle(
                            fontFamily: 'Lugfa',
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Main Text
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "YOUR MUSIC SPACE",
                        style: TextStyle(
                          fontFamily: 'Lugfa',
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 12,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        "Smart Music",
                        style: TextStyle(
                          fontFamily: 'Lugfa',
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          height: 1.1,
                        ),
                      ),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontFamily: 'Lugfa',
                            height: 1.1,
                          ),
                          children: [
                            TextSpan(
                              text: "Tune ",
                              style: TextStyle(
                                fontFamily: 'Lugfa',
                                color: accentColor,
                                fontSize: 34,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            TextSpan(
                              text: "Entertainment",
                              style: TextStyle(
                                fontFamily: 'Lugfa',
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 50),

                // NEXT Button
                Center(
                  child: InkWell(
                    onTap: () async {
                      await ref.read(authProvider.notifier).completeOnboarding();
                      if (context.mounted) {
                        context.go('/import');
                      }
                    },
                    borderRadius: BorderRadius.circular(30),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Text(
                            "NEXT",
                            style: TextStyle(
                              fontFamily: 'Lugfa',
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(width: 15),
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: accentColor,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_forward,
                              color: Colors.black,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 60), // ✅ Increased bottom spacing (was 30)
              ],
            ),
          ),
        ],
      ),
    );
  }
}