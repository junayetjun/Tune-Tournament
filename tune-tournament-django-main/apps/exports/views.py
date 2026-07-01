from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework import status, generics
from rest_framework.permissions import IsAuthenticated
from django.shortcuts import get_object_or_404
from drf_yasg.utils import swagger_auto_schema
from drf_yasg import openapi

from .services import ExportService, PlatformExportService, SongMatchingService
from .serializers import (
    ExportRequestSerializer, ExportHistorySerializer,
    PlatformExportJobSerializer, PlatformExportRequestSerializer,
    UnavailableSongSerializer
)
from .models import ExportHistory, PlatformExportJob, UnavailableSong
from apps.music.models import UserSongLibrary, Song
from apps.playlists.models import Playlist, PlaylistSong

class ExportSongsView(APIView):
    """
    Export user's song library to various formats (CSV, XLSX, JSON)
    """
    permission_classes = [IsAuthenticated]
    
    @swagger_auto_schema(
        operation_description="Export songs from user's library",
        manual_parameters=[
            openapi.Parameter('export_format', openapi.IN_QUERY, description="Format (csv, xlsx, json)", type=openapi.TYPE_STRING),
            openapi.Parameter('source', openapi.IN_QUERY, description="Source (library, ranked, playlist)", type=openapi.TYPE_STRING),
            openapi.Parameter('playlist_id', openapi.IN_QUERY, description="Playlist ID (if source=playlist)", type=openapi.TYPE_INTEGER),
            openapi.Parameter('song_ids', openapi.IN_QUERY, description="Comma-separated list of song IDs", type=openapi.TYPE_STRING),
        ],
        responses={
            200: openapi.Response(
                description="File download",
                schema=openapi.Schema(type=openapi.TYPE_FILE)
            ),
            400: "Bad Request - Invalid format or song IDs",
            404: "Not Found - No songs to export"
        },
        tags=['Exports']
    )
    def get(self, request):
        """
        Export songs to file
        """
        export_format = request.query_params.get('export_format', 'csv')
        source = request.query_params.get('source', 'library')
        playlist_id = request.query_params.get('playlist_id')
        song_ids_raw = request.query_params.get('song_ids')
        
        song_ids = []
        if song_ids_raw:
            try:
                song_ids = [int(x) for x in song_ids_raw.split(',') if x.strip()]
            except ValueError:
                return Response({"error": "Invalid song_ids"}, status=400)

        # Base QuerySet: User's Library
        queryset = UserSongLibrary.objects.filter(user=request.user).select_related('song')
        
        # Apply Filters based on Source
        if source == 'ranked':
            queryset = queryset.filter(song__rating_score__gt=0).order_by('-song__rating_score')
        elif source == 'favorites':
            queryset = queryset.filter(is_favorite=True)
        elif source == 'playlist':
            if not playlist_id:
                return Response({"error": "playlist_id is required when source is 'playlist'"}, status=400)
            
            # Verify playlist ownership/access
            playlist = get_object_or_404(Playlist, id=playlist_id, user=request.user)
            
            # Get songs in the playlist
            playlist_song_ids = PlaylistSong.objects.filter(playlist=playlist).values_list('song_id', flat=True)
            queryset = queryset.filter(song_id__in=playlist_song_ids)

        if song_ids:
            queryset = queryset.filter(song_id__in=song_ids)

        if not queryset.exists():
            return Response(
                {"error": "No songs found to export"},
                status=status.HTTP_404_NOT_FOUND
            )

        # Generate export
        try:
            playlist_name = None
            if source == 'playlist' and playlist_id:
                playlist = get_object_or_404(Playlist, id=playlist_id, user=request.user)
                playlist_name = playlist.name

            return ExportService.generate_export_response(
                queryset, 
                format=export_format,
                user=request.user,
                playlist_name=playlist_name
            )
        except Exception as e:
            return Response({"error": str(e)}, status=500)


class ExportHistoryListView(generics.ListAPIView):
    """
    List user's export history
    """
    permission_classes = [IsAuthenticated]
    serializer_class = ExportHistorySerializer
    
    @swagger_auto_schema(
        operation_description="Get user's export history",
        responses={200: ExportHistorySerializer(many=True)},
        tags=['Exports']
    )
    def get(self, request, *args, **kwargs):
        return super().get(request, *args, **kwargs)
    
    def get_queryset(self):
        return ExportHistory.objects.filter(user=self.request.user).order_by('-created_at')[:10]


