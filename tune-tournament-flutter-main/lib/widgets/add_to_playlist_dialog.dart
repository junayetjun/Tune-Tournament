import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/playlist_provider.dart';

class AddToPlaylistDialog extends ConsumerWidget {
  final int songId;

  const AddToPlaylistDialog({super.key, required this.songId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistsProvider);

    return AlertDialog(
      backgroundColor: const Color(0xFF1C1C1E),
      title: const Text("Add to Playlist", style: TextStyle(color: Colors.white)),
      content: SizedBox(
        width: double.maxFinite,
        child: playlistsAsync.when(
          data: (playlists) {
            if (playlists.isEmpty) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("No playlists found", style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () {
                      context.pop(); // Close dialog
                      context.push('/create-playlist');
                    }, 
                    child: const Text("Create New Playlist", style: TextStyle(color: Color(0xFF99F5CD))),
                  )
                ],
              );
            }
            return ListView.builder(
              shrinkWrap: true,
              itemCount: playlists.length,
              itemBuilder: (context, index) {
                final playlist = playlists[index];
                return ListTile(
                  leading: const Icon(Icons.playlist_add, color: Colors.grey),
                  title: Text(playlist.name, style: const TextStyle(color: Colors.white)),
                  subtitle: Text("${playlist.songCount} songs", style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  onTap: () async {
                    final success = await ref.read(playlistActionProvider.notifier).addSongToPlaylist(playlist.id, songId);
                    if (context.mounted) {
                      Navigator.pop(context); // Close dialog
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(success ? "Added to ${playlist.name}" : "Failed to add song"))
                      );
                    }
                  },
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, s) => Text("Error: $e", style: const TextStyle(color: Colors.red)),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
      ],
    );
  }
}
