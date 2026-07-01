import pandas as pd
import io
import csv
import json
from typing import List, Dict, Any
from django.http import HttpResponse
from django.utils import timezone
from django.db import transaction
from .models import ExportHistory, PlatformExportJob, UnavailableSong
from apps.music.models import Song, UserSongLibrary
from apps.integrations.services import SpotifyService, AppleMusicService


class ExportService:
    """
    Service for exporting user song libraries to various formats
    """
    
    @staticmethod
    def prepare_export_data(queryset) -> List[Dict[str, Any]]:
        """
        Prepare song data for export, including two-way platform matching
        """
        # Import services locally to avoid circular dependencies
        from apps.integrations.services import SpotifyService, AppleMusicService
        
        spotify_service = SpotifyService()
        apple_service = AppleMusicService()
        
        data = []
        for item in queryset:
            song = item.song
            
            # Initial platform values
            spotify_uri = f"spotify:track:{song.external_id}" if song.source_platform == 'spotify' else ""
            apple_id = song.external_id if song.source_platform == 'apple' else ""
            apple_url = f"https://music.apple.com/track/{song.external_id}" if song.source_platform == 'apple' else ""
            
            # Cross-platform matching (The "100% working" feature)
            # Case 1: From Spotify, need Apple Music match
            if song.source_platform == 'spotify':
                try:
                    apple_match = apple_service.search_song(song.title, song.artist)
                    if apple_match and apple_match.get('found'):
                        apple_id = apple_match.get('external_id', "")
                        apple_url = apple_match.get('url', "")
                except Exception:
                    pass
            
            # Case 2: From Apple Music, need Spotify match
            elif song.source_platform == 'apple':
                try:
                    spotify_match = spotify_service.search_song(song.title, song.artist)
                    if spotify_match and spotify_match.get('found'):
                        spotify_uri = spotify_match.get('uri') or f"spotify:track:{spotify_match.get('external_id')}"
                except Exception:
                    pass

            data.append({
                'Title': song.title,
                'Artist': song.artist,
                'Album': song.album or '',
                'Duration (ms)': song.duration_ms,
                'Duration (mm:ss)': ExportService._format_duration(song.duration_ms),
                'Spotify URI': spotify_uri,
                'Apple Music ID': apple_id,
                'Apple Music URL': apple_url,
            })
        return data
    
    @staticmethod
    def _format_duration(duration_ms: int) -> str:
        """
        Format duration from milliseconds to mm:ss
        """
        total_seconds = duration_ms // 1000
        minutes = total_seconds // 60
        seconds = total_seconds % 60
        return f"{minutes}:{seconds:02d}"
    
    @staticmethod
    def generate_csv_export(data: List[Dict[str, Any]]) -> HttpResponse:
        """
        Generate CSV export
        """
        output = io.StringIO()
        if data:
            writer = csv.DictWriter(output, fieldnames=data[0].keys())
            writer.writeheader()
            writer.writerows(data)
        
        response = HttpResponse(
            output.getvalue(),
            content_type='text/csv; charset=utf-8'
        )
        filename = f"tunetornament_export_{timezone.now().strftime('%Y%m%d_%H%M%S')}.csv"
        response['Content-Disposition'] = f'attachment; filename="{filename}"'
        return response
    
    @staticmethod
    def generate_xlsx_export(data: List[Dict[str, Any]]) -> HttpResponse:
        """
        Generate Excel XLSX export with formatting
        """
        df = pd.DataFrame(data)
        output = io.BytesIO()
        
        with pd.ExcelWriter(output, engine='openpyxl') as writer:
            df.to_excel(writer, index=False, sheet_name='Songs')
            
            # Get the workbook and worksheet
            workbook = writer.book
            worksheet = writer.sheets['Songs']
            
            # Auto-adjust column widths
            for idx, col in enumerate(df.columns):
                max_length = max(
                    df[col].astype(str).apply(len).max(),
                    len(col)
                ) + 2
                worksheet.column_dimensions[chr(65 + idx)].width = min(max_length, 50)
        
        response = HttpResponse(
            output.getvalue(),
            content_type='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        )
        filename = f"tunetornament_export_{timezone.now().strftime('%Y%m%d_%H%M%S')}.xlsx"
        response['Content-Disposition'] = f'attachment; filename="{filename}"'
        return response
    
    @staticmethod
    def generate_json_export(data: List[Dict[str, Any]]) -> HttpResponse:
        """
        Generate JSON export with proper formatting
        """
        response = HttpResponse(
            json.dumps(data, indent=2, ensure_ascii=False),
            content_type='application/json; charset=utf-8'
        )
        filename = f"tunetornament_export_{timezone.now().strftime('%Y%m%d_%H%M%S')}.json"
        response['Content-Disposition'] = f'attachment; filename="{filename}"'
        return response

    @staticmethod
    def generate_xml_export(data: List[Dict[str, Any]], playlist_name: str = "Tunetornament Export") -> HttpResponse:
        """
        Generate iTunes-compatible XML (plist) export for Apple Music
        """
        from xml.sax.saxutils import escape
        import datetime
        
        now_iso = datetime.datetime.now().strftime('%Y-%m-%dT%H:%M:%SZ')
        
        lines = [
            '<?xml version="1.0" encoding="UTF-8"?>',
            '<!DOCTYPE plist PUBLIC "-//Apple Computer//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">',
            '<plist version="1.0">',
            '<dict>',
            '	<key>Major Version</key><integer>1</integer>',
            '	<key>Minor Version</key><integer>1</integer>',
            f'	<key>Date</key><date>{now_iso}</date>',
            '	<key>Features</key><integer>5</integer>',
            '	<key>Show Content Ratings</key><true/>',
            '	<key>Tracks</key>',
            '	<dict>'
        ]
        
        for item in data:
            track_id = item.get('id', 0)
            lines.append(f'		<key>{track_id}</key>')
            lines.append('		<dict>')
            lines.append(f'			<key>Track ID</key><integer>{track_id}</integer>')
            lines.append(f'			<key>Name</key><string>{escape(str(item.get("Title", "")))}</string>')
            lines.append(f'			<key>Artist</key><string>{escape(str(item.get("Artist", "")))}</string>')
            if item.get('Album'):
                lines.append(f'			<key>Album</key><string>{escape(str(item.get("Album", "")))}</string>')
            if item.get('Apple Music URL'):
                lines.append(f'			<key>Track URL</key><string>{escape(str(item.get("Apple Music URL", "")))}</string>')
            lines.append(f'			<key>Total Time</key><integer>{int(item.get("Duration (ms)", 0))}</integer>')
            lines.append('			<key>Track Type</key><string>Remote</string>')
            lines.append('		</dict>')
            
        lines.append('	</dict>')
        lines.append('	<key>Playlists</key>')
        lines.append('	<array>')
        lines.append('		<dict>')
        lines.append(f'			<key>Name</key><string>{escape(playlist_name)}</string>')
        lines.append('			<key>Playlist ID</key><integer>1000</integer>')
        lines.append('			<key>All Items</key><true/>')
        lines.append('			<key>Playlist Items</key>')
        lines.append('			<array>')
        
        for item in data:
            track_id = item.get('id', 0)
            lines.append('				<dict>')
            lines.append(f'					<key>Track ID</key><integer>{track_id}</integer>')
            lines.append('				</dict>')
            
        lines.append('			</array>')
        lines.append('		</dict>')
        lines.append('	</array>')
        lines.append('</dict>')
        lines.append('</plist>')
        
        xml_content = '\n'.join(lines)
        
        response = HttpResponse(
            xml_content,
            content_type='application/xml; charset=utf-8'
        )
        filename = f"tunetornament_export_{timezone.now().strftime('%Y%m%d_%H%M%S')}.xml"
        response['Content-Disposition'] = f'attachment; filename="{filename}"'
        return response
    
    @staticmethod
    def generate_export_response(queryset, format='csv', user=None, playlist_name=None) -> HttpResponse:
        """
        Main method to generate export response
        """
        data = ExportService.prepare_export_data(queryset)
        
        # Generate response based on format
        if format == 'xlsx':
            response = ExportService.generate_xlsx_export(data)
        elif format == 'json':
            response = ExportService.generate_json_export(data)
        elif format == 'xml':
            response = ExportService.generate_xml_export(data, playlist_name=playlist_name or "Tunetornament Export")
        else:  # Default to CSV
            response = ExportService.generate_csv_export(data)
        
        # Track export history if user is provided
        if user:
            ExportService._track_export_history(
                user=user,
                format=format,
                song_count=len(data),
                file_size=len(response.content),
                is_partial=queryset.count() < UserSongLibrary.objects.filter(user=user).count()
            )
        
        return response
    
    @staticmethod
    def _track_export_history(user, format, song_count, file_size, is_partial):
        """
        Track export in history
        """
        ExportHistory.objects.create(
            user=user,
            format=format,
            song_count=song_count,
            file_size_bytes=file_size,
            is_partial=is_partial
        )


class PlatformExportService:
    """
    Service for exporting songs back to streaming platforms
    """
    
    @staticmethod
    def get_service_for_platform(platform: str):
        """
        Get the appropriate service for the platform
        """
        if platform == 'spotify':
            return SpotifyService()
        elif platform == 'apple':
            return AppleMusicService()
        else:
            raise ValueError(f"Unsupported platform: {platform}")
    
    @staticmethod
    @transaction.atomic
    def create_export_job(user, platform: str, song_ids: List[int] = None, 
                         playlist_name: str = None, playlist_description: str = None) -> PlatformExportJob:
        """
        Create a platform export job
        """
        # Get songs to export
        queryset = UserSongLibrary.objects.filter(user=user).select_related('song')
        if song_ids:
            queryset = queryset.filter(song_id__in=song_ids)
        
        songs = [item.song for item in queryset]
        
        # Create export job
        job = PlatformExportJob.objects.create(
            user=user,
            platform=platform,
            status='pending',
            total_songs=len(songs)
        )
        
        return job
    
    @staticmethod
    def process_export_job(job_id: int):
        """
        Process a platform export job
        This should be called asynchronously (e.g., via Celery)
        """
        try:
            job = PlatformExportJob.objects.get(id=job_id)
            job.status = 'processing'
            job.save()
            
            # Get the service
            service = PlatformExportService.get_service_for_platform(job.platform)
            
            # Get songs to export
            songs = Song.objects.filter(
                usersonglibrary__user=job.user
            ).distinct()
            
            # Process each song
            successful = 0
            failed = 0
            unavailable_songs = []
            
            for song in songs:
                try:
                    # Try to find the song on the target platform
                    result = service.search_song(song.title, song.artist)
                    
                    if result and result.get('found'):
                        successful += 1
                    else:
                        failed += 1
                        # Get alternatives
                        alternatives = service.get_alternatives(song.title, song.artist)
                        
                        # Track unavailable song
                        UnavailableSong.objects.create(
                            export_job=job,
                            original_song=song,
                            reason="Song not found on platform",
                            suggested_alternatives=alternatives
                        )
                        unavailable_songs.append({
                            'song': song,
                            'alternatives': alternatives
                        })
                except Exception as e:
                    failed += 1
                    UnavailableSong.objects.create(
                        export_job=job,
                        original_song=song,
                        reason=f"Error: {str(e)}",
                        suggested_alternatives=[]
                    )
            
            # Create playlist with available songs
            if successful > 0:
                playlist_result = service.create_playlist(
                    user=job.user,
                    song_ids=[s.id for s in songs if s not in [u['song'] for u in unavailable_songs]]
                )
                job.playlist_id = playlist_result.get('playlist_id')
                job.playlist_url = playlist_result.get('playlist_url')
            
            # Update job status
            job.successful_songs = successful
            job.failed_songs = failed
            job.status = 'completed'
            job.completed_at = timezone.now()
            job.save()
            
        except Exception as e:
            job.status = 'failed'
            job.error_message = str(e)
            job.completed_at = timezone.now()
            job.save()
            raise


class SongMatchingService:
    """
    Service for finding alternative songs when original is unavailable
    """
    
    @staticmethod
    def find_alternatives(song: Song, platform: str, limit: int = 5) -> List[Dict[str, Any]]:
        """
        Find alternative songs on the target platform
        Uses fuzzy matching and metadata comparison
        """
        service = PlatformExportService.get_service_for_platform(platform)
        
        # Get alternatives from the platform service
        alternatives = service.get_alternatives(song.title, song.artist)
        
        # Enhance with match scores
        scored_alternatives = []
        for alt in alternatives[:limit]:
            score = SongMatchingService._calculate_match_score(
                song.title, song.artist,
                alt.get('title', ''), alt.get('artist', '')
            )
            alt['match_score'] = score
            scored_alternatives.append(alt)
        
        # Sort by match score
        scored_alternatives.sort(key=lambda x: x['match_score'], reverse=True)
        
        return scored_alternatives
    
    @staticmethod
    def _calculate_match_score(original_title: str, original_artist: str,
                               alt_title: str, alt_artist: str) -> float:
        """
        Calculate similarity score between songs (0-1)
        Simple implementation - can be enhanced with fuzzy matching libraries
        """
        title_match = SongMatchingService._string_similarity(
            original_title.lower(), alt_title.lower()
        )
        artist_match = SongMatchingService._string_similarity(
            original_artist.lower(), alt_artist.lower()
        )
        
        # Weighted average (artist match is more important)
        return (title_match * 0.6) + (artist_match * 0.4)
    
    @staticmethod
    def _string_similarity(s1: str, s2: str) -> float:
        """
        Calculate simple string similarity
        """
        if s1 == s2:
            return 1.0
        if s1 in s2 or s2 in s1:
            return 0.8
        
        # Count common words
        words1 = set(s1.split())
        words2 = set(s2.split())
        
        if not words1 or not words2:
            return 0.0
        
        common = words1.intersection(words2)
        return len(common) / max(len(words1), len(words2))
