from django.core.management.base import BaseCommand
from django.db.models import Avg, Count
from apps.music.models import Song, SongReview

class Command(BaseCommand):
    help = 'Recalculates review statistics for all songs'

    def handle(self, *args, **options):
        self.stdout.write('Recalculating song statistics...')
        
        songs = Song.objects.all()
        count = 0
        
        for song in songs:
            stats = SongReview.objects.filter(song=song).aggregate(
                count=Count('id'),
                avg_rating=Avg('rating')
            )
            
            review_count = stats['count'] or 0
            average_rating = stats['avg_rating'] or 0.0
            
            # Only update if changed
            if (song.review_count != review_count or 
                abs(song.average_rating - average_rating) > 0.01):
                
                song.review_count = review_count
                song.average_rating = average_rating
                song.rating_score = review_count * average_rating * 240
                song.save(update_fields=['review_count', 'average_rating', 'rating_score'])
                count += 1
                
        self.stdout.write(self.style.SUCCESS(f'Successfully updated statistics for {count} songs'))
