# Tune-Tornament-Django\apps\integrations\views.py

from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework import status
from rest_framework.permissions import AllowAny, IsAuthenticated
from django.http import HttpResponse, HttpResponseRedirect
from django.views.decorators.csrf import csrf_exempt
from django.utils.decorators import method_decorator
from apps.integrations.services import SpotifyService, AppleMusicService
from apps.integrations.serializers import ExternalSongSerializer
from apps.music.models import Song
from django.conf import settings
from django.shortcuts import redirect, render
import requests
import base64
from apps.integrations.models import UserIntegration
from django.utils import timezone
from datetime import timedelta
import urllib.parse
import os


class SpotifyAuthURLView(APIView):
    permission_classes = [IsAuthenticated]
    
    def get(self, request):
        service = SpotifyService()
        url = service.get_auth_url(state=str(request.user.id))
        return Response({"url": url})


class SpotifyCallbackView(APIView):
    permission_classes = [AllowAny]
    
    def get(self, request):
        code = request.query_params.get('code')
        error = request.query_params.get('error')
        state_user_id = request.query_params.get('state')
        
        if error or not code:
            print(f"DEBUG: Callback Error: {error} or No Code")
            error_msg = error or "No code provided"
            return render(request, 'spotify_error.html', {'error_msg': error_msg}, status=400)

        print(f"DEBUG: Spotify Callback Received. Code len: {len(code)}, State: {state_user_id}")

        redirect_uri = 'https://tune-tournament-django-owr0.onrender.com/api/integrations/spotify/callback/'
        token_url = "https://accounts.spotify.com/api/token"
        
        data = {
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirect_uri,
            "client_id": settings.SPOTIFY_CLIENT_ID,
            "client_secret": settings.SPOTIFY_CLIENT_SECRET,
        }
        
        try:
            response = requests.post(token_url, data=data)
            if response.status_code == 200:
                tokens = response.json()
                access_token = tokens.get('access_token')
                refresh_token = tokens.get('refresh_token')
                expires_in = tokens.get('expires_in', 3600)
                scope = tokens.get('scope', 'No scope returned')
                print(f"DEBUG: Spotify token exchange successful. Scopes: {scope}")
                
                if state_user_id:
                    try:
                        from django.contrib.auth import get_user_model
                        User = get_user_model()
                        user = User.objects.get(id=state_user_id)
                        print(f"DEBUG: User found for state {state_user_id}: {user.email}")
                        
                        spotify_user_response = requests.get(
                            "https://api.spotify.com/v1/me",
                            headers={"Authorization": f"Bearer {access_token}"}
                        )
                        
                        external_user_id = None
                        if spotify_user_response.status_code == 200:
                            external_user_id = spotify_user_response.json().get('id')
                        elif spotify_user_response.status_code == 403:
                            error_body = spotify_user_response.text
                            print(f"Callback Validation Failed: 403 Forbidden. Body: {error_body}")
                            
                            is_premium_error = "premium subscription required for the owner of the app" in error_body.lower()
                            
                            title = "⚠️ Premium Subscription Required" if is_premium_error else "⚠️ Access Denied by Spotify"
                            reason_desc = "<b>Reason:</b> The owner of this Spotify App must have an active Spotify Premium subscription (Enforced as of Feb 2026)." if is_premium_error else "<b>Reason:</b> Your Spotify account is not authorized for this Developer App."
                            fix_steps = """
                                        <li>Upgrade the Spotify account that owns this Client ID in the Developer Dashboard to <b>Premium</b>.</li>
                            """ if is_premium_error else f"""
                                        <li>Go to <a href="https://developer.spotify.com/dashboard" target="_blank" style="color:#1DB954">Spotify Developer Dashboard</a></li>
                                        <li>Select the App with Client ID: <code>{settings.SPOTIFY_CLIENT_ID}</code></li>
                                        <li>Click <b>Settings</b> -> <b>User Management</b></li>
                                        <li>Add your email: <b>(The one you just logged in with)</b></li>
                                        <li><b>IMPORTANT:</b> Click the link in the email invite you receive!</li>
                            """

                            return render(request, 'spotify_access_denied.html', {
                                'title': title,
                                'reason_desc': reason_desc,
                                'fix_steps': fix_steps,
                                'spotify_client_id': settings.SPOTIFY_CLIENT_ID
                            }, status=403)
                        
                        integration, created = UserIntegration.objects.update_or_create(
                            user=user,
                            platform='spotify',
                            defaults={
                                'access_token': access_token,
                                'refresh_token': refresh_token,
                                'expires_at': timezone.now() + timedelta(seconds=expires_in),
                                'external_user_id': external_user_id,
                            }
                        )
                        print(f"DEBUG: UserIntegration saved/updated. Token: {access_token[:10]}...")
                        
                        return render(request, 'spotify_success.html')
                        
                    except User.DoesNotExist:
                        return HttpResponse("Error: User not found", status=400)
                else:
                    return HttpResponse("Error: No user state provided", status=400)
            else:
                try:
                    error_json = response.json()
                    error_detail = error_json.get('error_description', error_json.get('error', 'Token exchange failed'))
                except:
                    error_detail = "Token exchange failed"
                    
                print(f"Spotify Token Exchange Error: {response.status_code} - {response.text}")
                if response.status_code == 403:
                    print(f"DEBUG DETAILS: {response.text}")
                return HttpResponse(f"Error: {error_detail}", status=400)
                
        except Exception as e:
            return HttpResponse(f"Error: {str(e)}", status=500)


