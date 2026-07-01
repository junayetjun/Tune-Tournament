from django.utils import timezone
from rest_framework import generics, filters, status
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework.permissions import IsAuthenticated
from django_filters.rest_framework import DjangoFilterBackend
from .models import Song, UserSongLibrary, SongReview
from .serializers import SongSerializer, UserSongLibrarySerializer, MusicImportSerializer, SongReviewSerializer
from apps.integrations.services import SpotifyService, AppleMusicService
from apps.playlists.models import Playlist, PlaylistSong

class SongLibraryView(generics.ListAPIView):
    serializer_class = UserSongLibrarySerializer
    filter_backends = [filters.SearchFilter, filters.OrderingFilter]
    search_fields = ['song__title', 'song__artist', 'song__album']
    ordering_fields = ['song__title', 'song__artist', 'song__duration_ms', 'imported_at']

    def get_queryset(self):
        return UserSongLibrary.objects.filter(user=self.request.user).select_related('song')

class UserSongDeleteView(APIView):
    def delete(self, request, song_id):
        from django.db import transaction
        import os
        from apps.playlists.models import PlaylistSong
        
        try:
            with transaction.atomic():
                # 1. Get the song from user's library
                library_entry = UserSongLibrary.objects.filter(
                    user=request.user, 
                    song_id=song_id
                ).select_related('song').first()
                
                if not library_entry:
                    return Response({"error": "Song not found in library"}, 
                                  status=status.HTTP_404_NOT_FOUND)
                
                song = library_entry.song
                
                # 2. Remove from all user's playlists
                deleted_playlist_count = PlaylistSong.objects.filter(
                    playlist__user=request.user,
                    song_id=song_id
                ).delete()[0]
                
                # 3. Delete from user's library (includes favorites via is_favorite field)
                library_entry.delete()
                
                # 4. Delete song reviews by this user
                deleted_review_count = SongReview.objects.filter(
                    user=request.user,
                    song_id=song_id
                ).delete()[0]
                
                # 5. Check if song is used by other users
                other_users_have_song = UserSongLibrary.objects.filter(
                    song_id=song_id
                ).exists()
                
                # 6. If no other users have this song, delete the Song record and file
                if not other_users_have_song:
                    # Delete audio file from storage
                    file_deleted = False
                    if song.audio_file:
                        try:
                            if os.path.isfile(song.audio_file.path):
                                os.remove(song.audio_file.path)
                                file_deleted = True
                        except Exception as e:
                            print(f"Error deleting audio file: {e}")
                    
                    # Delete the Song record (cascade will handle related data)
                    song.delete()
                    
                    return Response({
                        "status": "success", 
                        "message": "Song completely removed from system",
                        "details": {
                            "removed_from_playlists": deleted_playlist_count,
                            "removed_reviews": deleted_review_count,
                            "audio_file_deleted": file_deleted,
                            "song_record_deleted": True
                        }
                    }, status=status.HTTP_200_OK)
                else:
                    return Response({
                        "status": "success", 
                        "message": "Song removed from your library",
                        "details": {
                            "removed_from_playlists": deleted_playlist_count,
                            "removed_reviews": deleted_review_count,
                            "song_record_deleted": False,
                            "reason": "Other users still have this song"
                        }
                    }, status=status.HTTP_200_OK)
                    
        except Exception as e:
            return Response({"error": str(e)}, status=status.HTTP_400_BAD_REQUEST)

class CreatePlaylistFromLibraryView(APIView):
    def post(self, request):
        name = request.data.get('name', f"My Playlist {Playlist.objects.filter(user=request.user).count() + 1}")
        song_ids = request.data.get('song_ids', [])
        description = request.data.get('description', '')
        
        # Create Playlist (allow empty playlists)
        playlist = Playlist.objects.create(
            user=request.user, 
            name=name,
            description=description if description else None
        )
        
        # Add Songs (if any)
        added_count = 0
        for order, song_id in enumerate(song_ids):
            # Verify song is in library (optional but good practice)
            if UserSongLibrary.objects.filter(user=request.user, song_id=song_id).exists():
                 PlaylistSong.objects.create(playlist=playlist, song_id=song_id, order=order)
                 added_count += 1
                 
        return Response({
            "status": "success", 
            "playlist_id": playlist.id, 
            "name": playlist.name,
            "count": added_count
        }, status=status.HTTP_201_CREATED)

