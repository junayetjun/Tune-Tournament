from rest_framework import generics, status
from rest_framework.views import APIView
from rest_framework.response import Response
from .models import Playlist, PlaylistSong
from .serializers import PlaylistSerializer, PlaylistCreateSerializer, PlaylistSongSerializer
from apps.music.models import Song


class PlaylistListCreateView(generics.ListCreateAPIView):
    """
    GET: List all playlists for the authenticated user
    POST: Create a new playlist
    """
    serializer_class = PlaylistSerializer
    
    def get_queryset(self):
        return Playlist.objects.filter(user=self.request.user).prefetch_related('songs__song')
    
    def get_serializer_class(self):
        if self.request.method == 'POST':
            return PlaylistCreateSerializer
        return PlaylistSerializer
    
    def perform_create(self, serializer):
        serializer.save(user=self.request.user)


class PlaylistDetailView(generics.RetrieveUpdateDestroyAPIView):
    """
    GET: Retrieve a specific playlist
    PUT/PATCH: Update playlist details
    DELETE: Delete a playlist
    """
    serializer_class = PlaylistSerializer
    
    def get_queryset(self):
        return Playlist.objects.filter(user=self.request.user).prefetch_related('songs__song')


class PlaylistAddSongView(APIView):
    """
    POST: Add a song to a playlist
    """
    def post(self, request, playlist_id):
        try:
            playlist = Playlist.objects.get(id=playlist_id, user=request.user)
        except Playlist.DoesNotExist:
            return Response({"error": "Playlist not found"}, status=status.HTTP_404_NOT_FOUND)
        
        song_id = request.data.get('song_id')
        if not song_id:
            return Response({"error": "song_id is required"}, status=status.HTTP_400_BAD_REQUEST)
        
        try:
            song = Song.objects.get(id=song_id)
        except Song.DoesNotExist:
            return Response({"error": "Song not found"}, status=status.HTTP_404_NOT_FOUND)
        
        # Check if song already in playlist
        if PlaylistSong.objects.filter(playlist=playlist, song=song).exists():
            return Response({"error": "Song already in playlist"}, status=status.HTTP_400_BAD_REQUEST)
        
        # Get the next order number
        max_order = PlaylistSong.objects.filter(playlist=playlist).count()
        
        playlist_song = PlaylistSong.objects.create(
            playlist=playlist,
            song=song,
            order=max_order
        )
        
        return Response(
            PlaylistSongSerializer(playlist_song).data,
            status=status.HTTP_201_CREATED
        )


class PlaylistRemoveSongView(APIView):
    """
    DELETE: Remove a song from a playlist
    """
    def delete(self, request, playlist_id, song_id):
        try:
            playlist = Playlist.objects.get(id=playlist_id, user=request.user)
        except Playlist.DoesNotExist:
            return Response({"error": "Playlist not found"}, status=status.HTTP_404_NOT_FOUND)
        
        deleted_count, _ = PlaylistSong.objects.filter(
            playlist=playlist,
            song_id=song_id
        ).delete()
        
        if deleted_count > 0:
            return Response({"status": "success", "message": "Song removed from playlist"})
        else:
            return Response({"error": "Song not found in playlist"}, status=status.HTTP_404_NOT_FOUND)
