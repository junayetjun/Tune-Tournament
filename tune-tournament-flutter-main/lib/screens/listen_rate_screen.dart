import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../utils/app_colors.dart';

class ListenRateScreen extends StatelessWidget {
  const ListenRateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        title: Text("Rate Tracks", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 18)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 20),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _buildRatingCard("Post Malone", "Circles", "https://images.unsplash.com/photo-1563240619-44ec00435138?auto=format&fit=crop&w=400&q=80"),
          const SizedBox(height: 20),
          _buildRatingCard("Dua Lipa", "Levitating", "https://images.unsplash.com/photo-1494790108377-be9c29b29330?auto=format&fit=crop&w=400&q=80"),
        ],
      ),
    );
  }

  Widget _buildRatingCard(String artist, String title, String img) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        image: DecorationImage(image: NetworkImage(img), fit: BoxFit.cover),
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withOpacity(0.8)],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
            Text(artist, style: const TextStyle(color: AppColors.textGrey, fontSize: 14)),
            const SizedBox(height: 16),
            Row(
              children: List.generate(5, (index) => const Icon(Icons.star, color: AppColors.neonBlue, size: 24)),
            ),
          ],
        ),
      ),
    );
  }
}