class PlatformExportCreateView(APIView):
    """
    Create a platform export job (export to Spotify/Apple Music)
    """
    permission_classes = [IsAuthenticated]
    
    @swagger_auto_schema(
        operation_description="Export songs to streaming platform (Spotify/Apple Music)",
        request_body=PlatformExportRequestSerializer,
        responses={
            201: PlatformExportJobSerializer,
            400: "Bad Request - Invalid platform or song IDs"
        },
        tags=['Exports']
    )
    def post(self, request):
        """
        Create a platform export job
        Body params:
        - platform: spotify or apple
        - source: library, ranked, playlist (optional, default: library)
        - playlist_id: ID of playlist to export (required if source=playlist)
        - song_ids: list of song IDs (optional, specific override)
        - playlist_name: name for the playlist (optional)
        - playlist_description: description for the playlist (optional)
        """
        # Note: Serializer might need update to include 'source' and 'playlist_id' validation
        # For now, we'll handle extraction manually or assume flexible serializer
        
        serializer = PlatformExportRequestSerializer(
            data=request.data,
            context={'request': request}
        )
        serializer.is_valid(raise_exception=True)
        
        platform = serializer.validated_data['platform']
        playlist_name = serializer.validated_data.get('playlist_name', 'Tunetornament Export')
        playlist_description = serializer.validated_data.get('playlist_description', '')
        
        # Determine Song IDs
        song_ids = serializer.validated_data.get('song_ids', [])
        
        # If song_ids provided, they take precedence.
        # If not, we look at source/playlist_id from request.data (since serializer might not have them yet)
        if not song_ids:
            source = request.data.get('source', 'library')
            playlist_id = request.data.get('playlist_id')
            
            queryset = UserSongLibrary.objects.filter(user=request.user)
            
            if source == 'ranked':
                queryset = queryset.filter(is_favorite=True)
            elif source == 'playlist':
                if not playlist_id:
                     return Response({"error": "playlist_id is required when source is 'playlist'"}, status=400)
                playlist = get_object_or_404(Playlist, id=playlist_id, user=request.user)
                playlist_song_ids = PlaylistSong.objects.filter(playlist=playlist).values_list('song_id', flat=True)
                queryset = queryset.filter(song_id__in=playlist_song_ids)
                
            # If still just 'library', we take all songs (queryset is already filter(user=user))
            
            song_ids = list(queryset.values_list('song_id', flat=True))
        
        if not song_ids:
             return Response({"error": "No songs found to export"}, status=400)

        # Create export job
        job = PlatformExportService.create_export_job(
            user=request.user,
            platform=platform,
            song_ids=song_ids,
            playlist_name=playlist_name,
            playlist_description=playlist_description
        )
        
        # Process the job (in production, this should be async with Celery)
        try:
            PlatformExportService.process_export_job(job.id)
        except Exception as e:
            return Response(
                {"error": f"Export failed: {str(e)}"},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR
            )
        
        # Return the job details
        job.refresh_from_db()
        response_serializer = PlatformExportJobSerializer(job)
        return Response(response_serializer.data, status=status.HTTP_201_CREATED)


class PlatformExportJobListView(generics.ListAPIView):
    """
    List user's platform export jobs
    """
    permission_classes = [IsAuthenticated]
    serializer_class = PlatformExportJobSerializer
    
    @swagger_auto_schema(
        operation_description="Get user's platform export jobs",
        responses={200: PlatformExportJobSerializer(many=True)},
        tags=['Exports']
    )
    def get(self, request, *args, **kwargs):
        return super().get(request, *args, **kwargs)
    
    def get_queryset(self):
        return PlatformExportJob.objects.filter(
            user=self.request.user
        ).prefetch_related('unavailable_songs')


class PlatformExportJobDetailView(generics.RetrieveAPIView):
    """
    Get details of a specific platform export job
    """
    permission_classes = [IsAuthenticated]
    serializer_class = PlatformExportJobSerializer
    
    @swagger_auto_schema(
        operation_description="Get platform export job details",
        responses={
            200: PlatformExportJobSerializer,
            404: "Not Found"
        },
        tags=['Exports']
    )
    def get(self, request, *args, **kwargs):
        return super().get(request, *args, **kwargs)
    
    def get_queryset(self):
        return PlatformExportJob.objects.filter(
            user=self.request.user
        ).prefetch_related('unavailable_songs')


