from rest_framework import serializers
from .models import Song, UserSongLibrary, SongReview

class SongSerializer(serializers.ModelSerializer):
    audio_url = serializers.SerializerMethodField()

    class Meta:
        model = Song
        fields = '__all__'

    def get_audio_url(self, obj):
        # Prefer local audio file if available
        if obj.audio_file:
            request = self.context.get('request')
            if request:
                return request.build_absolute_uri(obj.audio_file.url)
            return obj.audio_file.url
        # Fallback to remote URL
        return obj.audio_url

class UserSongLibrarySerializer(serializers.ModelSerializer):
    song = SongSerializer(read_only=True)
    
    class Meta:
        model = UserSongLibrary
        fields = ('id', 'song', 'imported_at', 'is_favorite')

class MusicImportSerializer(serializers.Serializer):
    platform = serializers.ChoiceField(choices=['spotify', 'apple'])
    external_ids = serializers.ListField(
        child=serializers.CharField(),
        required=False,
        help_text="List of platform-specific song IDs to import"
    )

class SongReviewSerializer(serializers.ModelSerializer):
    class Meta:
        model = SongReview
        fields = ('id', 'user', 'song', 'rating', 'feedback', 'created_at', 'updated_at')
        read_only_fields = ('id', 'user', 'song', 'created_at', 'updated_at')
    
    def validate_rating(self, value):
        if value < 1 or value > 5:
            raise serializers.ValidationError("Rating must be between 1 and 5")
        return value
