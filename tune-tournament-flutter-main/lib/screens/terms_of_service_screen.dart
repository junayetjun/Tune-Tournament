import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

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
          "Terms of Service",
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
              _buildSectionTitle("1. Acceptance of Terms"),
              _buildParagraph("By using Tune Tournament, you agree to these Terms of Service. If you disagree, do not use the application. These terms may be updated from time to time."),
              const SizedBox(height: 16),
              
              _buildSectionTitle("2. Description of Service"),
              _buildParagraph("Tune Tournament offers a service that lets you import playlists from external platforms (e.g. Spotify, Apple Music), pair music tracks in tournament brackets, and export the resulting data."),
              const SizedBox(height: 16),

              _buildSectionTitle("3. Third-Party Music Platforms"),
              _buildParagraph("When you connect Tune Tournament to third-party services like Spotify or Apple Music, you must also adhere to their respective Terms of Service. Tune Tournament is not responsible for the availability of their services."),
              const SizedBox(height: 16),

              _buildSectionTitle("4. User Conduct"),
              _buildParagraph("You agree not to use the service for any unlawful purposes or to conduct any activity that would damage, disable, or impair the app's functionality."),
              const SizedBox(height: 16),

              _buildSectionTitle("5. Limitation of Liability"),
              _buildParagraph("Tune Tournament is provided 'as-is' without warranties of any kind. We will not be liable for any damages arising from your use of the application."),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          color: const Color(0xFF99F5CD),
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildParagraph(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        color: Colors.grey[400],
        fontSize: 14,
        height: 1.6,
      ),
    );
  }
}
