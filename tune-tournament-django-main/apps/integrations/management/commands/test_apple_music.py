from django.core.management.base import BaseCommand
from apps.integrations.utils import generate_apple_music_token
import requests
import os

class Command(BaseCommand):
    help = 'Test Apple Music Integration'

    def handle(self, *args, **options):
        self.stdout.write("Testing Apple Music Token Generation...")
        token = generate_apple_music_token()
        
        if not token:
            self.stderr.write(self.style.ERROR("Failed to generate token. Check your .env and .p8 file path."))
            return

        self.stdout.write(self.style.SUCCESS("Token generated successfully!"))
        self.stdout.write(f"Token: {token[:20]}...")

        self.stdout.write("\nTesting Catalog Search (Catalog access)...")
        headers = {"Authorization": f"Bearer {token}"}
        url = "https://api.music.apple.com/v1/catalog/us/search"
        params = {"term": "Michael Jackson", "types": "songs", "limit": 1}
        
        try:
            response = requests.get(url, headers=headers, params=params, timeout=10)
            if response.status_code == 200:
                self.stdout.write(self.style.SUCCESS("API Call Successful! Catalog access is working."))
                data = response.json()
                song = data.get('results', {}).get('songs', {}).get('data', [])[0]
                self.stdout.write(f"Found: {song['attributes']['name']} by {song['attributes']['artistName']}\n")
            else:
                self.stderr.write(self.style.ERROR(f"API Call Failed with status {response.status_code}"))
                self.stderr.write(f"Response: {response.text}")
                self.stdout.write("\nCommon 401 causes for Apple Music:")
                self.stdout.write("1. Music API key not enabled in Developer Portal.")
                self.stdout.write("2. Incorrect Team ID or Key ID.")
                self.stdout.write("3. Bundle ID mismatch (if it was specified as an origin).")
        except Exception as e:
            self.stderr.write(self.style.ERROR(f"Error: {str(e)}"))
