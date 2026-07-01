from django.contrib import admin
from .models import Song, UserSongLibrary

@admin.register(Song)
class SongAdmin(admin.ModelAdmin):
    list_display = ('title', 'artist', 'album', 'source_platform', 'rating_score')
    list_filter = ('source_platform',)
    search_fields = ('title', 'artist', 'album')

@admin.register(UserSongLibrary)
class UserSongLibraryAdmin(admin.ModelAdmin):
    list_display = ('user', 'song', 'imported_at')
    list_filter = ('user', 'imported_at')
