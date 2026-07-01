from django.core.management.base import BaseCommand
from django.contrib.auth import get_user_model
from apps.music.models import Song, UserSongLibrary
from apps.tournaments.models import Match
import random

User = get_user_model()

class Command(BaseCommand):
    help = 'Seeds the database with demo data'

    def handle(self, *args, **kwargs):
        self.stdout.write('Seeding data...')

        # 1. Create Demo User
        user, created = User.objects.get_or_create(
            email='demo@example.com',
            defaults={
                'first_name': 'Demo',
                'last_name': 'User',
                'is_staff': True,
                'is_superuser': True
            }
        )
        if created:
            user.set_password('demo1234')
            user.save()
            self.stdout.write(self.style.SUCCESS('Created demo user: demo@example.com / demo1234'))

        # 2. Create Demo Songs
        songs_data = [
            {"title": "Bohemian Rhapsody", "artist": "Queen", "album": "A Night at the Opera", "duration_ms": 354000, "platform": "spotify", "ext_id": "s1"},
            {"title": "Blinding Lights", "artist": "The Weeknd", "album": "After Hours", "duration_ms": 200000, "platform": "spotify", "ext_id": "s2"},
            {"title": "Shape of You", "artist": "Ed Sheeran", "album": "÷", "duration_ms": 233000, "platform": "apple", "ext_id": "a1"},
            {"title": "Levitating", "artist": "Dua Lipa", "album": "Future Nostalgia", "duration_ms": 203000, "platform": "spotify", "ext_id": "s3"},
            {"title": "Stay", "artist": "The Kid LAROI & Justin Bieber", "album": "F*CK LOVE 3", "duration_ms": 141000, "platform": "apple", "ext_id": "a2"},
            {"title": "Rolling in the Deep", "artist": "Adele", "album": "21", "duration_ms": 228000, "platform": "spotify", "ext_id": "s4"},
            {"title": "Hotel California", "artist": "Eagles", "album": "Hotel California", "duration_ms": 391000, "platform": "apple", "ext_id": "a3"},
            {"title": "Smells Like Teen Spirit", "artist": "Nirvana", "album": "Nevermind", "duration_ms": 301000, "platform": "spotify", "ext_id": "s5"},
        ]

        for s in songs_data:
            song, _ = Song.objects.get_or_create(
                external_id=s['ext_id'],
                source_platform=s['platform'],
                defaults={
                    'title': s['title'],
                    'artist': s['artist'],
                    'album': s['album'],
                    'duration_ms': s['duration_ms'],
                    'rating_score': random.uniform(1000, 1500)
                }
            )
            
            # Add to user library
            UserSongLibrary.objects.get_or_create(user=user, song=song)

        self.stdout.write(self.style.SUCCESS(f'Successfully seeded {len(songs_data)} songs into demo library.'))

        # 3. Create some fake match history
        all_songs = list(Song.objects.all())
        if len(all_songs) >= 2:
            for _ in range(5):
                s1, s2 = random.sample(all_songs, 2)
                winner = random.choice([s1, s2])
                Match.objects.create(user=user, song_a=s1, song_b=s2, winner=winner)
        
        self.stdout.write(self.style.SUCCESS('Seeding complete!'))
