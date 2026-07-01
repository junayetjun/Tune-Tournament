import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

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
          "Privacy Policy",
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
              _buildSectionTitle("1. Information We Collect"),
              _buildParagraph("We collect basic account information (such as your email and name) and information regarding your music preferences when you link external accounts (Spotify, Apple Music). We also store your tournament results and vote history."),
              const SizedBox(height: 16),
              
              _buildSectionTitle("2. How We Use Your Data"),
              _buildParagraph("Your data is primarily used to provide you with the tournament experience, generate statistics, and allow you to export your data securely. We do not sell your personal information to third parties."),
              const SizedBox(height: 16),

              _buildSectionTitle("3. Third-Party Integrations"),
              _buildParagraph("Our app connects with third parties (e.g. Spotify, Apple Music) to read your library. We only request the minimum permissions required to perform imports and exports at your request."),
              const SizedBox(height: 16),

              _buildSectionTitle("4. Data Security"),
              _buildParagraph("We take security seriously and use industry-standard precautions to safeguard your data. However, no electronic transmission or storage is 100% secure."),
              const SizedBox(height: 16),

              _buildSectionTitle("5. Your Rights"),
              _buildParagraph("You have the right to request deletion of your account and personal data at any time from within the app settings."),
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
