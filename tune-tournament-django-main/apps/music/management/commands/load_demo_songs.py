from django.core.management.base import BaseCommand
from apps.music.models import Song, UserSongLibrary
from apps.users.models import User
from django.db import transaction


class Command(BaseCommand):
    help = 'Load demo songs from free music sources into the database'

    def add_arguments(self, parser):
        parser.add_argument(
            '--user-email',
            type=str,
            help='Email of the user to add songs to their library',
        )

    def handle(self, *args, **options):
        # Demo songs from various free music sources
        demo_songs = [
            {
                'title': 'SoundHelix Song 1',
                'artist': 'SoundHelix',
                'album': 'Demo Collection',
                'duration_ms': 348000,
                'source_platform': 'spotify',
                'external_id': 'demo_soundhelix_1',
                'audio_url': 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3',
                'cover_image_url': 'https://picsum.photos/seed/music1/300/300',
            },
            {
                'title': 'SoundHelix Song 2',
                'artist': 'SoundHelix',
                'album': 'Demo Collection',
                'duration_ms': 312000,
                'source_platform': 'spotify',
                'external_id': 'demo_soundhelix_2',
                'audio_url': 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-2.mp3',
                'cover_image_url': 'https://picsum.photos/seed/music2/300/300',
            },
            {
                'title': 'SoundHelix Song 3',
                'artist': 'SoundHelix',
                'album': 'Demo Collection',
                'duration_ms': 298000,
                'source_platform': 'spotify',
                'external_id': 'demo_soundhelix_3',
                'audio_url': 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-3.mp3',
                'cover_image_url': 'https://picsum.photos/seed/music3/300/300',
            },
            {
                'title': 'SoundHelix Song 4',
                'artist': 'SoundHelix',
                'album': 'Demo Collection',
                'duration_ms': 276000,
                'source_platform': 'spotify',
                'external_id': 'demo_soundhelix_4',
                'audio_url': 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-4.mp3',
                'cover_image_url': 'https://picsum.photos/seed/music4/300/300',
            },
            {
                'title': 'SoundHelix Song 5',
                'artist': 'SoundHelix',
                'album': 'Demo Collection',
                'duration_ms': 289000,
                'source_platform': 'spotify',
                'external_id': 'demo_soundhelix_5',
                'audio_url': 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-5.mp3',
                'cover_image_url': 'https://picsum.photos/seed/music5/300/300',
            },
            {
                'title': 'SoundHelix Song 6',
                'artist': 'SoundHelix',
                'album': 'Demo Collection',
                'duration_ms': 325000,
                'source_platform': 'apple',
                'external_id': 'demo_soundhelix_6',
                'audio_url': 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-6.mp3',
                'cover_image_url': 'https://picsum.photos/seed/music6/300/300',
            },
            {
                'title': 'SoundHelix Song 7',
                'artist': 'SoundHelix',
                'album': 'Demo Collection',
                'duration_ms': 301000,
                'source_platform': 'apple',
                'external_id': 'demo_soundhelix_7',
                'audio_url': 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-7.mp3',
                'cover_image_url': 'https://picsum.photos/seed/music7/300/300',
            },
            {
                'title': 'SoundHelix Song 8',
                'artist': 'SoundHelix',
                'album': 'Demo Collection',
                'duration_ms': 318000,
                'source_platform': 'apple',
                'external_id': 'demo_soundhelix_8',
                'audio_url': 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-8.mp3',
                'cover_image_url': 'https://picsum.photos/seed/music8/300/300',
            },
            {
                'title': 'Bensound Ukulele',
                'artist': 'Bensound',
                'album': 'Royalty Free Music',
                'duration_ms': 146000,
                'source_platform': 'spotify',
                'external_id': 'demo_bensound_ukulele',
                'audio_url': 'https://www.bensound.com/bensound-music/bensound-ukulele.mp3',
                'cover_image_url': 'https://picsum.photos/seed/ukulele/300/300',
            },
            {
                'title': 'Bensound Summer',
                'artist': 'Bensound',
                'album': 'Royalty Free Music',
                'duration_ms': 142000,
                'source_platform': 'spotify',
                'external_id': 'demo_bensound_summer',
                'audio_url': 'https://www.bensound.com/bensound-music/bensound-summer.mp3',
                'cover_image_url': 'https://picsum.photos/seed/summer/300/300',
            },
            {
                'title': 'Bensound Sunny',
                'artist': 'Bensound',
                'album': 'Royalty Free Music',
                'duration_ms': 134000,
                'source_platform': 'apple',
                'external_id': 'demo_bensound_sunny',
                'audio_url': 'https://www.bensound.com/bensound-music/bensound-sunny.mp3',
                'cover_image_url': 'https://picsum.photos/seed/sunny/300/300',
            },
            {
                'title': 'Bensound Acoustic Breeze',
                'artist': 'Bensound',
                'album': 'Royalty Free Music',
                'duration_ms': 157000,
                'source_platform': 'apple',
                'external_id': 'demo_bensound_acoustic',
                'audio_url': 'https://www.bensound.com/bensound-music/bensound-acousticbreeze.mp3',
                'cover_image_url': 'https://picsum.photos/seed/acoustic/300/300',
            },
            {
                'title': 'Bensound Creative Minds',
                'artist': 'Bensound',
                'album': 'Royalty Free Music',
                'duration_ms': 145000,
                'source_platform': 'spotify',
                'external_id': 'demo_bensound_creative',
                'audio_url': 'https://www.bensound.com/bensound-music/bensound-creativeminds.mp3',
                'cover_image_url': 'https://picsum.photos/seed/creative/300/300',
            },
            {
                'title': 'Bensound Happy Rock',
                'artist': 'Bensound',
                'album': 'Royalty Free Music',
                'duration_ms': 111000,
                'source_platform': 'apple',
                'external_id': 'demo_bensound_happyrock',
                'audio_url': 'https://www.bensound.com/bensound-music/bensound-happyrock.mp3',
                'cover_image_url': 'https://picsum.photos/seed/happyrock/300/300',
            },
            {
                'title': 'Bensound Jazz Comedy',
                'artist': 'Bensound',
                'album': 'Royalty Free Music',
                'duration_ms': 121000,
                'source_platform': 'spotify',
                'external_id': 'demo_bensound_jazzcomedy',
                'audio_url': 'https://www.bensound.com/bensound-music/bensound-jazzcomedy.mp3',
                'cover_image_url': 'https://picsum.photos/seed/jazzcomedy/300/300',
            },
        ]

        user_email = options.get('user_email')
        user = None
        
        if user_email:
            try:
                user = User.objects.get(email=user_email)
                self.stdout.write(self.style.SUCCESS(f'Found user: {user.email}'))
            except User.DoesNotExist:
                self.stdout.write(self.style.ERROR(f'User with email {user_email} not found'))
                return

        created_count = 0
        updated_count = 0
        library_added_count = 0

        with transaction.atomic():
            for song_data in demo_songs:
                song, created = Song.objects.update_or_create(
                    source_platform=song_data['source_platform'],
                    external_id=song_data['external_id'],
                    defaults={
                        'title': song_data['title'],
                        'artist': song_data['artist'],
                        'album': song_data['album'],
                        'duration_ms': song_data['duration_ms'],
                        'audio_url': song_data['audio_url'],
                        'cover_image_url': song_data['cover_image_url'],
                    }
                )
                
                if created:
                    created_count += 1
                    self.stdout.write(f'Created: {song.title} by {song.artist}')
                else:
                    updated_count += 1
                    self.stdout.write(f'Updated: {song.title} by {song.artist}')
                
                # Add to user's library if user is specified
                if user:
                    library_entry, lib_created = UserSongLibrary.objects.get_or_create(
                        user=user,
                        song=song
                    )
                    if lib_created:
                        library_added_count += 1

        self.stdout.write(self.style.SUCCESS(f'\n✓ Successfully processed {len(demo_songs)} demo songs'))
        self.stdout.write(self.style.SUCCESS(f'  - Created: {created_count}'))
        self.stdout.write(self.style.SUCCESS(f'  - Updated: {updated_count}'))
        
        if user:
            self.stdout.write(self.style.SUCCESS(f'  - Added to {user.email}\'s library: {library_added_count}'))
            self.stdout.write(self.style.SUCCESS(f'\nYou can now play these songs in your app!'))
        else:
            self.stdout.write(self.style.WARNING(f'\nTo add these songs to a user\'s library, run:'))
            self.stdout.write(self.style.WARNING(f'python manage.py load_demo_songs --user-email=your@email.com'))
