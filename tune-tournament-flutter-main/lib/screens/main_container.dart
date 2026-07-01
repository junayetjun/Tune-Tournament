import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'drawer_menu.dart';


class MainContainer extends ConsumerWidget {
  final Widget child;
  const MainContainer({super.key, required this.child});

  // Lugfa font family
  final String fontFamily = 'Lugfa';

  @override
  Widget build(BuildContext context, WidgetRef ref) {

    // Design Colors
    const Color accentGreen = Color(0xFF99F5CD);
    const Color inactiveColor = Color(0xFF666666);

    return Scaffold(
      backgroundColor: Colors.black,
      drawer: const DrawerMenu(),

      body: Stack(
        children: [
          Builder(builder: (context) => child),
          if (!GoRouterState.of(context).matchedLocation.startsWith('/player') &&
              !GoRouterState.of(context).matchedLocation.startsWith('/dual-comparison'))
            const SizedBox.shrink(),
        ],
      ),

      // 3. Floating Bottom Navigation Bar with Blur
      extendBody: true,
      bottomNavigationBar: (GoRouterState.of(context).matchedLocation.startsWith('/player') ||
              GoRouterState.of(context).matchedLocation.startsWith('/dual-comparison'))
          ? null
          : Container(
              margin: EdgeInsets.only(bottom: 30 + MediaQuery.of(context).padding.bottom, left: 20, right: 20),
              height: 70,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(40),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(40),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.15),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.8),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // 1. Home
                        _buildNavItem(context, '/home', Icons.home_outlined, accentGreen, inactiveColor),

                        // 2. Library (Poll Icon)
                        _buildNavItem(context, '/library', Icons.poll_outlined, accentGreen, inactiveColor),

                        // 3. Search
                        _buildNavItem(context, '/search', Icons.search, accentGreen, inactiveColor, size: 28),

                        // 4. Profile (Crown Icon)
                        _buildNavItem(context, '/profile', FontAwesomeIcons.crown, accentGreen, inactiveColor, size: 22),

                        // 5. Create Menu (Plus Icon) - Opens Modal
                        _buildNavItem(
                          context,
                          '/create',
                          Icons.add_circle_outline,
                          accentGreen,
                          inactiveColor,
                          size: 30,
                          onCustomTap: () => _showCreateMenu(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  // --- MENU MODAL LOGIC ---

  void _showCreateMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 110),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1C1C1E),
                Color(0xFF2C2C2E),
              ],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.5),
                blurRadius: 30,
                offset: const Offset(0, -10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                "Create New",
                style: TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 24),

              _buildMenuItem(
                icon: Icons.queue_music,
                iconColor: Colors.black,
                bgColor: const Color(0xFF99F5CD),
                title: "Playlist",
                subtitle: "Build a playlist with songs",
                onTap: () {
                  Navigator.pop(context);
                  context.push('/playlists');
                },
              ),
              const SizedBox(height: 14),
              _buildMenuItem(
                icon: Icons.file_upload_outlined,
                iconColor: Colors.black,
                bgColor: const Color(0xFF92E3A9),
                title: "Import",
                subtitle: "Instantly import. Instantly vibe.",
                onTap: () {
                  Navigator.pop(context);
                  context.push('/import');
                },
              ),
              const SizedBox(height: 14),
              _buildMenuItem(
                icon: Icons.leaderboard,
                iconColor: Colors.black,
                bgColor: const Color(0xFFA2E9EB),
                title: "Leaderboard",
                subtitle: "Rise to the top together!",
                onTap: () {
                  Navigator.pop(context);
                  context.push('/leaderboard');
                },
              ),
              const SizedBox(height: 14),
              _buildMenuItem(
                icon: Icons.groups_outlined,
                iconColor: Colors.black,
                bgColor: const Color(0xFFC8F5CD),
                title: "Collaborate",
                subtitle: "Create together with friends",
                onTap: () {
                  Navigator.pop(context);
                  context.push('/collaborate');
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: bgColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: bgColor.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon, color: iconColor, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      color: Colors.grey.shade400,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              color: Colors.grey.shade600,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, String path, dynamic icon, Color activeColor, Color inactiveColor, {double size = 26, VoidCallback? onCustomTap}) {
    final String location = GoRouterState.of(context).matchedLocation;
    final bool isSelected = location.startsWith(path);
    final Color iconColor = (onCustomTap == null && isSelected) ? activeColor : inactiveColor;

    final Widget iconWidget = icon is IconData
        ? Icon(icon, color: iconColor, size: size)
        : FaIcon(icon as FaIconData, color: iconColor, size: size);

    return GestureDetector(
      onTap: onCustomTap ?? () => context.go(path),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: iconWidget,
      ),
    );
  }
}