def _run_import_in_background(user_id, external_ids, playlist_id, platform):
    from django.db import connection
    from django.contrib.auth import get_user_model
    from apps.integrations.services import SpotifyService, AppleMusicService
    from apps.music.models import ImportProgress
    
    try:
        User = get_user_model()
        try:
            user = User.objects.get(id=user_id)
        except User.DoesNotExist:
            print(f"Async import error: User {user_id} not found.")
            return

        progress = ImportProgress.objects.filter(user=user, platform=platform).first()

        if platform == 'spotify':
            service = SpotifyService()
        elif platform == 'apple':
            service = AppleMusicService()
        else:
            print(f"Async import error: Unsupported platform {platform}")
            if progress:
                progress.status = 'failed'
                progress.save()
            return

        def on_progress(current_count):
            if progress:
                progress.imported_songs = current_count
                progress.save()

        print(f"DEBUG: Starting background import of {len(external_ids)} tracks for user {user.email}")
        service.import_songs(user, external_ids, playlist_id=playlist_id, on_progress=on_progress)
        print(f"DEBUG: Completed background import of {len(external_ids)} tracks for user {user.email}")
        
        if progress:
            progress.status = 'completed'
            progress.imported_songs = len(external_ids)
            progress.save()
    except Exception as e:
        print(f"Exception in background import thread: {e}")
        import traceback
        traceback.print_exc()
        try:
            if progress:
                progress.status = 'failed'
                progress.save()
        except:
            pass
    finally:
        connection.close()


class MusicImportView(APIView):
    permission_classes = [IsAuthenticated]
    
    def post(self, request):
        log_file = "spotify_import.log"
        with open(log_file, "a") as f:
            f.write(f"\n[{timezone.now()}] VIEW RECEIVED: Data: {request.data}\n")
        
        serializer = MusicImportSerializer(data=request.data)
        if serializer.is_valid():
            platform = serializer.validated_data.get('platform')
            external_ids = serializer.validated_data.get('external_ids', [])
            playlist_id = request.data.get('playlist_id') # Accept playlist_id
            user = request.user

            print(f"DEBUG: MusicImportView starting async import: platform={platform}, ids_count={len(external_ids)}, playlist_id={playlist_id}")
            print(f"DEBUG: External IDs sample: {external_ids[:3]}")

            if platform not in ['spotify', 'apple']:
                return Response({"error": "Unsupported platform"}, status=status.HTTP_400_BAD_REQUEST)
            
            # Synchronously create/reset the progress record before launching background thread
            from apps.music.models import ImportProgress
            ImportProgress.objects.update_or_create(
                user=user,
                platform=platform,
                defaults={
                    'total_songs': len(external_ids),
                    'imported_songs': 0,
                    'status': 'importing'
                }
            )

            import threading
            thread = threading.Thread(
                target=_run_import_in_background,
                args=(user.id, external_ids, playlist_id, platform)
            )
            thread.daemon = True
            thread.start()

            return Response({
                "message": f"Successfully started import of {len(external_ids)} songs in the background.",
                "imported_count": len(external_ids),
                "songs": []
            }, status=status.HTTP_201_CREATED)
        
        else:
            print(f"DEBUG: MusicImportView serializer invalid: {serializer.errors}")
        
        return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)