class SongAlternativesView(APIView):
    """
    Get alternative song suggestions for a specific song on a platform
    """
    permission_classes = [IsAuthenticated]
    
    @swagger_auto_schema(
        operation_description="Get alternative song suggestions",
        manual_parameters=[
            openapi.Parameter(
                'platform',
                openapi.IN_QUERY,
                description="Platform to search (spotify or apple)",
                type=openapi.TYPE_STRING,
                required=True
            )
        ],
        responses={
            200: openapi.Response(
                description="List of alternative songs",
                schema=openapi.Schema(
                    type=openapi.TYPE_OBJECT,
                    properties={
                        'original_song': openapi.Schema(type=openapi.TYPE_OBJECT),
                        'alternatives': openapi.Schema(
                            type=openapi.TYPE_ARRAY,
                            items=openapi.Schema(type=openapi.TYPE_OBJECT)
                        )
                    }
                )
            ),
            400: "Bad Request - Invalid platform",
            404: "Not Found - Song not found"
        },
        tags=['Exports']
    )
    def get(self, request, song_id):
        """
        Get alternative songs for a specific song
        """
        platform = request.query_params.get('platform')
        
        if not platform or platform not in ['spotify', 'apple']:
            return Response(
                {"error": "Valid platform (spotify or apple) is required"},
                status=status.HTTP_400_BAD_REQUEST
            )
        
        # Get the song
        song = get_object_or_404(Song, id=song_id)
        
        # Verify user has this song in library
        if not UserSongLibrary.objects.filter(
            user=request.user, 
            song=song
        ).exists():
            return Response(
                {"error": "Song not found in your library"},
                status=status.HTTP_404_NOT_FOUND
            )
        
        # Get alternatives
        alternatives = SongMatchingService.find_alternatives(
            song=song,
            platform=platform,
            limit=5
        )
        
        return Response({
            'original_song': {
                'id': song.id,
                'title': song.title,
                'artist': song.artist,
                'album': song.album
            },
            'platform': platform,
            'alternatives': alternatives
        })


class ExportStatsView(APIView):
    """
    Get export statistics for the user
    """
    permission_classes = [IsAuthenticated]
    
    @swagger_auto_schema(
        operation_description="Get user's export statistics",
        responses={
            200: openapi.Response(
                description="Export statistics",
                schema=openapi.Schema(
                    type=openapi.TYPE_OBJECT,
                    properties={
                        'total_exports': openapi.Schema(type=openapi.TYPE_INTEGER),
                        'total_songs_exported': openapi.Schema(type=openapi.TYPE_INTEGER),
                        'exports_by_format': openapi.Schema(type=openapi.TYPE_OBJECT),
                        'platform_exports': openapi.Schema(type=openapi.TYPE_OBJECT),
                        'recent_exports': openapi.Schema(
                            type=openapi.TYPE_ARRAY,
                            items=openapi.Schema(type=openapi.TYPE_OBJECT)
                        )
                    }
                )
            )
        },
        tags=['Exports']
    )
    def get(self, request):
        """
        Get export statistics
        """
        user = request.user
        
        # File exports
        file_exports = ExportHistory.objects.filter(user=user)
        
        # Platform exports
        platform_exports = PlatformExportJob.objects.filter(user=user)
        
        # Calculate stats
        stats = {
            'total_file_exports': file_exports.count(),
            'total_songs_exported': sum(
                export.song_count for export in file_exports
            ),
            'exports_by_format': {
                'csv': file_exports.filter(format='csv').count(),
                'xlsx': file_exports.filter(format='xlsx').count(),
                'json': file_exports.filter(format='json').count(),
            },
            'platform_exports': {
                'total': platform_exports.count(),
                'spotify': platform_exports.filter(platform='spotify').count(),
                'apple': platform_exports.filter(platform='apple').count(),
                'completed': platform_exports.filter(status='completed').count(),
                'failed': platform_exports.filter(status='failed').count(),
            },
            'recent_exports': ExportHistorySerializer(
                file_exports[:5], 
                many=True
            ).data
        }
        
        return Response(stats)
