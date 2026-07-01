import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          "Help Center",
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFaqItem(
                "How do I link my accounts?",
                "Go to Settings and Privacy -> Connected Accounts. Tap Connect next to your preferred music platform (e.g. Spotify) to authorize.",
              ),
              const SizedBox(height: 16),
              _buildFaqItem(
                "How do tournaments work?",
                "Tournaments pit your songs against each other in head-to-head battles. You vote on your favorites, and eventually a winner is crowned!",
              ),
              const SizedBox(height: 16),
              _buildFaqItem(
                "How do I export a playlist?",
                "Navigate to the Exports screen. Choose your stats or selected songs and hit export. You can also save direct to Spotify/Apple Music.",
              ),
              const SizedBox(height: 16),
              _buildFaqItem(
                "I forgot my password, what do I do?",
                "Log out if you are logged in. Go to the login screen and tap 'Forgot Password?'. Enter your email and you will receive a reset OTP code.",
              ),
              const SizedBox(height: 40),
              Center(
                child: Text(
                  "Need more help?",
                  style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  "Contact us at support@tunetournament.com",
                  style: GoogleFonts.poppins(color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFaqItem(String question, String answer) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: ExpansionTile(
        iconColor: const Color(0xFF99F5CD),
        collapsedIconColor: Colors.white70,
        title: Text(
          question,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16.0, right: 16.0, bottom: 16.0),
            child: Text(
              answer,
              style: GoogleFonts.poppins(color: Colors.grey[400], height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
