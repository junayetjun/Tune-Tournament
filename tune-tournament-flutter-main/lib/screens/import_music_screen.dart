import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async'; // Added for Timer

import '../providers/auth_provider.dart';
import '../providers/music_provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../utils/api/api_config.dart';

class ImportMusicScreen extends ConsumerStatefulWidget {
  const ImportMusicScreen({super.key});

  @override
  ConsumerState<ImportMusicScreen> createState() => _ImportMusicScreenState();
}

class _ImportMusicScreenState extends ConsumerState<ImportMusicScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  String _selectedSource = 'spotify';
  int _currentStep = 0; // 0 = Splash, 1 = Platform Selection, 2 = Playlist Selection, 3 = Song Selection
  bool _isLoading = false;
  bool _waitingForAuth = false;
  List<Map<String, dynamic>> _playlists = [];
  List<Map<String, dynamic>> _songs = [];
  String? _selectedPlaylistId;
  final Set<String> _selectedSongIds = {};
  bool _isUnauthorized = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  
  // Polling timer
  Timer? _pollingTimer;

  // Animation for splash
  late AnimationController _splashController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Setup splash animations
    _splashController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _splashController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
      ),
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: _splashController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
      ),
    );

    // Slide up animation for the album art
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _splashController,
        curve: const Interval(0.2, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    // Start splash animation
    _splashController.forward();

    // Check for OAuth callback (web only)
    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final uri = Uri.base;
        if (uri.queryParameters.containsKey('success')) {
          // OAuth callback successful, fetch songs
          _onReturnFromAuth();
        } else if (uri.queryParameters.containsKey('error')) {
          // OAuth error
          final error = uri.queryParameters['error'];
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Authentication failed: $error'),
              backgroundColor: Colors.red,
            ),
          );
        }
      });
    }

    // Auto-advance to next step after 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _currentStep == 0) {
        setState(() {
          _currentStep = 1;
        });
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _splashController.dispose();
    _stopPolling();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForAuth) {
      _onReturnFromAuth();
    }
  }

  Future<void> _onReturnFromAuth() async {
    setState(() {
      _waitingForAuth = false;
      _isLoading = true;
    });

    try {
      if (mounted) {
        // After auth, fetch playlists instead of songs immediately
        await _fetchPlaylists();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          // Check for 400 (Integration Required)
          if (e.toString().contains('400') || e.toString().contains('integration_required')) {
            _isUnauthorized = true;
          }
        });

        if (!_isUnauthorized) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _openExternalAuth() async {
    print('=== _openExternalAuth called ===');
    final authState = ref.read(authProvider);

    if (authState.user == null) {
      print('User not logged in, redirecting to login');
      context.push('/login?redirect=import&source=$_selectedSource');
      return;
    }

    setState(() => _waitingForAuth = true);

    String? authUrl;
    if (_selectedSource == 'spotify') {
      try {
        print('Fetching Spotify auth URL...');
        // Backend will handle redirect_uri configuration
        authUrl = await ref.read(musicActionProvider.notifier).getAuthUrl(_selectedSource);
        print('Auth URL received: $authUrl');
      } catch (e) {
        print('Error fetching auth URL: $e');
      }
    } else {
      // Apple Music Import
      try {
        print('Fetching Apple Music auth URL...');
        final userId = authState.user?.id;
        authUrl = await ref.read(musicActionProvider.notifier).getAuthUrl(_selectedSource, userId: userId);
        print('Auth URL received: $authUrl');
      } catch (e) {
        print('Error fetching auth URL: $e');
      }
    }

    if (authUrl != null) {
      final uri = Uri.parse(authUrl);
      print('Parsed URI: $uri');

      if (kIsWeb) {
        // For web, open in new tab
        print('Attempting to launch URL on web...');
        if (await canLaunchUrl(uri)) {
          print('canLaunchUrl returned true, launching...');
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          print('launchUrl completed');
          
          // Start polling for success
          _startPolling();
          
        } else {
          print('canLaunchUrl returned false!');
        }
      } else {
        // For mobile, open in external browser
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else {
          setState(() => _waitingForAuth = false);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Could not open authentication page'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } else {
      print('authUrl is null!');
      setState(() => _waitingForAuth = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to initialize authentication. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _startPolling() {
    _stopPolling();
    // Poll every 3 seconds for 3 minutes max
    int attempts = 0;
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      attempts++;
      if (!mounted || !_waitingForAuth) { 
        return;
      }

      print('Polling attempt $attempts...');
      try {
        // If getPlaylists() returns WITHOUT throwing, it means the UserIntegration
        // record exists and auth succeeded. An empty list is valid (user has no playlists).
        final playlists = await ref.read(musicActionProvider.notifier).getPlaylists(_selectedSource);
        print('Polling success! Integration confirmed. Playlists fetched: ${playlists.length}');
        _stopPolling();
        if (mounted) {
          // For Apple Music: always inject an "All Songs Library" option at the top
          final enrichedPlaylists = _enrichPlaylists(_selectedSource, playlists);
          setState(() {
            _waitingForAuth = false;
            _playlists = enrichedPlaylists;
            _currentStep = 2; // Go to playlist selection
            _isLoading = false;
            _isUnauthorized = false;
          });
        }
      } catch (e) {
        // Integration not yet ready — keep polling silently
        print('Polling attempt $attempts failed (auth not ready yet): $e');
      }
    });
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  /// Inject platform-specific virtual playlist entries.
  /// - Spotify: a "Liked Songs" option to import saved tracks
  /// - Apple Music: an "All Songs Library" option to import entire library
  List<Map<String, dynamic>> _enrichPlaylists(String platform, List<Map<String, dynamic>> playlists) {
    if (platform == 'spotify') {
      return [...playlists];
    } else if (platform == 'apple') {
      // Check if library is already in the list to avoid duplicates
      final hasLibrary = playlists.any((p) => p['id'] == 'library');
      if (hasLibrary) return playlists;

      return [
        {
          'id': 'library',
          'name': 'All Songs Library',
          'description': 'Your entire Apple Music library',
          'track_count': null, // We don't have the total count yet
          'cover_url': null,
          'owner': 'You',
        },
        ...playlists,
      ];
    }
    return playlists;
  }

  Future<void> _fetchPlaylists() async {
    setState(() {
      _isLoading = true;
      _isUnauthorized = false;
    });

    try {
      final rawPlaylists = await ref.read(musicActionProvider.notifier).getPlaylists(_selectedSource);
      final playlists = _enrichPlaylists(_selectedSource, rawPlaylists);
      
      if (mounted) {
        setState(() {
          _playlists = playlists;
          _currentStep = 2; // Go to playlist selection
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching playlists: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        
        final errorStr = e.toString().toLowerCase();
        if (errorStr.contains('429') || errorStr.contains('rate_limit') || errorStr.contains('busy')) {
           // Rate limit - Stop polling, but TREAT AS CONNECTED so they can see the Refresh button
           print("Rate limit hit - forcing connected state");
           _stopPolling(); 
           if (mounted) {
             setState(() {
               _isUnauthorized = false; 
               _isLoading = false;     
               _currentStep = 2; // FORCE STEP 2 (Playlist List)
               _playlists = _enrichPlaylists(_selectedSource, []);  // Still inject virtual entries
             });
           }
           ScaffoldMessenger.of(context).showSnackBar(
             const SnackBar(content: Text('Rate limited. Please wait 30s then click Refresh.'), backgroundColor: Colors.orange),
           );
        } else if (errorStr.contains('401') || errorStr.contains('unauthorized')) {
           // Session expired — clear state and send back to login
           ScaffoldMessenger.of(context).showSnackBar(
             const SnackBar(content: Text('Session expired. Please log in again.'), backgroundColor: Colors.orange, duration: Duration(seconds: 3)),
           );
           await Future.delayed(const Duration(milliseconds: 800));
           if (mounted) context.go('/login');
        } else if (errorStr.contains('400') || errorStr.contains('integration_required')) {
           setState(() => _isUnauthorized = true);
        } else {
           ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text('Unable to load playlists. Please try again.'), backgroundColor: Colors.red),
           );
        }
      }
    }
  }

  Future<void> _fetchSongs() async {
    final authState = ref.read(authProvider);
    if (authState.user == null) {
      context.push('/login?redirect=import&source=$_selectedSource');
      return;
    }

    setState(() {
      _isLoading = true;
      _isUnauthorized = false;
    });

    try {
      if (mounted) {
        final songs = await ref.read(musicActionProvider.notifier).getPlatformSongs(
          _selectedSource, 
          playlistId: _selectedPlaylistId
        );

        if (mounted) {
          setState(() {
            _songs = songs;
            _currentStep = 3; // Go to song selection
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('_fetchSongs error: $e');
      if (mounted) {
        bool shouldAuth = false;
        setState(() {
          _isLoading = false;
          // Check for 400 (Integration Required) or specific error codes
          // We now use 400 for integration errors to avoid conflict with app-level 401
          final errorStr = e.toString();
          if (errorStr.contains('400') || errorStr.contains('integration_required')) {
            print('Integration 400 detected, setting _isUnauthorized = true');
            _isUnauthorized = true;
            _currentStep = 1;
            shouldAuth = true;
          }
        });

        if (shouldAuth) {
           print('shouldAuth = true, calling _openExternalAuth in 100ms...');
           // Wait a bit to let the UI update (loading false) before launching
           Future.delayed(const Duration(milliseconds: 100), () {
             print('Delayed callback executing, calling _openExternalAuth...');
             _openExternalAuth();
           });
           return;
        }

        if (!_isUnauthorized) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }


  Future<void> _importSelectedSongs() async {
    if (_selectedSongIds.isEmpty) return;

    final total = _selectedSongIds.length;

    // 1. Set global import progress — LibraryScreen will watch and poll this
    ref.read(importProgressProvider.notifier).state = {
      'status': 'importing',
      'imported': 0,
      'total': total,
      'message': 'Starting import…',
    };

    // 2. Fire import (fire-and-forget — backend responds with 202 immediately)
    ref.read(musicActionProvider.notifier).importMusic(
      platform: _selectedSource,
      playlistId: _selectedPlaylistId,
      externalIds: _selectedSongIds.toList(),
    );

    // 3. Navigate to library
    if (mounted) {
      ref.invalidate(musicLibraryProvider(null));
      context.go('/library');
    }
  }

  Future<void> _handleSearch(String query) async {
    if (query.trim().isEmpty) return;
    
    // Dismiss keyboard
    _searchFocusNode.unfocus();

    setState(() => _isLoading = true);

    try {
      final results = await ref.read(musicActionProvider.notifier).searchTracks(_selectedSource, query);
      
      if (mounted) {
        setState(() {
          _songs = results;
          _currentStep = 3; // Go to song selection (was 2)
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Search error: $e");
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text("Search failed: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // --- 1. GLOBAL BACKGROUND ---
          // Only show background image for steps 0 and 1, NOT step 2 (song selection)
          if (_currentStep != 2)
            Positioned.fill(
              child: Image.asset(
                'assets/images/import_2_bg.png',
                fit: BoxFit.cover,
              ),
            ),

          // Content
          SafeArea(
            // Splash goes to edge (top: false), others respect safe area
            top: _currentStep != 0,
            child: Column(
              children: [
                // Header only for song selection (step 3) and playlist selection (step 2)
                if (_currentStep >= 2)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
                          onPressed: () => setState(() {
                            if (_currentStep == 3) {
                              _currentStep = 2; // Back to Playlist Selection
                            } else {
                              _currentStep = 1; // Back to Platform Selection
                            }
                          }),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          "Import from",
                          style: TextStyle(
                            fontFamily: 'Lugfa',
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Rounded Spotify icon with no background
                        ClipOval(
                          child: Image.asset(
                            'assets/images/import_2_spotify.png',
                            width: 28,
                            height: 28,
                            fit: BoxFit.cover,
                            color: _selectedSource == 'spotify' ? null : Colors.grey,
                            colorBlendMode: _selectedSource == 'spotify' ? null : BlendMode.saturation,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Rounded Apple Music icon with no background
                        ClipOval(
                          child: Image.asset(
                            'assets/images/import_2_apple.png',
                            width: 28,
                            height: 28,
                            fit: BoxFit.cover,
                            color: _selectedSource == 'apple' ? null : Colors.grey,
                            colorBlendMode: _selectedSource == 'apple' ? null : BlendMode.saturation,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: _currentStep == 0
                        ? _buildSplashStep() // Step 0: Splash
                        : _currentStep == 1
                        ? _buildSourceSelectionStep() // Step 1: Platform Selection
                        : _currentStep == 2
                        ? _buildPlaylistSelectionStep() // Step 2: Playlist Selection
                        : _buildSongSelectionStep(), // Step 3: Song Selection
                  ),
                ],
              ),
            ),

          // Loading Overlay
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.7),
              child: const Center(
                child: CircularProgressIndicator(color: Color(0xFF9FFB9F)),
              ),
            ),

          // Waiting for Auth Overlay
          if (_waitingForAuth)
            Container(
              color: Colors.black.withOpacity(0.9),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        _selectedSource == 'spotify'
                            ? 'assets/images/import_2_spotify.png'
                            : 'assets/images/import_2_apple.png',
                        width: 80,
                        height: 80,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        "Waiting for ${_selectedSource == 'spotify' ? 'Spotify' : 'Apple Music'}...",
                        style: const TextStyle(
                          fontFamily: 'Lugfa',
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "We're checking your connection status.\nIf the window didn't close, you can close it and click below.",
                        style: TextStyle(
                          fontFamily: 'Lugfa',
                          color: Colors.grey[400],
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      const CircularProgressIndicator(color: Color(0xFF9FFB9F)),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: 200,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            if (_pollingTimer != null && _pollingTimer!.isActive) {
                               ScaffoldMessenger.of(context).showSnackBar(
                                 const SnackBar(content: Text('Still verifying connection...')),
                               );
                            } else {
                               _onReturnFromAuth();
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF9FFB9F),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                          ),
                          child: const Text(
                            "Refresh Status",
                            style: TextStyle(
                              fontFamily: 'Lugfa',
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () => setState(() {
                          _waitingForAuth = false;
                          _stopPolling();
                        }),
                        child: Text(
                          "Cancel",
                          style: TextStyle(
                            fontFamily: 'Lugfa',
                            color: Colors.grey[400],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ✅ STEP 0: Splash Screen
  Widget _buildSplashStep() {
    return Stack(
      children: [
        // 1. Transparent Container
        Container(color: Colors.transparent),

        // 2. Content
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(flex: 1),

              // "Import Music" Text
              AnimatedBuilder(
                animation: _splashController,
                builder: (context, child) {
                  return Opacity(
                    opacity: _fadeAnimation.value,
                    child: Transform.scale(
                      scale: _scaleAnimation.value,
                      child: child,
                    ),
                  );
                },
                child: const Text(
                  "Import Music",
                  style: TextStyle(
                    fontFamily: 'Lugfa',
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),

              const SizedBox(height: 40),

              // Icons Row
              AnimatedBuilder(
                animation: _splashController,
                builder: (context, child) {
                  return Opacity(
                    opacity: _fadeAnimation.value,
                    child: Transform.scale(
                      scale: _scaleAnimation.value,
                      child: child,
                    ),
                  );
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 90,
                      height: 90,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 20,
                            offset: Offset(0, 5),
                          )
                        ],
                      ),
                      child: Image.asset(
                        'assets/images/spotify_logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 40),
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 20,
                            offset: Offset(0, 5),
                          )
                        ],
                      ),
                      child: Image.asset(
                        'assets/images/apple_music_logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 50),

              // Middle Album Art Stack
              Expanded(
                flex: 2,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Image.asset(
                      'assets/images/import_1_albumart.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),

              const Spacer(flex: 1),
            ],
          ),
        ),
      ],
    );
  }

  // Import confirmation dialog
  Future<void> _showImportConfirmDialog(BuildContext context) async {
    final platformName = _selectedSource == 'spotify' ? 'Spotify' : 'Apple Music';
    final platformImage = _selectedSource == 'spotify'
        ? 'assets/images/import_2_spotify.png'
        : 'assets/images/import_2_apple.png';
    final songCount = _selectedSongIds.length;

    return showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                child: Center(
                  child: Image.asset(
                    platformImage,
                    width: 36,
                    height: 36,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Import $songCount songs?",
                style: const TextStyle(
                  fontFamily: 'Lugfa',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                "Import $songCount selected songs from $platformName to your library.",
                style: TextStyle(
                  fontFamily: 'Lugfa',
                  fontSize: 14,
                  color: Colors.grey[400],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48.31, // HEIGHT ADJUSTED
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          // Matching gradient for the dialog button as well
                          gradient: const LinearGradient(
                            colors: [Color(0xFF9BF6AB), Color(0xFF96DFE2)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _importSelectedSongs();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text(
                            "Import",
                            style: TextStyle(
                              fontFamily: 'Lugfa',
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48.31, // HEIGHT ADJUSTED
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF3A3A3C),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text(
                          "Cancel",
                          style: TextStyle(
                            fontFamily: 'Lugfa',
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  // STEP 1: Source Selection
  Widget _buildSourceSelectionStep() {
    return Stack(
      children: [
        Positioned.fill(
          child: Column(
            children: [
              const Spacer(flex: 1),

              // Platform Logos
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildPlatformIcon(
                    'assets/images/import_2_spotify.png',
                    'spotify',
                    isRounded: true,
                  ),
                  const SizedBox(width: 30),
                  _buildPlatformIcon(
                    'assets/images/import_2_apple.png',
                    'apple',
                    isRounded: false,
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // Album Art for Step 1
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Image.asset(
                  'assets/images/album_art_group_rounded.png',
                  width: double.infinity,
                  fit: BoxFit.fitWidth,
                ),
              ),

              const Spacer(flex: 2),
            ],
          ),
        ),

        // Bottom Sheet Overlay
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withOpacity(0.7),
                  Colors.black.withOpacity(0.95),
                  Colors.black,
                ],
                stops: const [0.0, 0.3, 0.6, 1.0],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Import Your Music",
                  style: TextStyle(
                    fontFamily: 'Lugfa',
                    fontSize: 28,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _isUnauthorized
                      ? "Your account is not connected.\nPlease login to continue."
                      : "Upload your favorite tracks and\nplaylists in seconds",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Lugfa',
                    fontSize: 14,
                    color: _isUnauthorized ? Colors.redAccent : Colors.grey[400],
                    fontWeight: _isUnauthorized ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 28),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 50,
                      width: 160,
                      child: ElevatedButton(
                        onPressed: _isUnauthorized ? _openExternalAuth : _fetchPlaylists,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isUnauthorized ? const Color(0xFFFC3C44) : Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                        ),
                        child: Text(
                          _isUnauthorized ? "AUTHORIZE" : "NEXT",
                          style: TextStyle(
                            fontFamily: 'Lugfa',
                            color: _isUnauthorized ? Colors.white : Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: const Color(0xFF9FFB9F),
                      child: IconButton(
                        icon: const Icon(Icons.arrow_forward, color: Colors.black),
                        onPressed: _isUnauthorized ? _openExternalAuth : _fetchPlaylists,
                      ),
                    )
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // STEP 2: Song Selection
  Widget _buildSongSelectionStep() {
    bool allSelected = _selectedSongIds.length == _songs.length && _songs.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            // UPDATED SEARCH FIELD
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onSubmitted: _handleSearch,
              textInputAction: TextInputAction.search,
              style: const TextStyle(
                fontFamily: 'Lugfa',
                color: Colors.white,
              ),
              decoration: InputDecoration(
                hintText: "Search your library",
                hintStyle: TextStyle(
                  fontFamily: 'Lugfa',
                  color: Colors.grey[600],
                  fontSize: 14,
                ),
                filled: true,
                fillColor: const Color(0xFF1C1C1E),
                // Icon moved to right side (Suffix) with requested color
                suffixIcon: Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: IconButton(
                    icon: const Icon(Icons.search, color: Color(0xFF96DFE2), size: 24),
                    onPressed: () => _handleSearch(_searchController.text),
                  ),
                ),
                // Specific radius requested: 31.08
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(31.08),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(31.08),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(31.08),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          if (allSelected) {
                            _selectedSongIds.clear();
                          } else {
                            _selectedSongIds.addAll(_songs.map((s) => s['id'] as String));
                          }
                        });
                      },
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(6),
                          color: allSelected ? const Color(0xFF9FFB9F) : Colors.transparent,
                        ),
                        child: allSelected
                            ? const Icon(Icons.check, size: 16, color: Colors.black)
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      "Select All",
                      style: TextStyle(
                        fontFamily: 'Lugfa',
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.grey),
                    onPressed: _fetchSongs,
                  ),
              ],
            ),
          ),

          Expanded(
            child: _songs.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.music_note_outlined, color: Colors.grey, size: 64),
                  const SizedBox(height: 16),
                  Text(
                    "No songs found on $_selectedSource",
                    style: const TextStyle(
                      fontFamily: 'Lugfa',
                      color: Colors.grey,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _fetchSongs,
                    child: const Text(
                      "Retry",
                      style: TextStyle(
                        fontFamily: 'Lugfa',
                        color: Color(0xFF9FFB9F),
                      ),
                    ),
                  )
                ],
              ),
            )
                : ListView.separated(
              padding: const EdgeInsets.only(top: 10, bottom: 120),
              itemCount: _songs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final song = _songs[index];
                final id = song['id']?.toString() ?? 'unknown_$index';
                final isSelected = _selectedSongIds.contains(id);

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (isSelected) {
                        _selectedSongIds.remove(id);
                      } else {
                        _selectedSongIds.add(id);
                      }
                    });
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: const Color(0xFF1C1C1E),
                          image: song['cover_url'] != null
                              ? DecorationImage(
                            image: CachedNetworkImageProvider(song['cover_url'], headers: ApiConfig.getHeaders(song['cover_url'])),
                            fit: BoxFit.cover,
                          )
                              : null,
                        ),
                        child: song['cover_url'] == null
                            ? const Icon(Icons.music_note, color: Colors.grey)
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song['title'] ?? 'Unknown Title',
                              style: const TextStyle(
                                fontFamily: 'Lugfa',
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              song['artist'] ?? 'Unknown Artist',
                              style: const TextStyle(
                                fontFamily: 'Lugfa',
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: isSelected ? const Color(0xFF9FFB9F) : Colors.grey[700]!,
                            width: isSelected ? 0 : 2,
                          ),
                          borderRadius: BorderRadius.circular(6),
                          color: isSelected ? const Color(0xFF9FFB9F) : Colors.transparent,
                        ),
                        child: isSelected
                            ? const Icon(Icons.check, size: 16, color: Colors.black)
                            : null,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48.31, // HEIGHT ADJUSTED TO 48.31
                    // IMPORT BUTTON WITH GRADIENT
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        // Apply gradient only if enabled
                        gradient: _selectedSongIds.isNotEmpty
                            ? const LinearGradient(
                          colors: [Color(0xFF9BF6AB), Color(0xFF96DFE2)],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        )
                            : null,
                        color: _selectedSongIds.isEmpty ? Colors.grey[700] : null,
                      ),
                      child: ElevatedButton(
                        onPressed: _selectedSongIds.isEmpty
                            ? null
                            : () => _showImportConfirmDialog(context),
                        style: ElevatedButton.styleFrom(
                          // Transparent background so Container gradient shows
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: EdgeInsets.zero,
                        ),
                        child: Text(
                          _selectedSongIds.isEmpty
                              ? "Select songs"
                              : "Import (${_selectedSongIds.length})",
                          style: TextStyle(
                            fontFamily: 'Lugfa',
                            color: _selectedSongIds.isEmpty ? Colors.grey[400] : Colors.black,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 48.31,
                  width: 102.27,// HEIGHT ADJUSTED TO 48.31
                  child: ElevatedButton(
                    onPressed: () => context.go('/home'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF333333),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text(
                      "Skip",
                      style: TextStyle(
                        fontFamily: 'Lugfa',
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Platform Icon Helper
  Widget _buildPlatformIcon(String imagePath, String source, {required bool isRounded}) {
    final isSelected = _selectedSource == source;

    final double iconRadius = isRounded ? 27.0 : 8.0;
    final double borderRadius = isRounded ? 30.0 : 11.0;

    return GestureDetector(
      onTap: () => setState(() => _selectedSource = source),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        width: 60,
        height: 60,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          border: isSelected
              ? Border.all(
            color: Colors.white,
            width: 3,
          )
              : null,
          boxShadow: isSelected
              ? [
            BoxShadow(
              color: Colors.white.withOpacity(0.3),
              blurRadius: 15,
              spreadRadius: 1,
            ),
          ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(iconRadius),
          child: Image.asset(
            imagePath,
            width: 54,
            height: 54,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
  // STEP 2: Playlist Selection
  Widget _buildPlaylistSelectionStep() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Select a Playlist",
                style: const TextStyle(
                  fontFamily: 'Lugfa',
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white),
                onPressed: _fetchPlaylists,
                tooltip: "Reload Playlists",
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
            children: [
              // Default "Liked Songs" / Library option
              // Default "Liked Songs" / Library option for Spotify
              if (_selectedSource == 'spotify')
                _buildPlaylistTile(
                  id: 'library',
                  name: 'Liked Songs',
                  description: 'Your saved tracks',
                  count: null, 
                  imageUrl: null,
                  isLibrary: true,
                ),
              const SizedBox(height: 16),
              
              if (_playlists.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Center(
                    child: Text(
                      "No playlists found",
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                )
              else
                ..._playlists.map((playlist) {
                  // Apple Music might return track count in different fields
                  final resolvedCount = playlist['track_count'] ?? 
                                      playlist['song_count'] ?? 
                                      playlist['trackCount'] ?? 
                                      playlist['itemCount'];
                  
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: _buildPlaylistTile(
                      id: playlist['id'],
                      name: playlist['name'] ?? 'Untitled',
                      description: playlist['description'],
                      count: resolvedCount is int ? resolvedCount : (int.tryParse(resolvedCount?.toString() ?? '')),
                      imageUrl: playlist['cover_url'],
                      isLibrary: playlist['id'] == 'library',
                    ),
                  );
                }).toList(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlaylistTile({
    required String id,
    required String name,
    String? description,
    int? count,
    String? imageUrl,
    bool isLibrary = false,
  }) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPlaylistId = id == 'library' ? null : id; // null for library means default
        });
        _fetchSongs();
      },
      child: Container(
        height: 80,
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Cover Image
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: isLibrary ? const Color(0xFF9FFB9F) : Colors.grey[800],
                image: imageUrl != null
                    ? DecorationImage(
                        image: CachedNetworkImageProvider(imageUrl, headers: ApiConfig.getHeaders(imageUrl)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: imageUrl == null
                  ? Icon(
                      isLibrary ? Icons.favorite : Icons.music_note, 
                      color: isLibrary ? Colors.black : Colors.grey,
                    )
                  : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontFamily: 'Lugfa',
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (count != null || description != null)
                    Text(
                      count != null ? "$count songs" : description ?? "",
                      style: TextStyle(
                        fontFamily: 'Lugfa',
                        color: Colors.grey[400],
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 16),
          ],
        ),
      ),
    );
  }
}