@method_decorator(csrf_exempt, name='dispatch')
class AppleMusicTokenView(APIView):
    permission_classes = [AllowAny]

    def get(self, request):
        """Check if an Apple Music integration exists for the given user_id (for polling), or return developer token if requested."""
        user_id = request.query_params.get('user_id')
        get_dev_token = request.query_params.get('get_dev_token') == 'true'

        data = {}

        if get_dev_token:
            from apps.integrations.utils import generate_apple_music_token
            from django.conf import settings
            token = generate_apple_music_token(bundle_id=getattr(settings, 'APPLE_MUSIC_BUNDLE_ID', None))
            if token:
                data['developer_token'] = token
            else:
                return Response({"error": "Failed to generate developer token"}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

        if not user_id and not get_dev_token:
            return Response({"error": "user_id required"}, status=status.HTTP_400_BAD_REQUEST)
            
        if user_id:
            try:
                from django.contrib.auth import get_user_model
                User = get_user_model()
                user = User.objects.get(id=user_id)
                integration = UserIntegration.objects.get(user=user, platform='apple')
                data.update({
                    "status": "success",
                    "authorized": True,
                    "created_at": integration.created_at
                })
            except Exception:
                data.update({
                    "status": "pending",
                    "authorized": False
                })

        return Response(data)

    def post(self, request):
        # Mirroring the Node.js simplicity: login -> authorize -> POST /apple/token/
        timestamp = timezone.now().isoformat()
        
        # Consistent with Node.js example: it sends music_user_token, developer_token, user_id
        token = request.data.get('music_user_token') or request.data.get('token')
        dev_token = request.data.get('developer_token')
        user_id = request.data.get('user_id')

        print(f"DEBUG: AppleMusicTokenView.post - user_id={user_id} token_len={len(token) if token else 0}")

        if not token:
            print("ERROR: music_user_token missing in request")
            return Response({"error": "music_user_token required"}, status=status.HTTP_400_BAD_REQUEST)
        
        # Robust user identification
        target_user = None
        
        # 1. Try JWT Authentication first (from Flutter/URL jwt param)
        try:
            from rest_framework_simplejwt.authentication import JWTAuthentication
            jwt_auth = JWTAuthentication()
            auth_result = jwt_auth.authenticate(request)
            if auth_result is not None:
                target_user, _ = auth_result
                print(f"DEBUG: User identified via JWT: {target_user.id}")
        except Exception as e:
            pass

        # 2. Fallback to Session Auth (Web)
        if not target_user and request.user.is_authenticated:
            target_user = request.user
            print(f"DEBUG: User identified via Session: {target_user.id}")
            
        # 3. Last fallback to user_id parameter (as requested)
        if not target_user and user_id:
            try:
                from django.contrib.auth import get_user_model
                User = get_user_model()
                target_user = User.objects.get(id=user_id)
                print(f"DEBUG: User identified via user_id fallback: {target_user.id}")
            except Exception as e:
                print(f"ERROR: Could not find user by ID {user_id}: {e}")

        if not target_user:
            print("ERROR: Authentication failed for Apple token save")
            return Response({"error": "User session missing or invalid user_id"}, status=status.HTTP_401_UNAUTHORIZED)

        try:
            from apps.integrations.models import UserIntegration
            
            # Save the tokens
            integration, created = UserIntegration.objects.update_or_create(
                user=target_user,
                platform='apple',
                defaults={
                    'access_token': token,
                    'refresh_token': dev_token,
                    'expires_at': timezone.now() + timedelta(days=180)
                }
            )
            print(f"SUCCESS: Apple integration saved for user {target_user.id}")
            return Response({"status": "success"})
        except Exception as e:
            print(f"ERROR: AppleMusicTokenView save failed: {e}")
            return Response({"error": str(e)}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


class AppleAuthPageView(APIView):
    permission_classes = [AllowAny]

    def get(self, request):
        from django.shortcuts import render
        from apps.integrations.utils import generate_apple_music_token
        
        user_id = request.query_params.get('user_id')
        
        # FAIL FAST: If we have no user session and no user_id, we can't save the token later.
        if not request.user.is_authenticated and not user_id:
            print("ERROR: AppleAuthPageView called without user_id or active session!")
            return HttpResponse("""
                <html>
                <head><title>Authentication Error</title></head>
                <body style="background:#000;color:#fff;display:flex;align-items:center;justify-content:center;height:100vh;font-family:sans-serif;text-align:center;">
                    <div>
                        <h1 style="color:#ffcc00;">⚠️ Session Missing</h1>
                        <p>We couldn't identify your Tune Tournament account.</p>
                        <p>Please close this window and try connecting again from the app.</p>
                        <button onclick="window.close()" style="background:#fff;color:#000;border:none;padding:10px 20px;border-radius:20px;margin-top:20px;cursor:pointer;">Close Window</button>
                    </div>
                </body>
                </html>
            """, status=401)

        # CRITICAL: Determine exact origin for JWT claim
        # Check for proxy headers first (for production behind reverse proxy like Render)
        forwarded_proto = request.META.get('HTTP_X_FORWARDED_PROTO', '')
        forwarded_host = request.META.get('HTTP_X_FORWARDED_HOST', '')
        
        if forwarded_proto and forwarded_host:
            scheme = forwarded_proto
            host = forwarded_host.split(',')[0].strip()
        else:
            scheme = 'https' if request.is_secure() else 'http'
            host = request.get_host()
        
        # Strip standard ports to prevent Apple from rejecting the origin
        if ':' in host:
            domain, port = host.split(':', 1)
            if (scheme == 'https' and port == '443') or (scheme == 'http' and port == '80'):
                host = domain

        request_origin = f"{scheme}://{host}"
        
        print(f"DEBUG: AppleAuthPageView")
        print(f"  - is_secure: {request.is_secure()}")
        print(f"  - X-Forwarded-Proto: {forwarded_proto}")
        print(f"  - X-Forwarded-Host: {forwarded_host}")
        print(f"  - Final Origin: {request_origin}")
        print(f"  - User ID: {user_id}")
        
        # Generate token with correct origin
        developer_token = generate_apple_music_token(
            request_origin=request_origin,
            bundle_id=getattr(settings, 'APPLE_MUSIC_BUNDLE_ID', None)
        )
        
        if not developer_token:
            print("ERROR: Failed to generate developer token!")
            return HttpResponse("""
                <html>
                <head><title>Configuration Error</title></head>
                <body style="background:#000;color:#fff;display:flex;align-items:center;justify-content:center;height:100vh;font-family:sans-serif;">
                    <div style="text-align:center;">
                        <h1 style="color:#ff5555;">⚠️ Configuration Error</h1>
                        <p>Failed to generate Apple Music developer token.</p>
                        <p>Please check server logs and Apple Music credentials.</p>
                    </div>
                </body>
                </html>
            """, status=500)
            
        return render(request, 'apple_auth.html', {
            'developer_token': developer_token,
            'user_id': user_id,
            'bundle_id': getattr(settings, 'APPLE_MUSIC_BUNDLE_ID', ''),
            'apple_music_id': getattr(settings, 'APPLE_MUSIC_ID', ''),
            'request_origin': request_origin,
        })


class AppleAuthSuccessView(APIView):
    permission_classes = [AllowAny]

    def get(self, request):
        return HttpResponse("""
<!DOCTYPE html>
<html>
<head>
    <title>Apple Music Connected</title>
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            background: #000; color: white;
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
            display: flex; align-items: center; justify-content: center;
            min-height: 100vh; padding: 20px;
        }
        .card {
            text-align: center; padding: 48px 32px;
            background: #1c1c1e; border-radius: 30px;
            max-width: 340px; width: 100%;
            box-shadow: 0 20px 60px rgba(0,0,0,0.5);
            animation: pop 0.4s cubic-bezier(0.34, 1.56, 0.64, 1) both;
        }
        @keyframes pop { from { transform: scale(0.8); opacity: 0; } to { transform: scale(1); opacity: 1; } }
        .check {
            width: 72px; height: 72px; background: #34c759;
            border-radius: 50%; display: flex; align-items: center;
            justify-content: center; margin: 0 auto 24px;
            font-size: 36px;
        }
        h1 { font-size: 24px; font-weight: 700; margin-bottom: 12px; }
        p { color: #8e8e93; font-size: 15px; line-height: 1.5; margin-bottom: 28px; }
        .btn {
            background: #34c759; color: white; border: none;
            padding: 14px 28px; font-size: 16px; font-weight: 600;
            border-radius: 50px; cursor: pointer; width: 100%;
        }
        .btn:hover { background: #30d158; }
    </style>
</head>
<body>
    <div class="card">
        <div class="check">✓</div>
        <h1>Apple Music Connected!</h1>
        <p>Your library has been linked to Tune Tournament. You can now import your playlists and songs.</p>
        <button class="btn" onclick="closeOrRedirect()">Return to App</button>
    </div>
    <script>
        try {
            if (window.opener) {
                window.opener.postMessage({ type: 'APPLE_MUSIC_AUTH_SUCCESS' }, '*');
                setTimeout(() => window.close(), 500);
            }
        } catch(e) {}

        function closeOrRedirect() {
            window.location.href = 'tunetornament://';
            if (window.opener) {
                setTimeout(() => window.close(), 500);
            } else {
                document.querySelector('p').innerText = 'You can now close this window and return to the app.';
                document.querySelector('.btn').style.display = 'none';
            }
        }
    </script>
</body>
</html>
""", content_type='text/html')


# Removed AppleMusicCallbackView - using simplified frontend flow in apple_auth.html

class ReExportPlaylistView(APIView):
    def post(self, request):
        platform = request.data.get('platform')
        song_ids = request.data.get('song_ids', [])
        playlist_name = request.data.get('playlist_name', 'Tunetornament Export')
        playlist_description = request.data.get('playlist_description', '')

        if not platform or not song_ids:
            return Response({"error": "Platform and song_ids are required"}, status=status.HTTP_400_BAD_REQUEST)

        if platform == 'spotify':
            service = SpotifyService()
        elif platform == 'apple':
            service = AppleMusicService()
        else:
            return Response({"error": "Unsupported platform"}, status=status.HTTP_400_BAD_REQUEST)

        try:
            result = service.create_playlist(
                request.user,
                song_ids=song_ids,
                playlist_name=playlist_name,
                playlist_description=playlist_description
            )
            return Response(result)
        except Exception as e:
            print(f"ReExportPlaylistView error: {e}")
            return Response({"error": str(e)}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


class IntegrationPlaylistsView(APIView):
    def get(self, request):
        platform = request.query_params.get('platform')
        if not platform:
            return Response({"error": "Platform required"}, status=status.HTTP_400_BAD_REQUEST)

        print(f"DEBUG: IntegrationPlaylistsView platform={platform} user={request.user.id}")

        if platform == 'spotify':
            service = SpotifyService()
        elif platform == 'apple':
            service = AppleMusicService()
        else:
            print("DEBUG: Unsupported platform")
            return Response({"error": "Unsupported platform"}, status=status.HTTP_400_BAD_REQUEST)

        if platform == 'spotify':
            exists = UserIntegration.objects.filter(user=request.user, platform='spotify').exists()
            print(f"DEBUG: Spotify integration exists for user {request.user.id}: {exists}")
            if not exists:
                print("DEBUG: Returning Integration Required 400")
                # FIX: pass state=user_id so Spotify callback can identify the user
                return Response(
                    {
                        "error": "Integration required",
                        "authorization_url": service.get_auth_url(state=str(request.user.id)),
                        "code": "integration_required"
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )
        elif platform == 'apple':
            integration = UserIntegration.objects.filter(user=request.user, platform='apple').first()
            print(f"DEBUG: Apple integration for user {request.user.id}: {'exists' if integration else 'not found'}")
            if not integration:
                print(f"DEBUG: Returning Integration Required 400 for user {request.user.id}")
                return Response(
                    {
                        "error": "Integration required",
                        "authorization_url": service.get_auth_url(user_id=request.user.id),
                        "code": "integration_required",
                        "platform": platform,
                        "user_id": request.user.id
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )

        token = service.get_access_token(user=request.user)
        if not token:
            print("DEBUG: No token available (Integration token invalid)")
            # FIX: pass state=user_id for Spotify auth URL here too
            auth_url = (
                service.get_auth_url(state=str(request.user.id))
                if platform == 'spotify'
                else service.get_auth_url(user_id=request.user.id)
            )
            return Response(
                {"error": "Integration token invalid", "authorization_url": auth_url, "code": "integration_token_invalid"},
                status=status.HTTP_400_BAD_REQUEST
            )

        try:
            playlists = service.get_playlists(request.user)
            return Response(playlists)
        except Exception as e:
            print(f"Error fetching playlists: {e}")
            error_str = str(e).lower()
            if "rate limit" in error_str or "service is busy" in error_str:
                return Response(
                    {"error": str(e), "code": "rate_limit_exceeded"},
                    status=status.HTTP_429_TOO_MANY_REQUESTS
                )

            return Response(
                {"error": "Token expired or invalid", "code": "integration_token_expired"},
                status=status.HTTP_400_BAD_REQUEST
            )


class IntegrationSongsView(APIView):
    def get(self, request):
        platform = request.query_params.get('platform')
        if not platform:
            return Response({"error": "Platform required"}, status=status.HTTP_400_BAD_REQUEST)

        if platform == 'spotify':
            service = SpotifyService()
        elif platform == 'apple':
            service = AppleMusicService()
        else:
            return Response({"error": "Unsupported platform"}, status=status.HTTP_400_BAD_REQUEST)

        if platform == 'spotify':
            if not UserIntegration.objects.filter(user=request.user, platform='spotify').exists():
                # FIX: include state=user_id so callback can identify the user
                return Response(
                    {
                        "error": "Integration required",
                        "authorization_url": service.get_auth_url(state=str(request.user.id)),
                        "code": "integration_required"
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )
        elif platform == 'apple':
            if not UserIntegration.objects.filter(user=request.user, platform='apple').exists():
                return Response(
                    {
                        "error": "Integration required",
                        "authorization_url": service.get_auth_url(user_id=request.user.id),
                        "code": "integration_required"
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )

        token = service.get_access_token(user=request.user)
        if not token:
            # FIX: include state=user_id for Spotify
            auth_url = (
                service.get_auth_url(state=str(request.user.id))
                if platform == 'spotify'
                else service.get_auth_url(user_id=request.user.id)
            )
            return Response(
                {"error": "Integration token invalid", "authorization_url": auth_url, "code": "integration_token_invalid"},
                status=status.HTTP_400_BAD_REQUEST
            )

        try:
            print(f"Fetching songs for user {request.user.id} from {platform}")

            playlist_id = request.query_params.get('playlist_id')
            if playlist_id == 'top_tracks':
                print("Fetching top tracks")
                songs = service.get_top_tracks(user=request.user)
            elif playlist_id and playlist_id != 'library':
                print(f"Fetching songs from playlist: {playlist_id}")
                songs = service.get_playlist_songs(user=request.user, playlist_id=playlist_id)
            else:
                print("Fetching library songs")
                songs = service.get_library_songs(user=request.user)

            print(f"IntegrationSongsView: Found {len(songs)} songs")
            return Response(songs)
        except Exception as e:
            import traceback
            error_traceback = traceback.format_exc()
            print(f"IntegrationSongsView Error: {e}")

            error_str = str(e)

            if "integration_required" in error_str:
                auth_url = (
                    service.get_auth_url(user_id=request.user.id)
                    if platform == 'apple'
                    else service.get_auth_url(state=str(request.user.id))
                )
                return Response(
                    {"error": "Integration required", "authorization_url": auth_url, "code": "integration_required"},
                    status=status.HTTP_400_BAD_REQUEST
                )

            if "Insufficient client scope" in error_str:
                print("Detected Insufficient Scope. Forcing re-authorization.")
                return Response(
                    {
                        "error": "Your connection lacks necessary permissions. Please re-authorize.",
                        "authorization_url": service.get_auth_url(state=str(request.user.id)),
                        "code": "integration_token_invalid"
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )

            if "Authentication Error" in error_str or "401" in error_str or "403" in error_str:
                if platform == 'spotify':
                    try:
                        print("Verifying Spotify token validity via v1/me...")
                        spotify_user_response = requests.get(
                            "https://api.spotify.com/v1/me",
                            headers={"Authorization": f"Bearer {token}"}
                        )
                        if spotify_user_response.status_code == 200:
                            print("Token is valid. Returning 403 Forbidden for specific item.")
                            return Response(
                                {"error": "This playlist is restricted or inaccessible by the API. Try 'Liked Songs' instead.", "code": "item_forbidden"},
                                status=status.HTTP_403_FORBIDDEN
                            )
                    except Exception:
                        pass
                else:
                    print(f"Apple Music auth error for user {request.user.id}: {error_str}")
                    is_dev_token_error = "unauthorized" in error_str.lower() or "developer token" in error_str.lower()

                    if not is_dev_token_error:
                        print(f"Deleting likely stale Apple integration for user {request.user.id}")
                        UserIntegration.objects.filter(user=request.user, platform='apple').delete()

                    return Response(
                        {
                            "error": "Apple Music connection error. Please re-authorize.",
                            "authorization_url": service.get_auth_url(user_id=request.user.id),
                            "code": "integration_required"
                        },
                        status=status.HTTP_400_BAD_REQUEST
                    )

                return Response(
                    {
                        "error": "Integration token invalid",
                        "authorization_url": service.get_auth_url(state=str(request.user.id)),
                        "code": "integration_token_invalid"
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )

            return Response({"error": str(e), "traceback": error_traceback}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


class IntegrationSearchView(APIView):
    def get(self, request):
        platform = request.query_params.get('platform')
        query = request.query_params.get('query')
        
        if not platform or not query:
            return Response({"error": "Platform and query required"}, status=status.HTTP_400_BAD_REQUEST)
        
        if platform == 'spotify':
            service = SpotifyService()
        elif platform == 'apple':
            service = AppleMusicService()
        else:
            return Response({"error": "Unsupported platform"}, status=status.HTTP_400_BAD_REQUEST)
        
        if not service.get_access_token():
            return Response({
                "error": "not_authorized", 
                "message": f"Server configuration error for {platform}. Admin must check API keys."
            }, status=status.HTTP_401_UNAUTHORIZED)
            
        try:
            songs = service.search_tracks(query)
            
            normalized_songs = []
            for s in songs:
                s_norm = s.copy()
                if 'cover_url' not in s_norm and 'cover_image' in s_norm:
                    s_norm['cover_url'] = s_norm['cover_image']
                
                if 'audio_url' not in s_norm and 'preview_url' in s_norm:
                    s_norm['audio_url'] = s_norm['preview_url']

                if 'external_id' in s_norm and 'id' not in s_norm:
                    s_norm['id'] = s_norm['external_id']
                    
                normalized_songs.append(s_norm)

            serializer = ExternalSongSerializer(normalized_songs, many=True)
            return Response(serializer.data)
        except Exception as e:
            return Response({"error": str(e)}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


class UserIntegrationsView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        integrations = UserIntegration.objects.filter(user=request.user)
        connected_platforms = [integ.platform for integ in integrations]
        
        results = [
            {
                "platform": "spotify",
                "name": "Spotify",
                "is_connected": "spotify" in connected_platforms,
                "icon_url": "assets/images/import_2_spotify.png"
            },
            {
                "platform": "apple",
                "name": "Apple Music",
                "is_connected": "apple" in connected_platforms,
                "icon_url": "assets/images/import_2_apple.png"
            }
        ]
        return Response(results)



class DisconnectIntegrationView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        platform = request.data.get('platform')
        if not platform:
            return Response({"error": "Platform required"}, status=status.HTTP_400_BAD_REQUEST)
        
        try:
            integration = UserIntegration.objects.get(user=request.user, platform=platform)
            integration.delete()
            return Response({"status": "success", "message": f"Disconnected from {platform}"})
        except UserIntegration.DoesNotExist:
            return Response({"error": "Integration not found"}, status=status.HTTP_404_NOT_FOUND)


class AppleMusicDebugView(APIView):
    """
    Debug view to test Apple Music integration, mirroring the Node.js flow.
    """
    permission_classes = [AllowAny]

    def get(self, request):
        from django.shortcuts import render
        from apps.integrations.utils import generate_apple_music_token
        
        # Determine origin for JWT
        scheme = 'https' if request.is_secure() or request.META.get('HTTP_X_FORWARDED_PROTO') == 'https' else 'http'
        host = request.get_host()
        request_origin = f"{scheme}://{host}"
        
        developer_token = generate_apple_music_token(request_origin=request_origin)
        
        return render(request, 'apple_test.html', {
            'developer_token': developer_token,
            'user': request.user
        })