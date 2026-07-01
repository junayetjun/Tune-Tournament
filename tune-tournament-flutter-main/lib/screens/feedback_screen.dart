import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
// import '../utils/app_colors.dart';

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  int _selectedEmoji = 3; // Default selected (Happy)
  final Set<String> _selectedTags = {};

  final List<String> _tags = [
    "Application bugs",
    "Slow loading",
    "Weak functionality",
    "App Support",
    "Bad navigation",
    "Other problems"
  ];

  @override
  Widget build(BuildContext context) {
    // Design Colors from Screenshot
    const Color bgBlack = Colors.black;
    const Color accentMint = Color(0xFF99F5CD);
    const Color textGrey = Color(0xFFB3B3B3);

    return Scaffold(
      backgroundColor: bgBlack,

      // -------------------------
      // APP BAR
      // -------------------------
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: Text(
                "SKIP",
                style: GoogleFonts.poppins(
                  color: accentMint, // Mint Green Skip
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                )
            ),
          ),
          const SizedBox(width: 16),
        ],
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),

            // -------------------------
            // HEADER
            // -------------------------
            Text(
              "How was your overall music\nexperience?",
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "It will help us make Tune Tournament even better.",
              style: GoogleFonts.poppins(color: textGrey, fontSize: 12),
            ),

            const SizedBox(height: 30),

            // -------------------------
            // EMOJI ROW
            // -------------------------
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildEmoji(0, "😠"),
                _buildEmoji(1, "😔"),
                _buildEmoji(2, "😐"),
                _buildEmoji(3, "😊"), // Selected in screenshot
                _buildEmoji(4, "🥰"),
              ],
            ),

            const SizedBox(height: 40),

            // -------------------------
            // TAGS SECTION
            // -------------------------
            Text(
              "What could be better?",
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: _tags.map((tag) => _buildTag(tag, accentMint)).toList(),
            ),

            const SizedBox(height: 40),

            // -------------------------
            // NOTES INPUT
            // -------------------------
            Text(
              "Notes",
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              maxLines: 5,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: "How can we do better?",
                hintStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
                filled: true,
                fillColor: Colors.black, // Black background inside

                // White/Grey Border
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Colors.white38),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: accentMint),
                ),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),

            const SizedBox(height: 40),

            // -------------------------
            // SUBMIT BUTTON
            // -------------------------
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: () => context.pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentMint, // Mint Green Button
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                    "Submit Feedback",
                    style: GoogleFonts.poppins(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 16
                    )
                ),
              ),
            ),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  // Helper: Emoji Selection
  Widget _buildEmoji(int index, String emoji) {
    bool isSelected = _selectedEmoji == index;
    // Specific Mint color for the selected circle background
    const Color selectedBg = Color(0xFF99F5CD); // Mint Green

    return GestureDetector(
      onTap: () => setState(() => _selectedEmoji = index),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          // Only show background color if selected
          color: isSelected ? selectedBg : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Text(
            emoji,
            style: const TextStyle(
              fontSize: 32,
              // You can't easily change emoji color, but this handles the layout
            )
        ),
      ),
    );
  }

  // Helper: Tag Chips
  Widget _buildTag(String tag, Color accentColor) {
    bool isSelected = _selectedTags.contains(tag);
    return GestureDetector(
      onTap: () {
        setState(() {
          if (isSelected) {
            _selectedTags.remove(tag);
          } else {
            _selectedTags.add(tag);
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? accentColor : Colors.black, // Fill Mint if selected, Black if not
          borderRadius: BorderRadius.circular(30), // Fully rounded pill shape
          border: Border.all(
            color: accentColor, // Always Mint Green Border
            width: 1,
          ),
        ),
        child: Text(
          tag,
          style: GoogleFonts.poppins(
            color: isSelected ? Colors.black : Colors.white,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
