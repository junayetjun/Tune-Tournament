from django.core.management.base import BaseCommand
from apps.music.models import Song, UserSongLibrary
from apps.users.models import User
from django.db import transaction


class Command(BaseCommand):
    help = 'Add all demo songs to all users\' libraries'

    def handle(self, *args, **options):
        # Get all demo songs
        demo_songs = Song.objects.filter(external_id__startswith='demo_')
        
        if not demo_songs.exists():
            self.stdout.write(self.style.ERROR('No demo songs found. Run load_demo_songs first.'))
            return
        
        # Get all users
        users = User.objects.all()
        
        if not users.exists():
            self.stdout.write(self.style.ERROR('No users found in the database.'))
            return
        
        total_added = 0
        
        with transaction.atomic():
            for user in users:
                added_count = 0
                for song in demo_songs:
                    library_entry, created = UserSongLibrary.objects.get_or_create(
                        user=user,
                        song=song
                    )
                    if created:
                        added_count += 1
                        total_added += 1
                
                self.stdout.write(f'Added {added_count} songs to {user.email}\'s library')
        
        self.stdout.write(self.style.SUCCESS(f'\n✓ Successfully added {total_added} songs to {users.count()} user(s)'))
        self.stdout.write(self.style.SUCCESS(f'Total demo songs available: {demo_songs.count()}'))