class ImportStatusView(APIView):
    permission_classes = [IsAuthenticated]
    
    def get(self, request):
        from apps.music.models import ImportProgress
        # Return the most recently updated import record for this user.
        # No platform param required — Flutter doesn't send it.
        progress = ImportProgress.objects.filter(user=request.user).order_by('-last_updated').first()
        if not progress:
            return Response({
                'status': 'idle',
                'imported': 0,
                'total': 0,
                'message': ''
            })
        
        # Map DB status values to Flutter-expected ones
        status_map = {
            'importing': 'importing',
            'completed': 'done',
            'failed': 'error',
            'idle': 'idle',
        }
        flutter_status = status_map.get(progress.status, 'idle')
        
        message = ''
        if flutter_status == 'done':
            message = f'Successfully imported {progress.imported_songs} songs'
        elif flutter_status == 'error':
            message = 'Import failed. Please try again.'
        
        return Response({
            'status': flutter_status,
            'imported': progress.imported_songs,
            'total': progress.total_songs,
            'message': message,
        })

class PlaybackControlView(APIView):
    """
    Backend logic for tracking playback state.
    Actual audio streaming is handled by frontend.
    """
    def post(self, request, action):
        # In a real app, this might update a 'current_playback' Redis key or similar
        # For now, we'll just return success to acknowledge the state transition
        valid_actions = ['play', 'pause', 'resume', 'stop', 'next', 'previous']
        if action not in valid_actions:
            return Response({"error": "Invalid action"}, status=status.HTTP_400_BAD_REQUEST)
        
        song_id = request.data.get('song_id')
        
        if action == 'play' and song_id:
            try:
                song = Song.objects.get(id=song_id)
                song.play_count += 1
                song.save()
            except Song.DoesNotExist:
                pass
        
        return Response({"status": f"Playback {action} successful", "song_id": song_id, "play_count_updated": action == 'play'})

class ToggleFavoriteView(APIView):
    """
    POST: Toggle favorite status for a song in user's library
    """
    def post(self, request, song_id):
        try:
            library_entry = UserSongLibrary.objects.get(user=request.user, song_id=song_id)
            library_entry.is_favorite = not library_entry.is_favorite
            library_entry.save()
            
            return Response({
                "status": "success",
                "is_favorite": library_entry.is_favorite,
                "message": "Added to favorites" if library_entry.is_favorite else "Removed from favorites"
            })
        except UserSongLibrary.DoesNotExist:
            return Response({"error": "Song not found in library"}, status=status.HTTP_404_NOT_FOUND)

class FavoriteSongsView(generics.ListAPIView):
    """
    GET: List all favorite songs for the authenticated user
    """
    serializer_class = UserSongLibrarySerializer
    
    def get_queryset(self):
        return UserSongLibrary.objects.filter(
            user=self.request.user,
            is_favorite=True
        ).select_related('song')

class LeaderboardView(APIView):
    """
    GET: Get top-ranked songs globally or for the user
    """
    def get(self, request):
        scope = request.query_params.get('scope', 'global')  # 'global' or 'user'
        limit = int(request.query_params.get('limit', 50))
        sort_by = request.query_params.get('sort_by', 'play_count') # 'play_count', 'rating', 'reviews'
        
        # Determine order field
        order_field = '-play_count'
        if sort_by == 'rating':
            order_field = '-average_rating'
        elif sort_by == 'reviews':
            order_field = '-review_count'
        elif sort_by == 'score' or sort_by == 'elo':
            order_field = '-rating_score'

        if scope == 'user':
            # Get user's library songs ranked
            # Convert global order_field (e.g. '-average_rating') to UserSongLibrary relation (e.g. '-song__average_rating')
            field_name = order_field.lstrip('-')
            user_order_field = f'-song__{field_name}'
            
            user_songs = UserSongLibrary.objects.filter(
                user=request.user
            ).select_related('song').order_by(user_order_field)[:limit]
            
            songs = [entry.song for entry in user_songs]
        else:
            # Get global top songs
            songs = Song.objects.all().order_by(order_field)[:limit]
        
        # Add rank to each song
        leaderboard = []
        for rank, song in enumerate(songs, 1):
            song_data = SongSerializer(song).data
            song_data['rank'] = rank
            leaderboard.append(song_data)
        
        return Response({
            "scope": scope,
            "sort_by": sort_by,
            "count": len(leaderboard),
            "leaderboard": leaderboard
        })

