from rest_framework import serializers
from .models import Playlist, PlaylistSong
from apps.music.serializers import SongSerializer


class PlaylistSongSerializer(serializers.ModelSerializer):
    song = SongSerializer(read_only=True)
    
    class Meta:
        model = PlaylistSong
        fields = ['id', 'song', 'added_at', 'order']


class PlaylistSerializer(serializers.ModelSerializer):
    songs = PlaylistSongSerializer(many=True, read_only=True)
    song_count = serializers.SerializerMethodField()
    first_song_cover = serializers.SerializerMethodField()
    
    class Meta:
        model = Playlist
        fields = ['id', 'name', 'description', 'cover_image_url', 'created_at', 'updated_at', 'songs', 'song_count', 'first_song_cover']
        read_only_fields = ['created_at', 'updated_at']
    
    def get_song_count(self, obj):
        return obj.songs.count()
    
    def get_first_song_cover(self, obj):
        # Get the first song's cover image
        first_song = obj.songs.order_by('order', 'added_at').first()
        if first_song and first_song.song:
            return first_song.song.cover_image_url
        return None


class PlaylistCreateSerializer(serializers.ModelSerializer):
    song_ids = serializers.ListField(
        child=serializers.IntegerField(),
        write_only=True,
        required=False
    )
    
    class Meta:
        model = Playlist
        fields = ['name', 'description', 'cover_image_url', 'song_ids']
    
    def create(self, validated_data):
        song_ids = validated_data.pop('song_ids', [])
        # 'user' might be in validated_data if passed via serializer.save(user=...)
        user = validated_data.pop('user', self.context['request'].user)
        playlist = Playlist.objects.create(user=user, **validated_data)
        
        # Add songs to playlist
        for order, song_id in enumerate(song_ids):
            PlaylistSong.objects.create(
                playlist=playlist,
                song_id=song_id,
                order=order
            )
        
        return playlist
