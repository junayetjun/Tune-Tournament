from django.db import models
from django.conf import settings
from apps.music.models import Song

class Match(models.Model):
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    song_a = models.ForeignKey(Song, related_name='matches_a', on_delete=models.CASCADE)
    song_b = models.ForeignKey(Song, related_name='matches_b', on_delete=models.CASCADE)
    winner = models.ForeignKey(Song, related_name='matches_won', on_delete=models.CASCADE, null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        verbose_name_plural = "Matches"

    def __str__(self):
        return f"{self.song_a.title} vs {self.song_b.title} (Winner: {self.winner.title if self.winner else 'None'})"

class RatingHistory(models.Model):
    song = models.ForeignKey(Song, on_delete=models.CASCADE, related_name='rating_history')
    old_score = models.FloatField()
    new_score = models.FloatField()
    match = models.ForeignKey(Match, on_delete=models.CASCADE)
    created_at = models.DateTimeField(auto_now_add=True)
