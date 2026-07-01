// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Platform-aware YouTube service that resolves Video IDs for streaming.
/// This service handles persistent caching to minimize network requests.
class YouTubeService {
  YouTubeService._();
  static final YouTubeService instance = YouTubeService._();

  final YoutubeExplode _yt = YoutubeExplode();
  final http.Client _httpClient = http.Client();
  SharedPreferences? _prefs;

  // In-memory cache: songDbId (int) → YouTube videoId
  final Map<int, String> _videoIdCache = {};

  static const _cacheKeyPrefix = 'yt_vid_';

  // Multiple Piped/Invidious API instances – used as search fallbacks
  static const _searchInstances = [
    'https://pipedapi.lunar.icu',
    'https://pipedapi.astre.me',
    'https://pipedapi.drgns.space',
    'https://pipedapi.adminforge.de',
    'https://pipedapi.qdi.fi',
    'https://pipedapi.syncit.me',
    'https://pipedapi.moomoo.me',
    'https://pipedapi.kavin.rocks',
    'https://pipedapi.tokhmi.xyz',
    'https://api.piped.projectsegfau.lt',
    'https://inv.tux.rs',
    'https://invidious.sethforprivacy.com',
    'https://invidious.snopyta.org',
    'https://yt.artemislena.eu',
    'https://invidious.flokinet.to',
    'https://invidious.privacydev.net',
    'https://invidious.lunar.icu',
    'https://iv.melmac.space',
    'https://invidious.esmailelbob.xyz',
  ];

  // CORS proxies for Web fallback
  static const _corsProxies = [
    'https://corsproxy.io/?',
    'https://api.allorigins.win/raw?url=',
    'https://api.codetabs.com/v1/proxy?quest=',
  ];

  // ─────────────────────────────────────────────────────────────────────────
  // INITIALIZATION
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PUBLIC API
  // ─────────────────────────────────────────────────────────────────────────

  /// Resolves the most likely YouTube Video ID for a given song.
  Future<String?> resolveForSong({
    required int songDbId,
    required String title,
    required String artist,
  }) async {
    // 1. Check in-memory cache
    if (_videoIdCache.containsKey(songDbId)) {
      return _videoIdCache[songDbId];
    }

    // 2. Check persistent cache (SharedPreferences)
    final cachedId = _prefs?.getString('$_cacheKeyPrefix$songDbId');
    if (cachedId != null) {
      _videoIdCache[songDbId] = cachedId;
      return cachedId;
    }

    // 3. Resolve via network
    final videoId = await _searchVideoId(title: title, artist: artist);
    
    if (videoId != null) {
      _videoIdCache[songDbId] = videoId;
      _prefs?.setString('$_cacheKeyPrefix$songDbId', videoId);
    }
    
    return videoId;
  }

  void clearCache() {
    _videoIdCache.clear();
    _prefs?.clear();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // SEARCH LOGIC
  // ─────────────────────────────────────────────────────────────────────────

  Future<String?> _searchVideoId({
    required String title,
    required String artist,
  }) async {
    // Clean title: remove parentheses and extra text for better search matching
    final cleanTitle = title
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll(RegExp(r'\[.*?\]'), '')
        .trim();

    final query = '$cleanTitle $artist official audio';

    // Strategy 1: YoutubeExplode (Mobile only, as it doesn't support CORS on web)
    if (!kIsWeb) {
      try {
        debugPrint('[YT-Search] Trying youtube_explode for: $query');
        final results = await _yt.search.search(query);
        if (results.isNotEmpty) {
          final videoId = results.first.id.value;
          debugPrint('[YT-Search] Found via youtube_explode: $videoId');
          return videoId;
        }
      } catch (e) {
        debugPrint('[YT-Search] youtube_explode error: $e');
      }
    }

    // Strategy 2: Parallel Piped/Invidious instances
    debugPrint('[YT-Search] Trying parallel API search for: $query');
    final instances = List<String>.from(_searchInstances)..shuffle();
    final candidates = instances.take(kIsWeb ? 6 : 4).toList();
    
    final apiResults = await Future.wait(candidates.asMap().entries.map((entry) async {
      final idx = entry.key;
      final base = entry.value;
      final proxy = kIsWeb ? _corsProxies[idx % _corsProxies.length] : '';
      
      try {
        final isPiped = base.contains('piped');
        final urlString = isPiped 
            ? '$base/search?q=${Uri.encodeComponent(query)}&filter=videos'
            : '$base/api/v1/search?q=${Uri.encodeComponent(query)}&type=video';
            
        final finalUrl = kIsWeb 
            ? Uri.parse('$proxy${Uri.encodeComponent(urlString)}')
            : Uri.parse(urlString);

        final response = await _httpClient
            .get(finalUrl, headers: {
              'Accept': 'application/json',
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
            })
            .timeout(const Duration(seconds: 7));

        if (response.statusCode == 200) {
          final body = response.body.trim();
          if (body.isEmpty || body.startsWith('<!DOCTYPE') || body.startsWith('<html')) return null;

          final dynamic data = json.decode(body);
          if (isPiped) {
            final items = (data as Map<String, dynamic>)['items'] as List<dynamic>?;
            if (items != null && items.isNotEmpty) {
              for (final item in items) {
                if (item['type'] == 'stream') {
                  return _extractVideoId(item['url'] as String? ?? '');
                }
              }
            }
          } else {
            final items = data as List<dynamic>;
            if (items.isNotEmpty) return items.first['videoId'] as String?;
          }
        }
      } catch (_) {}
      return null;
    }));

    final apiId = apiResults.firstWhere((id) => id != null, orElse: () => null);
    if (apiId != null) {
      debugPrint('[YT-Search] Found via API: $apiId');
      return apiId;
    }

    // Strategy 3: Direct YouTube scraping (Fallback)
    debugPrint('[YT-Search] API search failed, trying direct scraping fallback...');
    final proxies = kIsWeb ? _corsProxies : [''];
    
    for (final proxy in proxies) {
      try {
        final url = 'https://www.youtube.com/results?search_query=${Uri.encodeComponent(query)}&sp=EgIQAQ%3D%3D';
        final finalUrl = kIsWeb 
            ? Uri.parse('$proxy${Uri.encodeComponent(url)}')
            : Uri.parse(url);

        final response = await _httpClient.get(finalUrl, headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        }).timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final regExp = RegExp(r'"videoId":"([^"]+)"');
          final match = regExp.firstMatch(response.body);
          if (match != null) {
            final videoId = match.group(1);
            debugPrint('[YT-Search] Found via scraping: $videoId');
            return videoId;
          }
        }
      } catch (_) {}
    }

    debugPrint('[YT-Search] All search strategies failed for "$title"');
    return null;
  }

  String? _extractVideoId(String url) {
    if (url.isEmpty) return null;
    if (url.contains('v=')) {
      return Uri.parse('https://youtube.com$url').queryParameters['v'];
    }
    final parts = url.split('/');
    return parts.isNotEmpty ? parts.last : null;
  }

  void dispose() {
    _yt.close();
    _httpClient.close();
  }
}
