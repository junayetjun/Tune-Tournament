from django.contrib import admin
from .models import Match, RatingHistory

@admin.register(Match)
class MatchAdmin(admin.ModelAdmin):
    list_display = ('user', 'song_a', 'song_b', 'winner', 'created_at')
    list_filter = ('created_at',)

@admin.register(RatingHistory)
class RatingHistoryAdmin(admin.ModelAdmin):
    list_display = ('song', 'old_score', 'new_score', 'match', 'created_at')
