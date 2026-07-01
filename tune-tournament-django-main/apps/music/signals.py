from django.db.models.signals import post_save, post_delete
from django.dispatch import receiver
from django.db.models import Avg, Count
from .models import SongReview, Song


@receiver(post_save, sender=SongReview)
@receiver(post_delete, sender=SongReview)
def update_song_review_stats(sender, instance, **kwargs):
    """
    Update song's review statistics whenever a review is created, updated, or deleted.
    Calculates review_count, average_rating, and rating_score.
    """
    song = instance.song
    
    # Calculate review statistics
    stats = SongReview.objects.filter(song=song).aggregate(
        count=Count('id'),
        avg_rating=Avg('rating')
    )
    
    # Update song fields
    song.review_count = stats['count'] or 0
    song.average_rating = stats['avg_rating'] or 0.0
    
    # Calculate rating_score: review_count × average_rating × 240
    # This gives more weight to songs with more reviews
    # Max score: 100 reviews × 5.0 rating × 240 = 120,000
    song.rating_score = song.review_count * song.average_rating * 240
    
    song.save(update_fields=['review_count', 'average_rating', 'rating_score'])
