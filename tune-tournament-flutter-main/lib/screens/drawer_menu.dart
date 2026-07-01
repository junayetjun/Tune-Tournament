import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../utils/api/api_config.dart';

class DrawerMenu extends ConsumerWidget {
  const DrawerMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;

    // Background color
    const Color drawerBackgroundColor = Color(0xFF151515);

    // Fallback "Facebook-style" dummy image
    const String dummyProfilePic = "https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png";

    // Determine which image to show
    final ImageProvider profileImage = (user?.profileImage != null && user!.profileImage!.isNotEmpty)
        ? NetworkImage(user.profileImage!, headers: ApiConfig.getHeaders(user.profileImage!))
        : NetworkImage(dummyProfilePic, headers: ApiConfig.getHeaders(dummyProfilePic));

    return Drawer(
      backgroundColor: drawerBackgroundColor,
      width: MediaQuery.of(context).size.width * 0.85,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),

              // ---------------------------
              // 1. Profile Header (Dynamic)
              // ---------------------------
              InkWell(
                onTap: () {
                  context.pop();
                  context.push('/profile');
                },
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        image: DecorationImage(
                          image: profileImage,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        user?.fullName ?? "Guest User",
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 50),

              // ---------------------------
              // 2. Menu Items
              // ---------------------------
              _buildDrawerItem(
                context,
                icon: Icons.add_circle_outline,
                title: "Import Music",
                onTap: () {
                  context.pop();
                  context.push('/import');
                },
              ),

              const SizedBox(height: 24),

              _buildDrawerItem(
                context,
                icon: Icons.electric_bolt_outlined,
                title: "What's New",
                onTap: () {
                  context.pop();
                  context.push('/home');
                },
              ),

              const SizedBox(height: 24),

              _buildDrawerItem(
                context,
                icon: Icons.history_toggle_off_outlined,
                title: "Recents",
                onTap: () {
                  context.pop();
                  context.push('/library');
                },
              ),

              const SizedBox(height: 24),

              _buildDrawerItem(
                context,
                icon: Icons.settings_outlined,
                title: "Settings and Privacy",
                onTap: () {
                  context.pop();
                  context.push('/settings');
                },
              ),

              const Spacer(),

              _buildDrawerItem(
                context,
                icon: Icons.logout,
                title: "Logout",
                color: Colors.redAccent,
                onTap: () async {
                  final shouldLogout = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      backgroundColor: const Color(0xFF222222),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      title: Text("Logout", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
                      content: Text("Are you sure you want to log out?", style: GoogleFonts.poppins(color: Colors.grey)),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text("Cancel", style: GoogleFonts.poppins(color: Colors.white)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text("Logout", style: GoogleFonts.poppins(color: const Color(0xFF99F5CD), fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  );

                  if (shouldLogout == true) {
                    // Close drawer first
                    if (context.mounted) Navigator.pop(context);
                    
                    try {
                      await ref.read(authProvider.notifier).logout();
                    } catch (e) {
                      debugPrint("Logout error: $e");
                    }
                    
                    if (context.mounted) {
                      context.go('/welcome');
                    }
                  }
                },
              ),

              const SizedBox(height: 20),
              Center(
                child: Container(
                  width: 100,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerItem(BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color color = Colors.white,
  }) {
    return InkWell(
      onTap: onTap,
      splashColor: Colors.white10,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 16),
            Text(
              title,
              style: GoogleFonts.poppins(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
