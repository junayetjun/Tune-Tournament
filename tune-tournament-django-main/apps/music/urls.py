from django.urls import path
from .views import (
    SongLibraryView, MusicImportView, PlaybackControlView, 
    UserSongDeleteView, CreatePlaylistFromLibraryView,
    ToggleFavoriteView, FavoriteSongsView, LeaderboardView,
    SongReviewView, UserSongBatchDeleteView, ImportStatusView
)

urlpatterns = [
    path('library/', SongLibraryView.as_view(), name='song_library'),
    path('library/favorites/', FavoriteSongsView.as_view(), name='favorite_songs'),
    path('library/delete/<int:song_id>/', UserSongDeleteView.as_view(), name='song_delete'),
    path('library/delete-batch/', UserSongBatchDeleteView.as_view(), name='song_delete_batch'),
    path('library/favorite/<int:song_id>/', ToggleFavoriteView.as_view(), name='toggle_favorite'),
    path('library/create-playlist/', CreatePlaylistFromLibraryView.as_view(), name='create_playlist_from_lib'),
    path('leaderboard/', LeaderboardView.as_view(), name='leaderboard'),
    path('import/', MusicImportView.as_view(), name='music_import'),
    path('import/status/', ImportStatusView.as_view(), name='import_status'),
    path('playback/<str:action>/', PlaybackControlView.as_view(), name='playback_control'),
    path('songs/<int:song_id>/review/', SongReviewView.as_view(), name='song_review'),
]
