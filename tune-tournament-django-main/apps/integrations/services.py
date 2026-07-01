from apps.music.models import Song, UserSongLibrary
from django.db import transaction
from django.conf import settings
import requests
from typing import List, Dict, Any, Optional
from apps.integrations.models import UserIntegration
from django.utils import timezone
from datetime import timedelta
import base64
import os
from django.core.files.base import ContentFile

class BaseMusicService:
    """
    Base class for music platform services
    """
    
    def import_songs(self, user, external_ids, playlist_id=None, on_progress=None):
        raise NotImplementedError("Subclasses must implement import_songs")

    def search_song(self, title: str, artist: str) -> Optional[Dict[str, Any]]:
        """
        Search for a song on the platform (best match)
        """
        raise NotImplementedError("Subclasses must implement search_song")

    def search_tracks(self, query: str, limit: int = 20) -> List[Dict[str, Any]]:
        """
        Search for tracks on the platform (list of results)
        """
        raise NotImplementedError("Subclasses must implement search_tracks")

    def create_playlist(self, user, song_ids: List[int], 
                       playlist_name: str = "Tunetornament Export",
                       playlist_description: str = "") -> Dict[str, Any]:
        """
        Create a playlist on the platform
        Returns: Dict with playlist_id and playlist_url
        """
        raise NotImplementedError("Subclasses must implement create_playlist")

    def get_playlists(self, user) -> List[Dict[str, Any]]:
        """
        Get user's playlists from the platform
        """
        raise NotImplementedError("Subclasses must implement get_playlists")

    def get_library_songs(self, user, limit: Optional[int] = None) -> List[Dict[str, Any]]:
        """
        Get user's library songs from the platform
        Args:
            user: User object
            limit: Maximum number of songs to fetch. None = fetch all available
        """
        raise NotImplementedError("Subclasses must implement get_library_songs")

    def get_alternatives(self, song_title: str, artist: str) -> List[Dict[str, Any]]:
        """
        Return suggested alternatives (similar songs) if a song is unavailable.
        """
        return [
            {
                "title": f"{song_title} (Remix)",
                "artist": artist,
                "album": "",
                "external_id": "mock_id_1",
                "platform": self.__class__.__name__.replace('Service', '').lower(),
                "match_score": 0.8,
                "reason": "High similarity in title and artist metadata"
            },
            {
                "title": f"{song_title} (Live)",
                "artist": artist,
                "album": "",
                "external_id": "mock_id_2",
                "platform": self.__class__.__name__.replace('Service', '').lower(),
                "match_score": 0.75,
                "reason": "Same song, different version"
            },
            {
                "title": f"Popular Song by {artist}",
                "artist": artist,
                "album": "",
                "external_id": "mock_id_3",
                "platform": self.__class__.__name__.replace('Service', '').lower(),
                "match_score": 0.6,
                "reason": "Same artist, popular alternative"
            }
        ]
    
    def get_access_token(self, user=None) -> Optional[str]:
        """
        Get access token for API authentication
        Should be implemented by subclasses
        """
        raise NotImplementedError("Subclasses must implement get_access_token")
    
    def get_auth_url(self) -> Optional[str]:
        """
        Get authorization URL for OAuth flow
        Should be implemented by subclasses
        """
    def _get_itunes_preview(self, title, artist):
        """
        Fallback: Search iTunes for a 30s preview if the platform doesn't provide one.
        """
        try:
            import urllib.parse
            query = f"{title} {artist}"
            encoded = urllib.parse.quote(query)
            # Limit to 1 result, media=music
            url = f"https://itunes.apple.com/search?term={encoded}&media=music&limit=1"
            
            response = requests.get(url, timeout=3) # Fast timeout
            if response.status_code == 200:
                data = response.json()
                if data['resultCount'] > 0:
                    return data['results'][0].get('previewUrl')
        except Exception as e:
            print(f"iTunes Fallback Error for {title}: {e}")
        return None


