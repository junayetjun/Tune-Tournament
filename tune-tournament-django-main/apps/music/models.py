from django.db import models
from django.conf import settings

class Song(models.Model):
    PLATFORM_CHOICES = [
        ('spotify', 'Spotify'),
        ('apple', 'Apple Music'),
    ]

    title = models.CharField(max_length=255)
    artist = models.CharField(max_length=255)
    album = models.CharField(max_length=255, null=True, blank=True)
    duration_ms = models.PositiveIntegerField(help_text="Duration in milliseconds")
    source_platform = models.CharField(max_length=20, choices=PLATFORM_CHOICES)
    external_id = models.CharField(max_length=255, help_text="ID from the source platform")
    year = models.PositiveIntegerField(default=0)
    genre = models.CharField(max_length=100, default='Unknown')
    
    audio_url = models.URLField(max_length=500, null=True, blank=True, help_text="URL to audio preview or file")
    audio_file = models.FileField(upload_to='songs/audio/', null=True, blank=True)
    cover_image_url = models.URLField(max_length=500, null=True, blank=True)

    # Global ranking score for the tournament
    rating_score = models.FloatField(default=1000.0) 
    wins = models.PositiveIntegerField(default=0)
    losses = models.PositiveIntegerField(default=0)
    
    # Review-based ranking fields
    review_count = models.PositiveIntegerField(default=0, help_text="Total number of user reviews")
    average_rating = models.FloatField(default=0.0, help_text="Average rating from all user reviews (0-5)")
    
    play_count = models.PositiveIntegerField(default=0)

    class Meta:
        unique_together = ('source_platform', 'external_id')
        indexes = [
            models.Index(fields=['title']),
            models.Index(fields=['artist']),
            models.Index(fields=['rating_score']),
        ]

    def __str__(self):
        return f"{self.title} - {self.artist}"

class UserSongLibrary(models.Model):
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='library')
    song = models.ForeignKey(Song, on_delete=models.CASCADE)
    imported_at = models.DateTimeField(auto_now_add=True)
    is_favorite = models.BooleanField(default=False)

    class Meta:
        unique_together = ('user', 'song')
        verbose_name_plural = "User Song Libraries"

    def __str__(self):
        return f"{self.user.email}'s library - {self.song.title}"

class SongReview(models.Model):
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='song_reviews')
    song = models.ForeignKey(Song, on_delete=models.CASCADE, related_name='reviews')
    rating = models.PositiveSmallIntegerField(help_text="Rating from 1 to 5 stars")
    feedback = models.TextField(blank=True, null=True, help_text="Optional text feedback")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        unique_together = ('user', 'song')
        verbose_name_plural = "Song Reviews"
        ordering = ['-created_at']

    def __str__(self):
        return f"{self.user.email}'s review of {self.song.title} - {self.rating} stars"


class ImportProgress(models.Model):
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    platform = models.CharField(max_length=20)
    total_songs = models.IntegerField(default=0)
    imported_songs = models.IntegerField(default=0)
    status = models.CharField(max_length=20, default='idle') # 'idle', 'importing', 'completed', 'failed'
    last_updated = models.DateTimeField(auto_now=True)

    class Meta:
        unique_together = ('user', 'platform')
        verbose_name_plural = "Import Progresses"

    def __str__(self):
        return f"{self.user.email} - {self.platform}: {self.imported_songs}/{self.total_songs} ({self.status})"
