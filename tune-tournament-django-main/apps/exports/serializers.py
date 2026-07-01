from rest_framework import serializers
from .models import ExportHistory, PlatformExportJob, UnavailableSong
from apps.music.models import Song, UserSongLibrary


class ExportRequestSerializer(serializers.Serializer):
    """
    Serializer for export requests
    """
    FORMAT_CHOICES = ['csv', 'xlsx', 'json']
    
    format = serializers.ChoiceField(choices=FORMAT_CHOICES, default='csv', required=False)
    song_ids = serializers.ListField(
        child=serializers.IntegerField(),
        required=False,
        allow_empty=True,
        help_text="Optional list of song IDs to export. If empty, exports all songs."
    )
    
    def validate_song_ids(self, value):
        """
        Validate that song IDs belong to the requesting user
        """
        if value:
            user = self.context.get('request').user
            user_song_ids = set(
                UserSongLibrary.objects.filter(user=user)
                .values_list('song_id', flat=True)
            )
            invalid_ids = set(value) - user_song_ids
            if invalid_ids:
                raise serializers.ValidationError(
                    f"Invalid song IDs: {invalid_ids}. These songs are not in your library."
                )
        return value


class ExportHistorySerializer(serializers.ModelSerializer):
    """
    Bulletproof serializer for export history to prevent Flutter Null TypeErrors
    """
    user_email = serializers.EmailField(source='user.email', read_only=True)
    file_size_mb = serializers.SerializerMethodField()
    export_type = serializers.SerializerMethodField()
    format = serializers.SerializerMethodField()
    timestamp = serializers.SerializerMethodField()
    status = serializers.SerializerMethodField()
    file_url = serializers.SerializerMethodField()
    
    class Meta:
        model = ExportHistory
        fields = [
            'id', 'user_email', 'format', 'song_count', 
            'file_size_bytes', 'file_size_mb', 'is_partial', 
            'created_at', 'export_type', 'timestamp', 
            'status', 'file_url'
        ]
        read_only_fields = ['id', 'created_at']
    
    def get_file_size_mb(self, obj):
        try:
            return round((obj.file_size_bytes or 0) / (1024 * 1024), 2)
        except Exception:
            return 0.0

    def get_format(self, obj):
        # Always return a string, never null
        return str(obj.get_format_display() if hasattr(obj, 'get_format_display') else (obj.format or "Unknown"))

    def get_export_type(self, obj):
        return "File Export"

    def get_timestamp(self, obj):
        if obj.created_at:
            return obj.created_at.strftime('%Y-%m-%d %H:%M:%S')
        return "Unknown Date"

    def get_status(self, obj):
        return "completed"

    def get_file_url(self, obj):
        # file_url is nullable (String?) in Dart, so null is technically okay,
        # but to be 100% safe from all TypeErrors, return null explicitly.
        return None


class SongAlternativeSerializer(serializers.Serializer):
    """
    Serializer for alternative song suggestions
    """
    title = serializers.CharField()
    artist = serializers.CharField()
    album = serializers.CharField(required=False, allow_blank=True)
    external_id = serializers.CharField()
    platform = serializers.CharField()
    match_score = serializers.FloatField(
        help_text="Similarity score (0-1) indicating how close the match is"
    )
    reason = serializers.CharField(
        help_text="Explanation of why this is suggested"
    )


class UnavailableSongSerializer(serializers.ModelSerializer):
    """
    Serializer for unavailable songs during platform export
    """
    song_title = serializers.CharField(source='original_song.title', read_only=True)
    song_artist = serializers.CharField(source='original_song.artist', read_only=True)
    song_album = serializers.CharField(source='original_song.album', read_only=True)
    alternatives = SongAlternativeSerializer(
        source='suggested_alternatives', 
        many=True, 
        read_only=True
    )
    
    class Meta:
        model = UnavailableSong
        fields = [
            'id', 'song_title', 'song_artist', 'song_album',
            'reason', 'alternatives', 'created_at'
        ]
        read_only_fields = ['id', 'created_at']


class PlatformExportJobSerializer(serializers.ModelSerializer):
    """
    Serializer for platform export jobs
    """
    user_email = serializers.EmailField(source='user.email', read_only=True)
    platform_display = serializers.CharField(source='get_platform_display', read_only=True)
    status_display = serializers.CharField(source='get_status_display', read_only=True)
    unavailable_songs = UnavailableSongSerializer(many=True, read_only=True)
    success_rate = serializers.SerializerMethodField()
    
    class Meta:
        model = PlatformExportJob
        fields = [
            'id', 'user_email', 'platform', 'platform_display',
            'status', 'status_display', 'total_songs', 
            'successful_songs', 'failed_songs', 'success_rate',
            'playlist_id', 'playlist_url', 'error_message',
            'unavailable_songs', 'created_at', 'completed_at'
        ]
        read_only_fields = ['id', 'created_at', 'completed_at']
    
    def get_success_rate(self, obj):
        """Calculate success rate percentage"""
        if obj.total_songs == 0:
            return 0
        return round((obj.successful_songs / obj.total_songs) * 100, 2)


class PlatformExportRequestSerializer(serializers.Serializer):
    """
    Serializer for platform export requests
    """
    PLATFORM_CHOICES = ['spotify', 'apple']
    
    platform = serializers.ChoiceField(choices=PLATFORM_CHOICES)
    song_ids = serializers.ListField(
        child=serializers.IntegerField(),
        required=False,
        allow_empty=True,
        help_text="Optional list of song IDs to export. If empty, exports all songs."
    )
    playlist_name = serializers.CharField(
        max_length=255,
        required=False,
        help_text="Name for the created playlist. Defaults to 'Tunetornament Export'"
    )
    playlist_description = serializers.CharField(
        max_length=500,
        required=False,
        allow_blank=True,
        help_text="Description for the created playlist"
    )
    
    def validate_song_ids(self, value):
        """
        Validate that song IDs belong to the requesting user
        """
        if value:
            user = self.context.get('request').user
            user_song_ids = set(
                UserSongLibrary.objects.filter(user=user)
                .values_list('song_id', flat=True)
            )
            invalid_ids = set(value) - user_song_ids
            if invalid_ids:
                raise serializers.ValidationError(
                    f"Invalid song IDs: {invalid_ids}. These songs are not in your library."
                )
        return value
