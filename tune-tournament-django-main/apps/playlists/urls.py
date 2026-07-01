from django.urls import path
from .views import (
    PlaylistListCreateView,
    PlaylistDetailView,
    PlaylistAddSongView,
    PlaylistRemoveSongView
)

urlpatterns = [
    path('', PlaylistListCreateView.as_view(), name='playlist_list_create'),
    path('<int:pk>/', PlaylistDetailView.as_view(), name='playlist_detail'),
    path('<int:playlist_id>/add-song/', PlaylistAddSongView.as_view(), name='playlist_add_song'),
    path('<int:playlist_id>/remove-song/<int:song_id>/', PlaylistRemoveSongView.as_view(), name='playlist_remove_song'),
]