class SpotifyService(BaseMusicService):
    """
    Service for Spotify API integration
    """
    
    def get_access_token(self, user=None) -> Optional[str]:
        """
        Get Spotify access token.
        If user is provided, attempts to get User Token from UserIntegration.
        Otherwise (or if failed), returns Client Credentials token.
        """
        # Try to get User Token first if user is provided
        if user and user.is_authenticated:
            try:
                integration = UserIntegration.objects.get(user=user, platform='spotify')
                
                # Check expiry
                if integration.expires_at and integration.expires_at <= timezone.now() + timedelta(minutes=5):
                     # Refresh Token
                     self._refresh_user_token(integration)
                     
                return integration.access_token
            except UserIntegration.DoesNotExist:
                pass
            except Exception as e:
                print(f"Error getting user token: {e}")

        # Fallback to Client Credentials
        dev_token = getattr(settings, 'SPOTIFY_DEVELOPER_TOKEN', None)
        if dev_token:
            return dev_token
            
        client_id = getattr(settings, 'SPOTIFY_CLIENT_ID', None)
        client_secret = getattr(settings, 'SPOTIFY_CLIENT_SECRET', None)
        
        if not client_id or not client_secret or client_id == 'your-spotify-id':
            return None
        
        try:
            auth_url = "https://accounts.spotify.com/api/token"
            auth_data = {
                "grant_type": "client_credentials"
            }
            response = requests.post(
                auth_url, 
                data=auth_data, 
                auth=(client_id, client_secret),
                timeout=10
            )
            if response.status_code == 200:
                return response.json().get('access_token')
        except Exception as e:
            print(f"Spotify Auth Error: {e}")
            
        return None

    def get_auth_url(self, state: Optional[str] = None) -> Optional[str]:
        """
        Get Spotify authorization URL for OAuth flow
        """
        import urllib.parse
        base_url = "https://accounts.spotify.com/authorize"
        # Update to ngrok URL for mobile access
        redirect_uri = "https://tune-tournament-django-owr0.onrender.com/api/integrations/spotify/callback/"
        scope = "user-library-read playlist-read-private playlist-read-collaborative user-read-email playlist-modify-public playlist-modify-private user-top-read"
        
        params = {
            "client_id": getattr(settings, 'SPOTIFY_CLIENT_ID', ''),
            "response_type": "code",
            "redirect_uri": redirect_uri,
            "scope": scope,
            "show_dialog": "true" 
        }
        if state:
            params["state"] = state
            
        return f"{base_url}?{urllib.parse.urlencode(params)}"

    def _refresh_user_token(self, integration):
        try:
            url = "https://accounts.spotify.com/api/token"
            data = {
                "grant_type": "refresh_token",
                "refresh_token": integration.refresh_token,
                "client_id": settings.SPOTIFY_CLIENT_ID,
                "client_secret": settings.SPOTIFY_CLIENT_SECRET,
            }
            response = requests.post(url, data=data)
            if response.status_code == 200:
                tokens = response.json()
                integration.access_token = tokens.get('access_token')
                expires_in = tokens.get('expires_in', 3600)
                integration.expires_at = timezone.now() + timedelta(seconds=expires_in)
                # Refresh token might be rotated
                if 'refresh_token' in tokens:
                    integration.refresh_token = tokens['refresh_token']
                integration.save()
            else:
                print(f"Failed to refresh Spotify token: {response.text}")
        except Exception as e:
            print(f"Error refreshing Spotify token: {e}")

    def _handle_spotify_response(self, response, context=""):
        """
        Helper to handle Spotify API errors, specifically identifying the 'Premium Required for Owner' restriction.
        """
        if response.status_code == 200 or response.status_code == 201:
            return response.json()
            
        if response.status_code == 429:
            print(f"DEBUG: Spotify Rate Limit Hit (429) in {context}")
            raise Exception("Service is busy (Rate Limit). Please wait 30 seconds.")
            
        if response.status_code in [401, 403]:
            error_body = response.text
            print(f"Spotify API Error {response.status_code} in {context}: {error_body}")
            
            if "premium subscription required for the owner of the app" in error_body.lower():
                raise Exception("Spotify Developer Restriction: The owner of this Spotify App must have an active Premium subscription (Enforced as of Feb 2026). Check your Developer Dashboard.")
            
            raise Exception(f"Spotify Authentication Error: {response.status_code}")
            
        print(f"Spotify API Error in {context}: {response.status_code} - {response.text}")
        raise Exception(f"Spotify API Error: {response.status_code}")

    def create_spotify_playlist(self, user, name: str, description: str = "", public: bool = False):
        """
        Create a new playlist on user's Spotify account
        """
        token = self.get_access_token(user)
        if not token: return None
        
        try:
            # 1. Get user ID
            me_resp = requests.get("https://api.spotify.com/v1/me", headers={"Authorization": f"Bearer {token}"})
            if me_resp.status_code != 200: return None
            user_spotify_id = me_resp.json().get('id')
            
            # 2. Create playlist
            url = f"https://api.spotify.com/v1/users/{user_spotify_id}/playlists"
            data = {"name": name, "description": description, "public": public}
            response = requests.post(url, headers={"Authorization": f"Bearer {token}"}, json=data)
            if response.status_code in [200, 201]:
                return response.json()
            else:
                print(f"DEBUG: Spotify Create Playlist Failed: {response.status_code} - {response.text}")
        except Exception as e:
            print(f"DEBUG: Spotify Create Playlist Error: {e}")
        return None
    
    def import_songs(self, user, external_ids: List[str], playlist_id: Optional[Any] = None, on_progress=None):
        """
        Import real tracks from Spotify catalog
        """
        import logging
        logger = logging.getLogger(__name__)
        log_file = os.path.join(settings.BASE_DIR, "spotify_import.log")
        with open(log_file, "a") as f:
            f.write(f"\n[{timezone.now()}] START IMPORT: User {user.id}, IDs count: {len(external_ids)}, Playlist: {playlist_id}\n")
            f.write(f"IDs sample: {external_ids[:5]}\n")

        token = self.get_access_token(user)
        if not token:
            with open(log_file, "a") as f: f.write("ERROR: No access token\n")  # noqa
            return []
            
        imported_songs = []
        
        # Determine if playlist_id is a local PK or a Spotify ID
        local_playlist = None
        if playlist_id:
            from apps.playlists.models import Playlist
            try:
                # 1. Try treating as local PK
                if isinstance(playlist_id, int) or (isinstance(playlist_id, str) and playlist_id.isdigit()):
                    local_playlist = Playlist.objects.get(id=playlist_id, user=user)
                    print(f"DEBUG: Associated with local playlist: {local_playlist.name}")
                else:
                    # 2. Treat as Spotify ID - Create a local playlist automatically
                    print(f"DEBUG: playlist_id {playlist_id} looks like a Spotify ID. Creating local playlist...")
                    
                    # Fetch Spotify playlist metadata for the name
                    meta_url = f"https://api.spotify.com/v1/playlists/{playlist_id}"
                    meta_resp = requests.get(meta_url, headers={"Authorization": f"Bearer {token}"})
                    playlist_name = "Imported Spotify Playlist"
                    if meta_resp.status_code == 200:
                        playlist_name = meta_resp.json().get('name', playlist_name)
                    
                    # FIX: Match by Spotify ID in description to prevent name-collision merging
                    local_playlist, created = Playlist.objects.get_or_create(
                        user=user,
                        name=playlist_name,
                        defaults={'description': f'Imported from Spotify (spotify_id:{playlist_id})'}
                    )
                    # If found by name but a different Spotify playlist, create a new one
                    if not created and f'spotify_id:{playlist_id}' not in (local_playlist.description or ''):
                        local_playlist = Playlist.objects.create(
                            user=user,
                            name=playlist_name,
                            description=f'Imported from Spotify (spotify_id:{playlist_id})'
                        )
                        created = True
                    if created:
                        print(f"DEBUG: Created new local playlist: {playlist_name}")
                    else:
                        print(f"DEBUG: Using existing local playlist: {playlist_name}")

            except Exception as e:
                print(f"DEBUG: Could not associate/create playlist for {playlist_id}: {e}")

        # Spotify API allows max 50 IDs per request
        batch_size = 50
        for i in range(0, len(external_ids), batch_size):
            batch_ids = external_ids[i:i + batch_size]
            ids_str = ",".join(batch_ids)
            url = f"https://api.spotify.com/v1/tracks"
            headers = {"Authorization": f"Bearer {token}"}
            
            try:
                print(f"DEBUG: Fetching Spotify tracks for batch. IDs: {ids_str[:50]}...")
                response = requests.get(url, headers=headers, params={"ids": ids_str})
                with open(log_file, "a") as f: f.write(f"Batch response: {response.status_code}\n")
                
                if response.status_code == 200:
                    tracks = response.json().get('tracks', [])
                    with open(log_file, "a") as f: f.write(f"Tracks returned: {len(tracks)}\n")
                    imported_songs.extend(self._process_spotify_tracks(tracks, user, local_playlist))
                elif response.status_code == 403:
                    error_body = response.text
                    if "premium subscription required for the owner of the app" in error_body.lower():
                        raise Exception("Spotify Developer Restriction: The owner of this Spotify App must have an active Premium subscription (Enforced as of Feb 2026).")
                        
                    print("DEBUG: 403 Forbidden detected for batch. Falling back to singular track fetching...")
                    with open(log_file, "a") as f: f.write("DEBUG: 403 Forbidden for batch. Falling back to singular.\n")
                    
                    # Fallback: Fetch each track individually as batch is forbidden
                    singular_tracks = []
                    for track_id in batch_ids:
                        try:
                            singular_url = f"https://api.spotify.com/v1/tracks/{track_id}"
                            s_resp = requests.get(singular_url, headers=headers)
                            if s_resp.status_code == 200:
                                singular_tracks.append(s_resp.json())
                            elif s_resp.status_code == 403 and "premium subscription required" in s_resp.text.lower():
                                raise Exception("Spotify Developer Restriction: The owner of this Spotify App must have an active Premium subscription.")
                            else:
                                print(f"DEBUG: Singular fetch failed for {track_id}: {s_resp.status_code}")
                        except Exception as s_e:
                            print(f"DEBUG: Error fetching singular track {track_id}: {s_e}")
                            if "Developer Restriction" in str(s_e): raise s_e
                    
                    if singular_tracks:
                        imported_songs.extend(self._process_spotify_tracks(singular_tracks, user, local_playlist))
                else:
                    print(f"Spotify API Error in import_songs (status {response.status_code}): {response.text}")
            except Exception as e:
                print(f"Spotify Import Error in batch {i}: {e}")
            
            if on_progress:
                on_progress(min(i + batch_size, len(external_ids)))
            
        return imported_songs
        


    def _process_spotify_tracks(self, tracks, user, local_playlist=None):
        """
        Helper to save Spotify tracks to DB and associate with user/playlist.
        """
        log_file = os.path.join(settings.BASE_DIR, "spotify_import.log")
        results = []
        import time
        start_time = time.time()
        
        for i, track in enumerate(tracks):
            if not track:
                with open(log_file, "a") as f: f.write("Track is NULL in response\n")
                continue
            
            # Time Safety: If we are close to timeout (e.g. > 50s), stop trying fallbacks
            # Standard browser/server timeout is often 60s
            skip_fallback = (time.time() - start_time) > 50
            
            ext_id = track.get('id')
            with open(log_file, "a") as f: f.write(f"Processing Track: {ext_id}\n")
            album = track.get('album', {})
            images = album.get('images', [])
            cover_url = images[0].get('url') if images else None
            # Standardize preview_url access
            preview_url = track.get('preview_url') or track.get('audio_url')
            
            # FALLBACK: If Spotify has no preview, try iTunes (if time permits)
            if not preview_url and not skip_fallback:
                with open(log_file, "a") as f: f.write(f"No Spotify preview for '{track.get('name')}'. Trying iTunes...\n")
                preview_url = self._get_itunes_preview(track.get('name'), track.get('artists', [{}])[0].get('name'))
                if preview_url:
                     with open(log_file, "a") as f: f.write(f"iTunes Fallback Success: {preview_url}\n")
            elif not preview_url and skip_fallback:
                 with open(log_file, "a") as f: f.write(f"Skipping iTunes fallback for '{track.get('name')}' due to timeout risk.\n")
            
            try:
                with transaction.atomic():
                    # print(f"DEBUG: Attempting DB save for Spotify track {ext_id}: {track.get('name')}")
                    
                    # Core song data
                    defaults = {
                        'title': track.get('name') or "Unknown Track",
                        'artist': track.get('artists', [{}])[0].get('name') or "Unknown Artist",
                        'album': album.get('name') or "Unknown Album",
                        'duration_ms': track.get('duration_ms', 0),
                        'audio_url': preview_url,
                        'cover_image_url': cover_url,
                    }

                    song, created = Song.objects.update_or_create(
                        source_platform='spotify',
                        external_id=ext_id,
                        defaults=defaults
                    )

                    # Handle "Save to Folder" - DISABLED for Direct Streaming mode
                    # if preview_url:
                    #     ... download logic removed ...
                    
                    if not preview_url:
                        print(f"DEBUG: No preview_url available for Spotify track {ext_id}")

                    lib_entry, lib_created = UserSongLibrary.objects.get_or_create(user=user, song=song)
                    
                    if local_playlist:
                        from apps.playlists.models import PlaylistSong
                        PlaylistSong.objects.get_or_create(playlist=local_playlist, song=song)
                        print(f"DEBUG: Added to local playlist '{local_playlist.name}'")
                            
                    results.append(song)
                    print(f"DEBUG: Successfully imported: {song.title} (Created: {created}, LibCreated: {lib_created})")
            except Exception as inner_e:
                print(f"DEBUG: Database error for track {ext_id}: {inner_e}")
        return results

    def _add_song_to_playlist(self, user, song, playlist_id):
        """
        Helper method to add a song to a playlist
        """
        try:
            # Try importing from playlists app first, then music app
            try:
                from apps.playlists.models import Playlist, PlaylistSong
            except ImportError:
                try:
                    from apps.music.playlists import Playlist, PlaylistSong
                except ImportError:
                    print("Could not import Playlist models - playlist feature not available")
                    return
            
            playlist = Playlist.objects.get(id=playlist_id, user=user)
            if not PlaylistSong.objects.filter(playlist=playlist, song=song).exists():
                order = PlaylistSong.objects.filter(playlist=playlist).count()
                PlaylistSong.objects.create(playlist=playlist, song=song, order=order)
        except Exception as e:
            print(f"Error adding song to playlist: {e}")

    def search_song(self, title: str, artist: str) -> Optional[Dict[str, Any]]:
        """
        Search for a song on Spotify
        """
        token = self.get_access_token()
        if not token:
            return {'found': False}
        
        try:
            response = requests.get(
                'https://api.spotify.com/v1/search',
                params={'q': f'track:{title} artist:{artist}', 'type': 'track', 'limit': 1},
                headers={'Authorization': f'Bearer {token}'},
                timeout=10
            )
            
            if response.status_code == 200:
                data = response.json()
                tracks = data.get('tracks', {}).get('items', [])
                if tracks:
                    track = tracks[0]
                    return {
                        'found': True,
                        'external_id': track.get('id'),
                        'title': track.get('name'),
                        'artist': track.get('artists', [{}])[0].get('name'),
                        'uri': track.get('uri'),
                        'cover_url': track.get('album', {}).get('images', [{}])[0].get('url'),
                        'audio_url': track.get('preview_url')
                    }
        except Exception as e:
            print(f"Spotify search error: {e}")
        
    def search_tracks(self, query: str, limit: int = 20) -> List[Dict[str, Any]]:
        """
        Search for tracks on Spotify
        """
        token = self.get_access_token()
        if not token:
            return []
        
        results = []
        try:
            response = requests.get(
                'https://api.spotify.com/v1/search',
                params={'q': query, 'type': 'track', 'limit': limit},
                headers={'Authorization': f'Bearer {token}'},
                timeout=10
            )
            
            if response.status_code == 200:
                data = response.json()
                tracks = data.get('tracks', {}).get('items', [])
                
                for track in tracks:
                    if not track:
                        continue
                        
                    album = track.get('album', {})
                    images = album.get('images', [])
                    
                    results.append({
                        'id': track.get('id'),
                        'title': track.get('name'),
                        'artist': track.get('artists', [{}])[0].get('name'),
                        'album': album.get('name'),
                        'cover_url': images[0].get('url') if images else None,
                        'duration_ms': track.get('duration_ms', 0),
                        'audio_url': track.get('preview_url'),
                        'preview_url': track.get('preview_url')
                    })
        except Exception as e:
            print(f"Spotify search_tracks error: {e}")
            
        return results

    def create_playlist(self, user, song_ids: List[int],
                       playlist_name: str = "Tunetornament Export",
                       playlist_description: str = "") -> Dict[str, Any]:
        """
        Create a real playlist on Spotify with the given songs, then return the URL.
        """
        from apps.music.models import Song

        # Create the Spotify playlist
        playlist_data = self.create_spotify_playlist(
            user, name=playlist_name, description=playlist_description, public=False
        )
        if not playlist_data:
            return {
                "status": "error",
                "platform": "spotify",
                "message": "Failed to create playlist on Spotify. Check your connection."
            }

        spotify_playlist_id = playlist_data.get('id')
        spotify_playlist_url = playlist_data.get('external_urls', {}).get('spotify', '')

        # Fetch Spotify URIs for the given local song IDs
        token = self.get_access_token(user)
        if token and song_ids:
            songs = Song.objects.filter(id__in=song_ids, source_platform='spotify')
            uris = [f"spotify:track:{song.external_id}" for song in songs if song.external_id]

            # Add tracks in batches of 100 (Spotify limit)
            for i in range(0, len(uris), 100):
                batch = uris[i:i + 100]
                add_url = f"https://api.spotify.com/v1/playlists/{spotify_playlist_id}/tracks"
                requests.post(
                    add_url,
                    headers={"Authorization": f"Bearer {token}"},
                    json={"uris": batch},
                    timeout=10
                )

        return {
            "status": "success",
            "platform": "spotify",
            "playlist_id": spotify_playlist_id,
            "playlist_url": spotify_playlist_url,
            "song_count": len(song_ids)
        }

    def get_playlists(self, user) -> List[Dict[str, Any]]:
        """
        Fetch user's playlists from Spotify
        """
        # Ensure we have a USER token, not just any token
        user_connected = False
        if user.is_authenticated:
            user_connected = UserIntegration.objects.filter(user=user, platform='spotify').exists()
        
        if not user_connected:
             with open("spotify_debug.log", "a") as f: f.write(f"[{timezone.now()}] get_playlists: User not connected\n")
             raise Exception("integration_required")

        token = self.get_access_token(user)
        if not token:
            with open("spotify_debug.log", "a") as f: f.write(f"[{timezone.now()}] get_playlists: No token\n")
            raise Exception("integration_required")

        # CACHING: Check for cached playlists to avoid 429
        from django.core.cache import cache
        cache_key = f"user_playlists_{user.id}_spotify"
        # Temporarily bypassed cache check to force real fetch
        # cached_data = cache.get(cache_key)
        # if cached_data:
        #     print(f"DEBUG: Returning cached playlists for user {user.id}")
        #     return cached_data

        url = "https://api.spotify.com/v1/me/playlists"
        headers = {"Authorization": f"Bearer {token}"}
        
        playlists = []
        try:
            with open("spotify_debug.log", "a") as f: f.write(f"[{timezone.now()}] Requesting playlists: {url}\n")
            response = requests.get(url, headers=headers, params={"limit": 50}, timeout=10)
            
            with open("spotify_debug.log", "a") as f: f.write(f"[{timezone.now()}] Playlist Response: {response.status_code}\n")
            
            data = self._handle_spotify_response(response, "get_playlists")
            items = data.get('items', [])
            for item in items:
                if not item: continue
                # Spotify API sometimes returns 'tracks' or 'items' depending on the endpoint/version
                tracks_obj = item.get('tracks', item.get('items', {}))
                total_tracks = tracks_obj.get('total', 0)
                print(f"DEBUG: Playlist '{item.get('name')}' (ID: {item.get('id')}) - Total Tracks: {total_tracks}")
                
                images = item.get('images', [])
                playlists.append({
                    'id': item.get('id'),
                    'name': item.get('name'),
                    'description': item.get('description'),
                    'track_count': total_tracks,
                    'cover_url': images[0].get('url') if images else None,
                    'owner': item.get('owner', {}).get('display_name')
                })
            
            # Temporary: Force cache update
            cache.set(cache_key, playlists, 300)
                
        except Exception as e:
            print(f"Error fetching Spotify playlists: {e}")
            raise e
                 
        return playlists

    def get_playlist_songs(self, user, playlist_id: str, limit: Optional[int] = None) -> List[Dict[str, Any]]:
        """
        Fetch songs from a specific Spotify playlist (with full pagination)
        """
        token = self.get_access_token(user)
        if not token:
             return []

        headers = {"Authorization": f"Bearer {token}"}
        
        results = []
        meta = {}
        try:
            # Fetch playlist metadata for debug info
            meta_url = f"https://api.spotify.com/v1/playlists/{playlist_id}"
            meta_resp = requests.get(meta_url, headers=headers)
            if meta_resp.status_code == 200:
                meta = meta_resp.json()
                print(f"DEBUG: Playlist Meta: name={meta.get('name')}, public={meta.get('public')}, owner={meta.get('owner', {}).get('id')}")
            else:
                print(f"DEBUG: Playlist Meta Fetch Failed: {meta_resp.status_code} - {meta_resp.text}")

            # Use the href provided by Spotify metadata if available to avoid 403s on weird playlist types
            tracks_info = meta.get('tracks', meta.get('items', {}))
            base_url = tracks_info.get('href', f"https://api.spotify.com/v1/playlists/{playlist_id}/tracks")

            # FIX: Add pagination loop to get ALL tracks (not just first 100)
            fetch_limit = min(limit, 100) if limit else 100
            offset = 0
            
            while True:
                params = {"limit": fetch_limit, "offset": offset}
                
                print(f"DEBUG: Requesting Spotify playlist tracks: {base_url}, offset={offset}...")
                response = requests.get(base_url, headers=headers, params=params, timeout=10)
                
                data = self._handle_spotify_response(response, "get_playlist_songs")
                items = data.get('items', [])
                print(f"DEBUG: Playlist {playlist_id} items at offset={offset}: {len(items)}")
                
                if not items:
                    break

                for item in items:
                    # Spotify API /tracks returns { "track": {...} }
                    # Some endpoints (like algorithmic/items) return { "item": {...} }
                    # while the "track" key itself is just a boolean True.
                    track = None
                    if isinstance(item.get('track'), dict):
                        track = item.get('track')
                    elif isinstance(item.get('item'), dict):
                        track = item.get('item')
                    else:
                        track = item
                    
                    if not track or not isinstance(track, dict) or 'name' not in track:
                        continue
                    
                    album = track.get('album', {})
                    images = album.get('images', [])
                    
                    # Handle artists structure carefully
                    artists = track.get('artists', [{}])
                    artist_name = artists[0].get('name') if artists else 'Unknown'
                    
                    results.append({
                        'id': track.get('id'),
                        'title': track.get('name'),
                        'artist': artist_name,
                        'album': album.get('name'),
                        'cover_url': images[0].get('url') if images else None,
                        'duration_ms': track.get('duration_ms', 0),
                        'audio_url': track.get('preview_url')
                    })
                    
                    if limit and len(results) >= limit:
                        return results[:limit]
                
                total = data.get('total', 0)
                if offset + len(items) >= total or not data.get('next'):
                    break
                
                offset += len(items)
                 
        except Exception as e:
             print(f"Error fetching playlist tracks: {e}")
             if any(x in str(e) for x in ["Service is busy", "Authentication Error", "403", "Forbidden"]):
                raise e
                 
        return results
                 


    def get_top_tracks(self, user, time_range: str = 'medium_term', limit: int = 20) -> List[Dict[str, Any]]:
        """
        Fetch user's top tracks from Spotify
        """
        token = self.get_access_token(user)
        if not token: return []
        
        url = "https://api.spotify.com/v1/me/top/tracks"
        headers = {"Authorization": f"Bearer {token}"}
        params = {"time_range": time_range, "limit": limit}
        
        results = []
        try:
            response = requests.get(url, headers=headers, params=params)
            print(f"DEBUG: get_top_tracks status: {response.status_code}")
            
            data = self._handle_spotify_response(response, "get_top_tracks")
            tracks = data.get('items', [])
            print(f"DEBUG: Spotify Top Tracks returned {len(tracks)} items.")
            for track in tracks:
                album = track.get('album', {})
                images = album.get('images', [])
                results.append({
                    'id': track.get('id'),
                    'title': track.get('name'),
                    'artist': track.get('artists', [{}])[0].get('name'),
                    'album': album.get('name'),
                    'cover_url': images[0].get('url') if images else None,
                    'duration_ms': track.get('duration_ms', 0),
                    'audio_url': track.get('preview_url')
                })
        except Exception as e:
            print(f"DEBUG: Error fetching top tracks: {e}")
            raise e
        return results

    def get_library_songs(self, user, limit: Optional[int] = None) -> List[Dict[str, Any]]:
        """
        Fetch songs from User's Saved Tracks (Library).
        Args:
            user: User object
            limit: Maximum number of songs to fetch. None = fetch all available
        """
        token = self.get_access_token(user)
        if not token:
            print("No Spotify access token available for library fetch")
            return []

        url = "https://api.spotify.com/v1/me/tracks"
        headers = {"Authorization": f"Bearer {token}"}
        
        results = []
        offset = 0
        items_per_request = 50
        
        try:
            while True:
                params = {
                    "limit": items_per_request,
                    "offset": offset
                }
                
                print(f"Fetching Spotify library: {url} offset={offset}")
                response = requests.get(url, headers=headers, params=params, timeout=10)
                
                # FIX: Only parse JSON once via _handle_spotify_response
                data = self._handle_spotify_response(response, "get_library_songs")
                items = data.get('items', [])
                print(f"Spotify response: {len(items)} items found at offset={offset}")
                
                if not items:
                    break
                
                for item in items:
                    track = item.get('track')
                    if not track:
                        continue
                    
                    album = track.get('album', {})
                    images = album.get('images', [])
                    
                    results.append({
                        'id': track.get('id'),
                        'title': track.get('name'),
                        'artist': track.get('artists', [{}])[0].get('name'),
                        'album': album.get('name'),
                        'cover_url': images[0].get('url') if images else None,
                        'duration_ms': track.get('duration_ms', 0),
                        'audio_url': track.get('preview_url')
                    })
                    
                    if limit and len(results) >= limit:
                        return results[:limit]
                
                total = data.get('total', 0)
                if offset + len(items) >= total:
                    break
                    
                offset += len(items)
                
        except Exception as e:
            print(f"Spotify Library Fetch Error: {e}")
            if any(x in str(e) for x in ["Authentication Error", "403", "Forbidden"]):
                raise e
            
        return results


