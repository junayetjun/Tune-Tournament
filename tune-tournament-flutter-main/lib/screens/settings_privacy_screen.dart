import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../providers/music_provider.dart';

class SettingsPrivacyScreen extends ConsumerWidget {
  const SettingsPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final integrationsAsync = ref.watch(integrationsProvider);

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
          "Settings and Privacy",
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              _buildSectionHeader("Connected Accounts"),
              const SizedBox(height: 16),
              integrationsAsync.when(
                data: (integrations) => ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: integrations.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final integration = integrations[index];
                    return _buildIntegrationCard(
                      context,
                      ref,
                      platform: integration['platform'],
                      name: integration['name'],
                      isConnected: integration['is_connected'],
                      iconPath: integration['icon_url'],
                    );
                  },
                ),
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20.0),
                    child: CircularProgressIndicator(color: Color(0xFF99F5CD)),
                  ),
                ),
                error: (err, stack) => Center(
                  child: Text(
                    "Error loading connections",
                    style: GoogleFonts.poppins(color: Colors.redAccent),
                  ),
                ),
              ),
              const SizedBox(height: 40),
              _buildSectionHeader("Account Support"),
              const SizedBox(height: 16),
              _buildSupportItem(
                context,
                icon: Icons.help_outline,
                title: "Help Center",
                route: '/help-center',
              ),
              _buildSupportItem(
                context,
                icon: Icons.description_outlined,
                title: "Terms of Service",
                route: '/terms-of-service',
              ),
              _buildSupportItem(
                context,
                icon: Icons.privacy_tip_outlined,
                title: "Privacy Policy",
                route: '/privacy-policy',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title.toUpperCase(),
      style: GoogleFonts.poppins(
        color: Colors.grey,
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildIntegrationCard(
    BuildContext context,
    WidgetRef ref, {
    required String platform,
    required String name,
    required bool isConnected,
    required String iconPath,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.asset(
              iconPath,
              width: 32,
              height: 32,
              errorBuilder: (context, error, stackTrace) => const Icon(Icons.music_note, color: Colors.white54),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  isConnected ? "Connected" : "Not connected",
                  style: GoogleFonts.poppins(
                    color: isConnected ? const Color(0xFF99F5CD) : Colors.grey,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (isConnected)
            TextButton(
              onPressed: () => _confirmDisconnect(context, ref, platform, name),
              style: TextButton.styleFrom(
                foregroundColor: Colors.redAccent,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              child: const Text("Disconnect"),
            )
          else
            ElevatedButton(
              onPressed: () {
                // Navigate to import music to connect
                Navigator.of(context).pop();
                // We'd need to push to import with the specific source if possible
                // For now, just go to import screen
                // context.push('/import'); // Needs context from go_router
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white12,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              child: const Text("Connect"),
            ),
        ],
      ),
    );
  }

  Widget _buildSupportItem(BuildContext context, {required IconData icon, required String title, String? route}) {
    return InkWell(
      onTap: () {
        if (route != null) {
          context.push(route);
        }
      },
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
        child: Row(
          children: [
            Icon(icon, color: Colors.white70, size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white24),
          ],
        ),
      ),
    );
  }

  void _confirmDisconnect(BuildContext context, WidgetRef ref, String platform, String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Disconnect $name",
          style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          "Are you sure you want to disconnect your $name account? You won't be able to import songs until you connect again.",
          style: GoogleFonts.poppins(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel", style: GoogleFonts.poppins(color: Colors.white)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final success = await ref.read(musicActionProvider.notifier).disconnectPlatform(platform);
              if (context.mounted) {
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Successfully disconnected from $name")),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Failed to disconnect from $name")),
                  );
                }
              }
            },
            child: Text(
              "Disconnect",
              style: GoogleFonts.poppins(color: Colors.redAccent, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
