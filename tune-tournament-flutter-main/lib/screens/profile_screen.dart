import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final user = authState.user;

    // 1. Dynamic Data Logic
    final String fullName = user?.fullName ?? "JENNIFER";
    final String email = user?.email ?? "Jennifersmith01@gmail.com";
    String initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : "J";

    // -----------------------
    // COLORS & GRADIENTS
    // -----------------------
    const Color bgBlack = Colors.black;
    const Color bgHeader = Color(0xFF151515);

    // 1. My Library, Download & Feedback Gradient (Top-Left to Bottom-Right)
    const LinearGradient kLibraryDownloadGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF9BF6AB), // 0%
        Color(0xFF96DFE2), // 100%
      ],
    );

    // 2. Playlist Background (Solid #96DFE2)
    const LinearGradient kPlaylistBg = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF96DFE2),
        Color(0xFF96DFE2),
      ],
    );

    return Scaffold(
      backgroundColor: bgBlack,
      body: SingleChildScrollView(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            // -----------------------
            // 1. HEADER SECTION
            // -----------------------
            Container(
              padding: const EdgeInsets.only(bottom: 32),
              decoration: const BoxDecoration(
                color: bgHeader,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(40),
                  bottomRight: Radius.circular(40),
                ),
              ),
              child: Column(
                children: [
                  SizedBox(height: MediaQuery.of(context).padding.top + 10),

                  // --- Custom App Bar ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                          onPressed: () => context.pop(),
                        ),
                        const Text(
                          "My Profile",
                          style: TextStyle(
                            fontFamily: 'Lugfa',
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 18,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => context.push('/edit-profile'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.white38, width: 1),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.edit_outlined, color: Colors.white, size: 14),
                                SizedBox(width: 6),
                                Text(
                                  "Edit",
                                  style: TextStyle(
                                      fontFamily: 'Lugfa',
                                      color: Colors.white,
                                      fontSize: 12
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // --- Profile Image ---
                  Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFA0E8E6),
                      border: Border.all(color: Colors.white, width: 2.5),
                    ),
                    clipBehavior: Clip.hardEdge, // Ensure image clips to circle
                    child: (user?.profileImage != null && user!.profileImage!.isNotEmpty)
                        ? Image.network(
                            user.profileImage!,
                            fit: BoxFit.cover,
                            headers: const {'ngrok-skip-browser-warning': 'true'},
                            errorBuilder: (context, error, stackTrace) {
                              return Center(
                                child: Text(
                                  initial,
                                  style: const TextStyle(
                                    fontFamily: 'Lugfa',
                                    fontSize: 50,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              );
                            },
                          )
                        : Center(
                            child: Text(
                              initial,
                              style: const TextStyle(
                                fontFamily: 'Lugfa',
                                fontSize: 50,
                                color: Colors.white,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                  ),

                  const SizedBox(height: 16),

                  // --- Name & Email ---
                  Text(
                    fullName.toUpperCase(),
                    style: const TextStyle(
                      fontFamily: 'Lugfa',
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    email,
                    style: TextStyle(
                      fontFamily: 'Lugfa',
                      color: Colors.grey.shade500,
                      fontSize: 12,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // --- Dashboard Title ---
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Dashboard",
                        style: TextStyle(
                          fontFamily: 'Lugfa',
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // --- Dashboard Grid ---
                  Center(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.zero,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [

                          // COLUMN 1: My Library (Pushed Down 25px)
                          Column(
                            children: [
                              const SizedBox(height: 25),
                              _buildFixedDashboardCard(
                                title: "My Library",
                                subtitle: "Your collection, always ready.",
                                icon: Icons.music_note_rounded,
                                gradient: kLibraryDownloadGradient,
                                width: 116.39,
                                height: 114.47,
                                onTap: () => context.push('/library'),
                              ),
                            ],
                          ),

                          const SizedBox(width: 15),

                          // COLUMN 2: Playlist + Feedback (Stays Upper)
                          Column(
                            children: [
                              // Playlist Card
                              _buildFixedDashboardCard(
                                title: "Playlist",
                                subtitle: "Perfect for every mood.",
                                icon: Icons.queue_music_rounded,
                                gradient: kPlaylistBg,
                                width: 116.39,
                                height: 114.47,
                                onTap: () => context.push('/playlists'),
                              ),

                              const SizedBox(height: 12),

                              // Feedback Button (Updated Background)
                              GestureDetector(
                                onTap: () => context.push('/feedback'),
                                child: Container(
                                  width: 128,
                                  height: 38.18,
                                  decoration: BoxDecoration(
                                    gradient: kLibraryDownloadGradient, // SAME AS MY LIBRARY
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Text(
                                      "Feedback",
                                      style: const TextStyle(
                                        fontFamily: 'Lugfa',
                                        color: Colors.black,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(width: 15),

                          // COLUMN 3: Download (Pushed Down 25px)
                          Column(
                            children: [
                              const SizedBox(height: 25),
                              _buildFixedDashboardCard(
                                title: "Download",
                                subtitle: "Listen offline, anywhere.",
                                icon: Icons.download_rounded,
                                gradient: kLibraryDownloadGradient,
                                width: 116.39,
                                height: 114.47,
                                onTap: () => context.push('/exports'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // -----------------------
            // 2. SETTINGS SECTION
            // -----------------------
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Settings",
                    style: TextStyle(
                      fontFamily: 'Lugfa',
                      color: Colors.grey.shade500,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildSettingsTile(Icons.person_outline_rounded, "Personal Details", onTap: () => context.push('/edit-profile')),
                  _buildSettingsTile(Icons.notifications_none_rounded, "Notification", onTap: () => context.push('/notifications')),

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Divider(color: Colors.grey.shade900, thickness: 1),
                  ),

                  _buildSettingsTile(Icons.playlist_play_rounded, "Playlist", onTap: () => context.push('/playlists')),
                  _buildSettingsTile(Icons.move_to_inbox_rounded, "Import", onTap: () => context.push('/import')),
                  _buildSettingsTile(Icons.bar_chart_rounded, "Leaderboard", onTap: () => context.push('/tournaments')),

                  // Extra margin for bottom menu
                  const SizedBox(height: 200),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Helper Widgets ---

  Widget _buildFixedDashboardCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required LinearGradient gradient,
    required double width,
    required double height,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon in dark circle
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: const Color(0xFF151515), // Dark background for icon
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    )
                  ]
              ),
              child: Icon(icon, color: gradient.colors.first, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Lugfa',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Lugfa',
                  fontSize: 7,
                  color: Colors.black,
                  fontWeight: FontWeight.w500,
                  height: 1.2,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsTile(IconData icon, String title, {required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: Color(0xFF1C1C1E),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Lugfa',
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white70, size: 24),
          ],
        ),
      ),
    );
  }
}