class AppleMusicService(BaseMusicService):
    """
    Service for Apple Music API integration
    """
    
    def get_access_token(self, user=None) -> Optional[str]:
        """
        Get Apple Music developer token.
        Always generates a fresh token to avoid 'origin' claim restrictions 
        which are only intended for client-side MusicKit JS.
        """
        from apps.integrations.utils import generate_apple_music_token
        return generate_apple_music_token()
    
    def get_auth_url(self, user_id: Optional[int] = None) -> Optional[str]:
        """
        Returns the internal Apple Auth page URL with user_id parameter.
        """
        base_url = "/api/integrations/apple/auth/"
        if user_id:
            return f"{base_url}?user_id={user_id}"
        return base_url
    
    def import_songs(self, user, external_ids: List[str], playlist_id: Optional[int] = None, on_progress=None):
        token = self.get_access_token(user)
        if not token:
            print("No Apple Music token available")
            return []

        imported_songs = []
        storefront = "us"
        
        # Separate Catalog IDs from Library IDs (Library IDs start with 'i.')
        catalog_ids = [eid for eid in external_ids if not eid.startswith('i.')]
        library_ids = [eid for eid in external_ids if eid.startswith('i.')]

        batch_size = 300
        processed_count = 0

        # 1. Import Catalog Songs
        if catalog_ids:
            for i in range(0, len(catalog_ids), batch_size):
                batch_ids = catalog_ids[i:i + batch_size]
                ids_str = ",".join(batch_ids)
                url = f"https://api.music.apple.com/v1/catalog/{storefront}/songs"
                headers = {"Authorization": f"Bearer {token}"}

                try:
                    print(f"Importing Apple catalog batch {i//batch_size + 1}: {len(batch_ids)} songs")
                    response = requests.get(url, headers=headers, params={"ids": ids_str}, timeout=15)
                    if response.status_code == 200:
                        tracks = response.json().get('data', [])
                        for track in tracks:
                            imported_songs.append(self._save_apple_track(user, track, playlist_id))
                    else:
                        print(f"Apple Catalog API Error: {response.status_code} - {response.text}")
                except Exception as e:
                    print(f"Apple Catalog Import Error: {e}")
                
                processed_count += len(batch_ids)
                if on_progress:
                    on_progress(processed_count)

        # 2. Import Library Songs — BATCHED (max 300 IDs per request, was previously one-by-one)
        if library_ids:
            user_token = None
            if user.is_authenticated:
                try:
                    integration = UserIntegration.objects.get(user=user, platform='apple')
                    user_token = integration.access_token
                except UserIntegration.DoesNotExist:
                    pass

            if user_token:
                lib_batch_size = 100  # Apple library multi-ID endpoint supports up to 100
                for i in range(0, len(library_ids), lib_batch_size):
                    lib_batch = library_ids[i:i + lib_batch_size]
                    ids_str = ",".join(lib_batch)
                    url = "https://api.music.apple.com/v1/me/library/songs"
                    headers = {
                        "Authorization": f"Bearer {token}",
                        "Music-User-Token": user_token
                    }
                    try:
                        print(f"Importing Apple library batch {i//lib_batch_size + 1}: {len(lib_batch)} songs")
                        response = requests.get(url, headers=headers, params={"ids": ids_str}, timeout=15)
                        if response.status_code == 200:
                            tracks = response.json().get('data', [])
                            for track in tracks:
                                imported_songs.append(self._save_apple_track(user, track, playlist_id))
                        else:
                            print(f"Apple Library Batch Error: {response.status_code} - {response.text}")
                            # Fallback: try one-by-one if batch fails
                            for lib_id in lib_batch:
                                try:
                                    single_url = f"https://api.music.apple.com/v1/me/library/songs/{lib_id}"
                                    r = requests.get(single_url, headers=headers, timeout=10)
                                    if r.status_code == 200:
                                        track_data = r.json().get('data', [])
                                        if track_data:
                                            imported_songs.append(self._save_apple_track(user, track_data[0], playlist_id))
                                    else:
                                        print(f"Apple Library Single Error ({lib_id}): {r.status_code}")
                                except Exception as se:
                                    print(f"Apple Library Single Import Error ({lib_id}): {se}")
                    except Exception as e:
                        print(f"Apple Library Batch Import Error: {e}")
                    
                    processed_count += len(lib_batch)
                    if on_progress:
                        on_progress(processed_count)
            else:
                print("DEBUG: Apple library songs skipped — no user token available")
                processed_count += len(library_ids)
                if on_progress:
                    on_progress(processed_count)

        return [s for s in imported_songs if s]

    def _save_apple_track(self, user, track, playlist_id=None) -> Optional[Song]:
        """
        Helper to save/update an Apple Music track to DB.
        If it's a library track (id starts with 'i.'), looks up the catalog equivalent via ISRC.
        """
        from django.db import transaction
        from apps.music.models import Song, UserSongLibrary
        try:
            attrs = track.get('attributes', {})
            ext_id = track.get('id')
            artwork = attrs.get('artwork', {})
            cover_url = artwork.get('url', '').replace('{w}', '600').replace('{h}', '600')
            previews = attrs.get('previews', [])
            audio_url = previews[0].get('url') if previews else None
            
            # If it's a library track, we MUST get the catalog ID so other users can play it
            if ext_id and str(ext_id).startswith('i.'):
                play_params = attrs.get('playParams', {})
                catalog_id = play_params.get('catalogId')
                
                # If we have a catalog ID directly on the library track, use it
                if catalog_id:
                    print(f"DEBUG: Found catalogId {catalog_id} on library track {ext_id}")
                    ext_id = catalog_id
                else:
                    # Try to look it up by ISRC (standard way to match library to catalog)
                    # Library tracks often omit previews and catalogId but include ISRC
                    print(f"DEBUG: Library track {ext_id} missing catalogId. Searching catalog...")
                    title = attrs.get('name')
                    artist = attrs.get('artistName')
                    catalog_tracks = self.search_tracks(f"{title} {artist}")
                    if catalog_tracks:
                        # Use the first best match from catalog
                        best_match = catalog_tracks[0]
                        ext_id = best_match.get('id', ext_id)
                        cover_url = best_match.get('cover_url', cover_url)
                        audio_url = best_match.get('audio_url', audio_url)
                        print(f"DEBUG: Matched library track to catalog ID {ext_id}")

            # Fallback if no audio preview available
            if not audio_url:
                audio_url = self._get_itunes_preview(attrs.get('name'), attrs.get('artistName'))

            with transaction.atomic():
                song, created = Song.objects.update_or_create(
                    source_platform='apple',
                    external_id=ext_id,
                    defaults={
                        'title': attrs.get('name'),
                        'artist': attrs.get('artistName'),
                        'album': attrs.get('albumName', ''),
                        'duration_ms': attrs.get('durationInMillis', 0),
                        'audio_url': audio_url,
                        'cover_image_url': cover_url,
                    }
                )
                
                UserSongLibrary.objects.get_or_create(user=user, song=song)
                
                if playlist_id:
                    self._add_song_to_playlist(user, song, playlist_id)
                
                return song
        except Exception as e:
            print(f"Error saving Apple track: {e}")
            return None

            
    def _add_song_to_playlist(self, user, song, playlist_id):
        """
        Helper method to add a song to a playlist
        """
        try:
            try:
                from apps.playlists.models import Playlist, PlaylistSong
            except ImportError:
                try:
                    from apps.music.playlists import Playlist, PlaylistSong
                except ImportError:
                    print("Could not import Playlist models - playlist feature not available")
                    return
            
            playlist = Playlist.objects.get(id=playlist_id, user=user)
            if not PlaylistSong.objects.filter(playlist=playlist, song=song).exists():
                order = PlaylistSong.objects.filter(playlist=playlist).count()
                PlaylistSong.objects.create(playlist=playlist, song=song, order=order)
        except Exception as e:
            print(f"Error adding song to playlist: {e}")
    
    def search_song(self, title: str, artist: str) -> Optional[Dict[str, Any]]:
        """
        Search for a song on Apple Music
        """
        token = self.get_access_token()
        if not token:
            return {'found': False}
            
        storefront = "us"
        url = f"https://api.music.apple.com/v1/catalog/{storefront}/search"
        
        headers = {
            "Authorization": f"Bearer {token}"
        }
        params = {
            "term": f"{title} {artist}",
            "types": "songs",
            "limit": 5
        }
        
        try:
            response = requests.get(url, headers=headers, params=params, timeout=10)
            if response.status_code != 200:
                return {'found': False}
                
            data = response.json()
            results = data.get('results', {}).get('songs', {}).get('data', [])
            
            if not results:
                return {'found': False}
                
            best_match = results[0]
            attrs = best_match.get('attributes', {})
            
            return {
                'found': True,
                'external_id': best_match.get('id'),
                'title': attrs.get('name'),
                'artist': attrs.get('artistName'),
                'album': attrs.get('albumName'),
                'url': attrs.get('url'),
                'audio_url': attrs.get('previews', [{}])[0].get('url') if attrs.get('previews') else None,
                'cover_url': attrs.get('artwork', {}).get('url', '').replace('{w}', '300').replace('{h}', '300')
            }
        except Exception as e:
            print(f"Error searching Apple Music: {e}")
            return {'found': False}
    
    def search_tracks(self, query: str, limit: int = 20) -> List[Dict[str, Any]]:
        """
        Search for tracks on Apple Music catalog.
        """
        token = self.get_access_token()
        if not token:
            return []

        storefront = "us"
        url = f"https://api.music.apple.com/v1/catalog/{storefront}/search"
        headers = {"Authorization": f"Bearer {token}"}
        params = {
            "term": query,
            "types": "songs",
            "limit": limit
        }
        
        results = []
        try:
            response = requests.get(url, headers=headers, params=params, timeout=10)
            if response.status_code == 200:
                data = response.json()
                songs = data.get('results', {}).get('songs', {}).get('data', [])
                for track in songs:
                    attrs = track.get('attributes', {})
                    artwork = attrs.get('artwork', {})
                    cover_url = artwork.get('url', '').replace('{w}', '300').replace('{h}', '300')
                    previews = attrs.get('previews', [])
                    
                    results.append({
                        'id': track.get('id'),
                        'external_id': track.get('id'),
                        'title': attrs.get('name'),
                        'artist': attrs.get('artistName'),
                        'album': attrs.get('albumName', ''),
                        'cover_url': cover_url,
                        'audio_url': previews[0].get('url') if previews else None,
                        'duration_ms': attrs.get('durationInMillis', 0),
                    })
            else:
                print(f"Apple Music Search Error: {response.status_code} - {response.text}")
        except Exception as e:
            print(f"Error searching Apple Music tracks: {e}")
            
        return results

    def get_top_tracks(self, user, limit: int = 20) -> List[Dict[str, Any]]:
        """
        Fetch user's "Heavy Rotation" from Apple Music as an equivalent to Spotify's Top Tracks.
        """
        developer_token = self.get_access_token(user)
        if not developer_token:
            return []

        user_token = None
        if user.is_authenticated:
            try:
                integration = UserIntegration.objects.get(user=user, platform='apple')
                user_token = integration.access_token
            except UserIntegration.DoesNotExist:
                pass

        if not user_token:
            return []

        url = "https://api.music.apple.com/v1/me/history/heavy-rotation"
        headers = {
            "Authorization": f"Bearer {developer_token}",
            "Music-User-Token": user_token
        }
        
        results = []
        try:
            response = requests.get(url, headers=headers, params={"limit": limit}, timeout=10)
            if response.status_code == 200:
                data = response.json()
                items = data.get('data', [])
                for item in items:
                    if item.get('type') != 'songs':
                        continue
                        
                    attrs = item.get('attributes', {})
                    artwork = attrs.get('artwork', {})
                    cover_url = artwork.get('url', '').replace('{w}', '400').replace('{h}', '400')
                    previews = attrs.get('previews', [])
                    
                    results.append({
                        'id': item.get('id'),
                        'title': attrs.get('name'),
                        'artist': attrs.get('artistName'),
                        'album': attrs.get('albumName', ''),
                        'cover_url': cover_url,
                        'audio_url': previews[0].get('url') if previews else None,
                        'duration_ms': attrs.get('durationInMillis', 0),
                    })
            else:
                print(f"Apple Music Heavy Rotation Error: {response.status_code} - {response.text}")
        except Exception as e:
            print(f"Error fetching Apple Music top tracks: {e}")
            
        return results

    def create_playlist(self, user, song_ids: List[int], 
                       playlist_name: str = "Tunetornament Export",
                       playlist_description: str = "") -> Dict[str, Any]:
        """
        Create a playlist on Apple Music
        """
        return {
            "status": "error",
            "message": "Apple Music playlist creation requires user authentication flow not yet implemented in backend.",
            "platform": "apple"
        }

    def get_playlists(self, user) -> List[Dict[str, Any]]:
        """
        Fetch user's playlists from Apple Music
        """
        token = self.get_access_token(user) # Developer Token
        if not token:
            raise Exception("integration_required")

        # Check for User Integration
        user_token = None
        if user.is_authenticated:
            try:
                integration = UserIntegration.objects.get(user=user, platform='apple')
                user_token = integration.access_token
            except UserIntegration.DoesNotExist:
                pass
        
        if not user_token:
            print(f"DEBUG: AppleMusicService - Missing User-Token for user {user.id}")
            raise Exception("integration_required")

        url = "https://api.music.apple.com/v1/me/library/playlists"
        headers = {
            "Authorization": f"Bearer {token}",
            "Music-User-Token": user_token
        }
        
        playlists = []
        try:
            response = requests.get(url, headers=headers, params={"limit": 100}, timeout=10)
            if response.status_code == 200:
                data = response.json()
                items = data.get('data', [])
                for item in items:
                    if not item: continue
                    attrs = item.get('attributes', {})
                    artwork = attrs.get('artwork', {})
                    cover_url = artwork.get('url', '').replace('{w}', '300').replace('{h}', '300')
                    
                    # Apple Music counts can be in trackCount, itemCount, or in relations
                    track_count = attrs.get('trackCount') or attrs.get('itemCount')
                    if track_count is None:
                        # Sometimes it's in a relationship
                        relationships = item.get('relationships', {})
                        tracks_rel = relationships.get('tracks', {})
                        track_count = tracks_rel.get('meta', {}).get('total', 0)
                    
                    playlists.append({
                        'id': item.get('id'),  # Apple Music Playlist ID
                        'name': attrs.get('name'),
                        'description': attrs.get('description', {}).get('standard', '') if isinstance(attrs.get('description'), dict) else (attrs.get('description') or ''),
                        'track_count': track_count,
                        'cover_url': cover_url,
                        'owner': 'You'
                    })
            elif response.status_code == 403:
                # User Token is invalid or expired — force re-authentication
                print(f"Apple Music (403) Forbidden - User Token failure: {response.text}")
                try:
                    UserIntegration.objects.filter(user=user, platform='apple').delete()
                    print(f"DEBUG: Deleted stale Apple integration (403) for user {user.id}")
                except Exception:
                    pass
                raise Exception("integration_required")
            elif response.status_code == 401:
                # Developer Token issue — do NOT delete user integration
                print(f"Apple Music (401) Unauthorized - Developer Token failure: {response.text}")
                raise Exception("Service temporarily unavailable (Dev Token error)")
            else:
                print(f"Apple Music Playlists Error: {response.status_code} - {response.text}")
        except Exception as e:
            print(f"Error fetching Apple Music playlists: {e}")
            raise e
                
        return playlists

    def get_playlist_songs(self, user, playlist_id: str, limit: Optional[int] = None) -> List[Dict[str, Any]]:
        """
        Fetch songs from a specific Apple Music library playlist.
        Requires Music User Token stored in UserIntegration.
        """
        developer_token = self.get_access_token(user)  # Developer Token
        if not developer_token:
            return []

        # Get Music User Token
        user_token = None
        if user.is_authenticated:
            try:
                integration = UserIntegration.objects.get(user=user, platform='apple')
                user_token = integration.access_token
            except UserIntegration.DoesNotExist:
                pass

        if not user_token:
            raise Exception("integration_required")

        headers = {
            "Authorization": f"Bearer {developer_token}",
            "Music-User-Token": user_token
        }

        results = []
        try:
            # Apple Music library playlist tracks endpoint
            url = f"https://api.music.apple.com/v1/me/library/playlists/{playlist_id}/tracks"
            fetch_limit = min(limit, 100) if limit else 100
            offset = 0

            while True:
                params = {"limit": fetch_limit, "offset": offset}
                print(f"DEBUG: Fetching Apple Music playlist {playlist_id} tracks, offset={offset}")
                response = requests.get(url, headers=headers, params=params, timeout=10)

                if response.status_code == 200:
                    data = response.json()
                    items = data.get('data', [])
                    print(f"DEBUG: Apple Music playlist items at offset={offset}: {len(items)}")

                    if not items:
                        break

                    for track in items:
                        attrs = track.get('attributes', {})
                        artwork = attrs.get('artwork', {})
                        cover_url = artwork.get('url', '').replace('{w}', '400').replace('{h}', '400')
                        previews = attrs.get('previews', [])

                        results.append({
                            'id': track.get('id'),
                            'title': attrs.get('name'),
                            'artist': attrs.get('artistName'),
                            'album': attrs.get('albumName'),
                            'cover_url': cover_url if cover_url else None,
                            'audio_url': previews[0].get('url') if previews else None,
                            'duration_ms': attrs.get('durationInMillis', 0),
                        })

                        if limit and len(results) >= limit:
                            return results[:limit]

                    # Paginate using 'next' link from response
                    next_link = data.get('next')
                    if not next_link:
                        break
                    offset += len(items)
                else:
                    print(f"Apple Music Playlist Songs Error: {response.status_code} - {response.text}")
                    break

        except Exception as e:
            print(f"Error fetching Apple Music playlist songs: {e}")
            raise e

        return results

    def get_library_songs(self, user, limit: Optional[int] = None) -> List[Dict[str, Any]]:
        """
        Fetch songs from User's Apple Music Library if connected,
        otherwise fetch Trending songs from Catalog.
        """
        token = self.get_access_token(user) # Developer Token
        if not token:
            return []

        # Check for User Integration
        user_token = None
        if user.is_authenticated:
            try:
                integration = UserIntegration.objects.get(user=user, platform='apple')
                user_token = integration.access_token
            except UserIntegration.DoesNotExist:
                pass

        results = []
        
        if user_token:
            # Fetch User Library
            url = "https://api.music.apple.com/v1/me/library/songs"
            headers = {
                "Authorization": f"Bearer {token}",
                "Music-User-Token": user_token
            }
            params = {"limit": 100} if not limit else {"limit": limit}
            
            try:
                while True:
                    response = requests.get(url, headers=headers, params=params, timeout=10)
                    if response.status_code == 200:
                        data = response.json()
                        songs = data.get('data', [])

                        # FIX: Guard against infinite loop if API returns empty data with a 'next' link
                        if not songs:
                            break

                        for track in songs:
                            attrs = track.get('attributes', {})
                            artwork = attrs.get('artwork', {})
                            cover_url = artwork.get('url', '').replace('{w}', '400').replace('{h}', '400')

                            # FIX: Try iTunes preview fallback for library songs (were always None before)
                            audio_url = None
                            play_params = attrs.get('playParams', {})
                            catalog_id = play_params.get('catalogId')
                            if catalog_id:
                                # Fetch preview from catalog track
                                try:
                                    cat_url = f"https://api.music.apple.com/v1/catalog/us/songs/{catalog_id}"
                                    cat_resp = requests.get(
                                        cat_url,
                                        headers={"Authorization": f"Bearer {token}"},
                                        timeout=5
                                    )
                                    if cat_resp.status_code == 200:
                                        cat_data = cat_resp.json().get('data', [])
                                        if cat_data:
                                            previews = cat_data[0].get('attributes', {}).get('previews', [])
                                            audio_url = previews[0].get('url') if previews else None
                                except Exception:
                                    pass

                            if not audio_url:
                                audio_url = self._get_itunes_preview(
                                    attrs.get('name'), attrs.get('artistName')
                                )

                            results.append({
                                'id': track.get('id'),
                                'external_id': catalog_id or track.get('id'),  # Prefer catalog ID
                                'title': attrs.get('name'),
                                'artist': attrs.get('artistName'),
                                'album': attrs.get('albumName'),
                                'cover_url': cover_url,
                                'audio_url': audio_url,
                                'duration_ms': attrs.get('durationInMillis', 0),
                            })

                            if limit and len(results) >= limit:
                                return results[:limit]

                        # Pagination link for Apple Music library
                        next_link = data.get('next')
                        if not next_link:
                            break

                        # Construct next URL (Apple gives absolute path relative to /v1/ or full)
                        if next_link.startswith('http'):
                            url = next_link
                        else:
                            url = f"https://api.music.apple.com{next_link}"

                        params = {}  # Clear params as they're embedded in next_link
                    else:
                        print(f"Apple Music Library Error: {response.status_code} - {response.text}")
                        break
                return results
            except Exception as e:
                print(f"Apple Music Library Exception: {e}")

        # Fallback to Trending (Charts)
        storefront = "us"
        
        url = f"https://api.music.apple.com/v1/catalog/{storefront}/charts"
        headers = {"Authorization": f"Bearer {token}"}
        
        # Apple Music allows up to 200 items per request for charts
        items_to_fetch = 200 if not limit else min(200, limit)
        params = {
            "types": "songs",
            "limit": items_to_fetch
        }
        
        try:
            response = requests.get(url, headers=headers, params=params, timeout=10)
            
            if response.status_code == 200:
                charts = response.json().get('results', {}).get('songs', [])
                if charts:
                    songs_data = charts[0].get('data', [])
                    
                    for track in songs_data:
                        if limit and len(results) >= limit:
                            break
                            
                        attrs = track.get('attributes', {})
                        artwork = attrs.get('artwork', {})
                        cover_url = artwork.get('url', '').replace('{w}', '400').replace('{h}', '400')
                        previews = attrs.get('previews', [])
                        
                        results.append({
                            'id': track.get('id'),
                            'external_id': track.get('id'),  # Catalog ID
                            'title': attrs.get('name'),
                            'artist': attrs.get('artistName'),
                            'album': attrs.get('albumName'),
                            'cover_url': cover_url,
                            'audio_url': previews[0].get('url') if previews else None,
                            'duration_ms': attrs.get('durationInMillis', 0),
                        })
            else:
                print(f"Apple Music Trending Error: {response.status_code} - {response.text}")
                
        except Exception as e:
            print(f"Apple Music Trending Error: {e}")
        
        return results[:limit] if limit else results