from rest_framework import serializers

class ExternalSongSerializer(serializers.Serializer):
    id = serializers.CharField()
    title = serializers.CharField()
    artist = serializers.CharField()
    album = serializers.CharField(required=False, allow_blank=True)
    cover_url = serializers.URLField(required=False, allow_blank=True)
    audio_url = serializers.URLField(required=False, allow_blank=True)
    duration_ms = serializers.IntegerField(required=False)
