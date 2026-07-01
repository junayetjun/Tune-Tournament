# Tune-Tornament-Django\apps\integrations\utils.py

import time
import jwt
from django.conf import settings
import os

def generate_apple_music_token(request_origin=None, bundle_id=None):
    """
    Generates a developer token for Apple Music API with proper claims.
    
    CRITICAL for MusicKit JS Web:
    - 'origin' claim MUST be an ARRAY containing all allowed base origins (no trailing slashes)
    - 'sub' claim should be the MusicKit Identifier (often starting with 'media.') or your Bundle ID
    - 'iss' is your Team ID
    - 'kid' in header is your Key ID
    """
    key_id = settings.APPLE_MUSIC_KEY_ID
    team_id = settings.APPLE_MUSIC_TEAM_ID
    p8_path = settings.APPLE_MUSIC_P8_PATH
    
    # Use APPLE_MUSIC_ID (media ID) for 'sub' claim - this is CRITICAL for web
    media_id = getattr(settings, 'APPLE_MUSIC_ID', None)
    bundle_id = bundle_id or getattr(settings, 'APPLE_MUSIC_BUNDLE_ID', None)
    
    # If p8_path is relative, make it absolute
    if not os.path.isabs(p8_path):
        p8_path = os.path.join(settings.BASE_DIR, p8_path)

    print(f"DEBUG: Apple JWT Generation Started")
    print(f"  - KeyID: {key_id}")
    print(f"  - TeamID: {team_id}")
    print(f"  - Media ID (sub): {media_id}")
    print(f"  - Bundle ID: {bundle_id}")
    print(f"  - P8 Path: {p8_path}")
    print(f"  - Request Origin (input): {request_origin}")

    if not all([key_id, team_id, os.path.exists(p8_path)]):
        print(f"ERROR: Missing Apple Music Config!")
        return None

    try:
        with open(p8_path, 'r') as f:
            secret = f.read().strip()

        if not secret or '-----BEGIN PRIVATE KEY-----' not in secret:
            print("ERROR: Apple Music P8 file is empty or invalid")
            return None

        now = int(time.time())
        # Simplified payload for MusicKit JS v1 compatibility (matching Node.js project)
        payload = {
            'iss': team_id,          # Issuer: Team ID
            'iat': now,               # Issued at
            'exp': now + (180 * 24 * 60 * 60), # 180 days expiry (approx. 6 months)
        }
        
        # Add 'sub' (subject) claim - CRITICAL for many MusicKit features
        # Usually this is the Developer ID (Team ID) or Client ID
        # Apple's docs recommend using the Team ID as sub if not using a specific App ID
        if media_id:
            payload['sub'] = media_id
        elif team_id:
            payload['sub'] = team_id

        # Add 'origin' claim for production (Render) support - CRITICAL for public domains
        if request_origin:
            payload['origin'] = [request_origin.rstrip('/')]
            
        # Header MUST include 'kid' (Key ID)
        headers = {
            'alg': 'ES256',
            'kid': key_id,
        }
        
        # Encode the token
        token = jwt.encode(payload, secret, algorithm='ES256', headers=headers)
        
        # PyJWT 2.0+ returns string, older versions return bytes
        if isinstance(token, bytes):
            token = token.decode('utf-8')

        print(f"DEBUG: Apple Developer Token Generated (Len: {len(token)})")
        return token
        
    except Exception as e:
        print(f"ERROR: Failed to generate Apple Music Token: {e}")
        return None