class SongReviewView(APIView):
    """
    POST: Submit or update a review for a song
    """
    def post(self, request, song_id):
        try:
            song = Song.objects.get(id=song_id)
        except Song.DoesNotExist:
            return Response({"error": "Song not found"}, status=status.HTTP_404_NOT_FOUND)
        
        rating = request.data.get('rating')
        feedback = request.data.get('feedback', '')
        
        if rating is None:
            return Response({"error": "Rating is required"}, status=status.HTTP_400_BAD_REQUEST)
        
        try:
            rating = int(rating)
            if rating < 1 or rating > 5:
                return Response({"error": "Rating must be between 1 and 5"}, status=status.HTTP_400_BAD_REQUEST)
        except (ValueError, TypeError):
            return Response({"error": "Invalid rating value"}, status=status.HTTP_400_BAD_REQUEST)
        
        # Create or update review
        review, created = SongReview.objects.update_or_create(
            user=request.user,
            song=song,
            defaults={
                'rating': rating,
                'feedback': feedback
            }
        )

        # Recalculate Song stats
        from django.db.models import Avg, Count
        stats = SongReview.objects.filter(song=song).aggregate(
            avg_rating=Avg('rating'),
            total_reviews=Count('id')
        )
        
        song.average_rating = stats['avg_rating'] or 0.0
        song.review_count = stats['total_reviews'] or 0
        song.save()
        
        serializer = SongReviewSerializer(review)
        
        return Response(
            {
                "status": "success",
                "message": "Review submitted successfully" if created else "Review updated successfully",
                "review": serializer.data,
                "song_stats": {
                    "average_rating": song.average_rating,
                    "review_count": song.review_count
                }
            },
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK
        )


class UserSongBatchDeleteView(APIView):
    permission_classes = [IsAuthenticated]
    
    def post(self, request):
        from django.db import transaction
        import os
        from apps.playlists.models import PlaylistSong
        
        song_ids = request.data.get('song_ids', [])
        if not song_ids:
            return Response({"error": "No song_ids provided"}, status=status.HTTP_400_BAD_REQUEST)
            
        try:
            with transaction.atomic():
                # 1. Fetch library entries
                library_entries = UserSongLibrary.objects.filter(
                    user=request.user, 
                    song_id__in=song_ids
                ).select_related('song')
                
                found_song_ids = [entry.song_id for entry in library_entries]
                songs_to_check = [entry.song for entry in library_entries]
                
                if not found_song_ids:
                    return Response({"status": "success", "message": "No matching songs found in library"}, status=status.HTTP_200_OK)
                
                # 2. Remove from all user's playlists
                PlaylistSong.objects.filter(
                    playlist__user=request.user,
                    song_id__in=found_song_ids
                ).delete()
                
                # 3. Delete from user's library (includes favorites)
                library_entries.delete()
                
                # 4. Delete song reviews by this user
                SongReview.objects.filter(
                    user=request.user,
                    song_id__in=found_song_ids
                ).delete()
                
                # 5. Check which songs are NOT used by other users anymore
                songs_still_used = set(UserSongLibrary.objects.filter(
                    song_id__in=found_song_ids
                ).values_list('song_id', flat=True))
                
                completely_deleted_count = 0
                for song in songs_to_check:
                    if song.id not in songs_still_used:
                        # Delete audio file from storage
                        if song.audio_file:
                            try:
                                if os.path.isfile(song.audio_file.path):
                                    os.remove(song.audio_file.path)
                            except Exception as e:
                                print(f"Error deleting audio file: {e}")
                        # Delete song
                        song.delete()
                        completely_deleted_count += 1
                        
            return Response({
                "status": "success",
                "message": f"Successfully deleted {len(found_song_ids)} songs from library. {completely_deleted_count} songs completely removed from system."
            }, status=status.HTTP_200_OK)
            
        except Exception as e:
            return Response({"error": str(e)}, status=status.HTTP_400_BAD_REQUEST)
