import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../providers/export_provider.dart';
import '../providers/playlist_provider.dart';
import '../providers/tournament_provider.dart';
import '../models/song.dart';

class ExportsScreen extends ConsumerStatefulWidget {
  const ExportsScreen({super.key});

  @override
  ConsumerState<ExportsScreen> createState() => _ExportsScreenState();
}

class _ExportsScreenState extends ConsumerState<ExportsScreen> {
  // Gradient constants
  static const LinearGradient _appGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF9BF6AB), Color(0xFF7FFFE2)],
  );

  String _selectedFormat = 'CSV';
  String _selectedPlatform = 'spotify';
  String _selectedSource = 'library';
  int? _selectedPlaylistId;
  final _playlistNameController = TextEditingController();

  // Platform export filter state
  int? _pfCount;       // null = All
  String? _pfArtist;
  String? _pfGenre;
  String? _pfDecade;
  final _pfPlaylistNameController = TextEditingController();

  static const List<int> _countOptions = [25, 50, 100, 250, 500, 1000];

  List<Song> _applyPlatformFilters(List<Song> ranked) {
    var s = ranked;
    if (_pfArtist != null) s = s.where((x) => x.artist == _pfArtist).toList();
    if (_pfGenre  != null) s = s.where((x) => x.genre  == _pfGenre ).toList();
    if (_pfDecade != null) {
      final d = int.tryParse(_pfDecade!.replaceAll('s', ''));
      if (d != null) s = s.where((x) => x.year >= d && x.year < d + 10).toList();
    }
    if (_pfCount  != null) s = s.take(_pfCount!).toList();
    return s;
  }

  @override
  void dispose() {
    _playlistNameController.dispose();
    _pfPlaylistNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(exportHistoryProvider);
    final jobsAsync = ref.watch(platformJobsProvider);
    final actionState = ref.watch(exportActionProvider);
    final playlistsAsync = ref.watch(playlistsProvider);
    // Countdown order: worst at index 0, #1 plays last.
    final rankedSongs = ref.watch(tournamentRankingsProvider);
    final filteredForExport = _applyPlatformFilters(rankedSongs).reversed.toList();

    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          // ---------------------------------------------
          // 1. HEADER SECTION
          // ---------------------------------------------
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 16,
              bottom: 20,
              left: 20,
              right: 20,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF1C1C1E),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Row(
              children: [
                // Back Button
                GestureDetector(
                  onTap: () => context.pop(),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2C2C2E),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Exports & Sync",
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        "Export your music library",
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                // Export Icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    gradient: _appGradient,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.cloud_upload_rounded,
                    color: Colors.black,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),

          // ---------------------------------------------
          // 2. BODY SECTION
          // ---------------------------------------------
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Source Selection Section
                  _buildSectionCard(
                    title: "Source Selection",
                    icon: Icons.folder_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStyledDropdown<String>(
                          value: _selectedSource,
                          label: "Source",
                          icon: Icons.library_music_rounded,
                          items: const [
                            DropdownMenuItem(value: 'library', child: Text("All Library")),
                            DropdownMenuItem(value: 'favorites', child: Text("Ranked Songs (Favourite)")),
                            DropdownMenuItem(value: 'playlist', child: Text("Specific Playlist")),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _selectedSource = v!;
                              if (_selectedSource != 'playlist') {
                                _selectedPlaylistId = null;
                              }
                            });
                          },
                        ),
                        if (_selectedSource == 'playlist') ...[
                          const SizedBox(height: 16),
                          playlistsAsync.when(
                            data: (playlists) {
                              if (_selectedPlaylistId != null &&
                                  !playlists.any((p) => p.id == _selectedPlaylistId)) {
                                _selectedPlaylistId = null;
                              }
                              if (_selectedPlaylistId == null && playlists.isNotEmpty) {
                                _selectedPlaylistId = playlists.first.id;
                              }

                              return _buildStyledDropdown<int>(
                                value: _selectedPlaylistId,
                                label: "Select Playlist",
                                icon: Icons.queue_music_rounded,
                                items: playlists
                                    .map((p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text(p.name),
                                ))
                                    .toList(),
                                onChanged: (v) => setState(() => _selectedPlaylistId = v),
                              );
                            },
                            loading: () => const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFF9BF6AB),
                                strokeWidth: 2,
                              ),
                            ),
                            error: (e, _) => Text(
                              "Error loading playlists: $e",
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // File Export Section
                  _buildSectionCard(
                    title: "File Export",
                    icon: Icons.file_download_rounded,
                    child: Column(
                      children: [
                        _buildStyledDropdown<String>(
                          value: _selectedFormat,
                          label: "Format",
                          icon: Icons.insert_drive_file_rounded,
                          items: ['CSV', 'XLSX', 'XML', 'JSON']
                              .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                              .toList(),
                          onChanged: (v) => setState(() => _selectedFormat = v!),
                        ),
                        const SizedBox(height: 20),
                        _buildGradientButton(
                          label: "Export Songs",
                          icon: Icons.download_rounded,
                          isLoading: actionState.isLoading,
                          onTap: () async {
                            if (_selectedSource == 'playlist' && _selectedPlaylistId == null) {
                              _showSnackBar('Please select a playlist');
                              return;
                            }
                            
                            // Find playlist name if applicable
                            String? playlistName;
                            if (_selectedSource == 'playlist' && _selectedPlaylistId != null) {
                              final playlists = playlistsAsync.asData?.value;
                              playlistName = playlists?.firstWhere((p) => p.id == _selectedPlaylistId).name;
                            }

                            await ref.read(exportActionProvider.notifier).exportSongs(
                              _selectedFormat,
                              source: _selectedSource,
                              playlistId: _selectedPlaylistId,
                              playlistName: playlistName,
                            );
                            
                            if (actionState.hasError) {
                              _showSnackBar('Export failed: ${actionState.error}');
                            } else {
                              _showSnackBar('Export saved successfully!');
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── Platform Export Section ──────────────────────────────
                  _buildSectionCard(
                    title: "Sync to Platform",
                    icon: Icons.sync_rounded,
                    child: _buildPlatformExportContent(
                      rankedSongs, filteredForExport, actionState),
                  ),
                  const SizedBox(height: 20),

                  // History Section
                  _buildSectionHeader("History", Icons.history_rounded),
                  const SizedBox(height: 12),
                  historyAsync.when(
                    data: (history) => history.isEmpty
                        ? _buildEmptyStateSmall("No history available")
                        : Column(
                      children: history.map((h) => _buildHistoryItem(h)).toList(),
                    ),
                    loading: () => const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF9BF6AB),
                        strokeWidth: 2,
                      ),
                    ),
                    error: (e, _) => Text("Error: $e", style: const TextStyle(color: Colors.red)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------
  // PLATFORM EXPORT CONTENT
  // ---------------------------------------------
  Widget _buildPlatformExportContent(
    List<Song> all, List<Song> filtered, AsyncValue<void> actionState) {

    if (all.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'Complete a ranking tournament first to export a ranked playlist.',
          style: TextStyle(color: Colors.grey[500], fontSize: 13),
          textAlign: TextAlign.center,
        ),
      );
    }

    final artists = all.map((s) => s.artist).where((a) => a.isNotEmpty).toSet().toList()..sort();
    final genres  = all.map((s) => s.genre ).where((g) => g.isNotEmpty && g != 'Unknown').toSet().toList()..sort();
    final decadeInts = all.where((s) => s.year > 0).map((s) => (s.year ~/ 10) * 10).toSet().toList()..sort();
    final decades = decadeInts.map((d) => '${d}s').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Count chips ───────────────────────────────────────────────────
        Text('Filter', style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12)),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _pfChip('All', _pfCount == null, () => setState(() => _pfCount = null)),
              const SizedBox(width: 6),
              ..._countOptions.map((n) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: _pfChip('Top $n', _pfCount == n, () => setState(() => _pfCount = n)),
              )),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ── Dropdown row ─────────────────────────────────────────────────
        Row(
          children: [
            if (artists.isNotEmpty)
              Expanded(child: _pfDropdown('Artist', _pfArtist, artists,
                  (v) => setState(() => _pfArtist = v))),
            if (artists.isNotEmpty && genres.isNotEmpty) const SizedBox(width: 8),
            if (genres.isNotEmpty)
              Expanded(child: _pfDropdown('Genre', _pfGenre, genres,
                  (v) => setState(() => _pfGenre = v))),
          ],
        ),
        if (decades.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _pfDropdown('Decade', _pfDecade, decades,
                (v) => setState(() => _pfDecade = v))),
            const SizedBox(width: 8),
            Expanded(child: const SizedBox()),
          ]),
        ],
        const SizedBox(height: 8),

        // ── Active-filter summary + clear ────────────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${filtered.length} song${filtered.length == 1 ? '' : 's'} selected',
              style: GoogleFonts.poppins(
                color: const Color(0xFF9BF6AB),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (_pfArtist != null || _pfGenre != null || _pfDecade != null || _pfCount != null)
              GestureDetector(
                onTap: () => setState(() {
                  _pfArtist = null; _pfGenre = null;
                  _pfDecade = null; _pfCount = null;
                }),
                child: Text('Clear filters',
                    style: GoogleFonts.poppins(color: Colors.red[300], fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // ── Playlist name ─────────────────────────────────────────────────
        _buildStyledTextField(
          controller: _pfPlaylistNameController,
          label: 'Playlist Name',
          hint: 'e.g. My Top 50 Classic Rock',
          icon: Icons.playlist_add_rounded,
        ),
        const SizedBox(height: 20),

        // ── Platform buttons ──────────────────────────────────────────────
        Row(
          children: [
            Expanded(
              child: _buildPlatformButton(
                label: 'Spotify',
                color: const Color(0xFF1DB954),
                icon: Icons.music_note_rounded,
                isLoading: actionState.isLoading,
                onTap: filtered.isEmpty ? null : () => _syncToPlatform('spotify', filtered),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildPlatformButton(
                label: 'Apple Music',
                color: Colors.white,
                icon: Icons.apple_rounded,
                isLoading: actionState.isLoading,
                onTap: filtered.isEmpty ? null : () => _syncToPlatform('apple_music', filtered),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _pfChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: active ? const LinearGradient(
            colors: [Color(0xFF9BF6AB), Color(0xFF7FFFE2)],
          ) : null,
          color: active ? null : const Color(0xFF2C2C2E),
          borderRadius: BorderRadius.circular(20),
          border: active ? null : Border.all(color: Colors.white12),
        ),
        child: Text(label,
            style: GoogleFonts.poppins(
              color: active ? Colors.black : Colors.white70,
              fontSize: 12,
              fontWeight: active ? FontWeight.bold : FontWeight.w500,
            )),
      ),
    );
  }

  Widget _pfDropdown(String label, String? value, List<String> options, void Function(String?) onSelected) {
    return PopupMenuButton<String>(
      color: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (val) => setState(() => onSelected(val.isEmpty ? null : val)),
      itemBuilder: (ctx) => [
        PopupMenuItem(value: '', child: Text('All', style: GoogleFonts.poppins(color: Colors.white54, fontSize: 13))),
        ...options.map((opt) => PopupMenuItem(
          value: opt,
          child: Text(opt, style: GoogleFonts.poppins(
            color: value == opt ? const Color(0xFF9BF6AB) : Colors.white,
            fontSize: 13,
          )),
        )),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF2C2C2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: value != null ? const Color(0xFF9BF6AB) : Colors.white12,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: Text(
                value ?? label,
                style: GoogleFonts.poppins(
                  color: value != null ? const Color(0xFF9BF6AB) : Colors.white54,
                  fontSize: 12,
                  fontWeight: value != null ? FontWeight.w600 : FontWeight.normal,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white38, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildPlatformButton({
    required String label,
    required Color color,
    required IconData icon,
    required VoidCallback? onTap,
    bool isLoading = false,
  }) {
    final disabled = onTap == null || isLoading;
    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: disabled ? Colors.grey[800] : color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: disabled ? Colors.white12 : color.withOpacity(0.5)),
        ),
        child: isLoading
            ? Center(child: SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(color: color, strokeWidth: 2)))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: disabled ? Colors.white24 : color, size: 18),
                  const SizedBox(width: 6),
                  Text(label, style: GoogleFonts.poppins(
                    color: disabled ? Colors.white24 : color,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  )),
                ],
              ),
      ),
    );
  }

  Future<void> _syncToPlatform(String platform, List<Song> songs) async {
    final name = _pfPlaylistNameController.text.trim();
    if (name.isEmpty) {
      _showSnackBar('Please enter a playlist name');
      return;
    }
    final songIds = songs.map((s) => s.id).toList();
    final success = await ref.read(exportActionProvider.notifier).exportPlatform(
      platform,
      source: 'ranked_filtered',
      playlistName: name,
      songIds: songIds,
    );
    if (success) {
      _showSnackBar('Playlist "$name" queued for sync to ${platform == 'spotify' ? 'Spotify' : 'Apple Music'}!');
    } else {
      _showSnackBar('Sync failed. Check your ${platform == 'spotify' ? 'Spotify' : 'Apple Music'} connection.');
    }
  }

  // ---------------------------------------------
  // SECTION CARD
  // ---------------------------------------------
  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color.fromRGBO(255, 255, 255, 0.05),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ShaderMask(
                shaderCallback: (bounds) => _appGradient.createShader(bounds),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  // ---------------------------------------------
  // SECTION HEADER
  // ---------------------------------------------
  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        ShaderMask(
          shaderCallback: (bounds) => _appGradient.createShader(bounds),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------
  // STYLED DROPDOWN - MATCHING TEXTFIELD STYLE
  // ---------------------------------------------
  Widget _buildStyledDropdown<T>({
    required T? value,
    required String label,
    required IconData icon,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      dropdownColor: const Color(0xFF2C2C2E),
      style: const TextStyle(color: Colors.white, fontSize: 16),
      icon: ShaderMask(
        shaderCallback: (bounds) => _appGradient.createShader(bounds),
        child: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white),
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey[500]),
        prefixIcon: ShaderMask(
          shaderCallback: (bounds) => _appGradient.createShader(bounds),
          child: Icon(icon, color: Colors.white),
        ),
        filled: true,
        fillColor: const Color(0xFF1C1C1E),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(
            color: Color(0xFF9BF6AB),
            width: 1.5,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(
            color: Color(0xFF7FFFE2),
            width: 2,
          ),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(
            color: Color(0xFF9BF6AB),
            width: 1.5,
          ),
        ),
      ),
      items: items,
      onChanged: onChanged,
    );
  }

  // ---------------------------------------------
  // STYLED TEXT FIELD
  // ---------------------------------------------
  Widget _buildStyledTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white, fontSize: 16),
      cursorColor: const Color(0xFF9BF6AB),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: Colors.grey[500]),
        hintStyle: TextStyle(color: Colors.grey[700], fontSize: 13),
        prefixIcon: ShaderMask(
          shaderCallback: (bounds) => _appGradient.createShader(bounds),
          child: Icon(icon, color: Colors.white),
        ),
        filled: true,
        fillColor: const Color(0xFF1C1C1E),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(
            color: Color(0xFF9BF6AB),
            width: 1.5,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(
            color: Color(0xFF7FFFE2),
            width: 2,
          ),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(
            color: Color(0xFF9BF6AB),
            width: 1.5,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------
  // GRADIENT BUTTON
  // ---------------------------------------------
  Widget _buildGradientButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: isLoading ? null : _appGradient,
          color: isLoading ? Colors.grey[800] : null,
          borderRadius: BorderRadius.circular(30),
          boxShadow: isLoading
              ? null
              : const [
            BoxShadow(
              color: Color.fromRGBO(155, 246, 171, 0.3),
              blurRadius: 15,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else ...[
              Icon(icon, color: Colors.black, size: 22),
              const SizedBox(width: 10),
              Text(
                label,
                style: GoogleFonts.poppins(
                  color: Colors.black,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------
  // OUTLINED BUTTON
  // ---------------------------------------------
  Widget _buildOutlinedButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: isLoading ? Colors.grey[700]! : const Color(0xFF9BF6AB),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.grey[600],
                ),
              )
            else ...[
              ShaderMask(
                shaderCallback: (bounds) => _appGradient.createShader(bounds),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------
  // PLATFORM CHIP
  // ---------------------------------------------
  Widget _buildPlatformChip(String value, String label, IconData icon, Color color) {
    final isSelected = _selectedPlatform == value;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedPlatform = value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected
                ? Color.fromRGBO(color.red, color.green, color.blue, 0.15)
                : const Color(0xFF2C2C2E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? color : const Color.fromRGBO(255, 255, 255, 0.1),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected ? color : Colors.grey[500],
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.poppins(
                  color: isSelected ? Colors.white : Colors.grey[500],
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------
  // JOB ITEM
  // ---------------------------------------------
  Widget _buildJobItem(dynamic job) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color.fromRGBO(155, 246, 171, 0.2),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2C2C2E),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: ShaderMask(
                      shaderCallback: (bounds) => _appGradient.createShader(bounds),
                      child: const Icon(
                        Icons.sync_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    job.platform.toUpperCase(),
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  gradient: _appGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  "${job.progress}%",
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: job.progress / 100,
              backgroundColor: const Color(0xFF2C2C2E),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF9BF6AB)),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------
  // HISTORY ITEM
  // ---------------------------------------------
  Widget _buildHistoryItem(dynamic item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color.fromRGBO(155, 246, 171, 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ShaderMask(
              shaderCallback: (bounds) => _appGradient.createShader(bounds),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.exportType,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.timestamp,
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C2E),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              item.format,
              style: GoogleFonts.poppins(
                color: const Color(0xFF9BF6AB),
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------
  // EMPTY STATE SMALL
  // ---------------------------------------------
  Widget _buildEmptyStateSmall(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color.fromRGBO(255, 255, 255, 0.05),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xFF2C2C2E),
              shape: BoxShape.circle,
            ),
            child: ShaderMask(
              shaderCallback: (bounds) => _appGradient.createShader(bounds),
              child: const Icon(
                Icons.inbox_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------
  // SNACK BAR
  // ---------------------------------------------
  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF1C1C1E),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(
          bottom: 200,
          left: 20,
          right: 20,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}