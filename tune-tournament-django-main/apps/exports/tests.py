from django.test import TestCase
from django.contrib.auth import get_user_model
from rest_framework.test import APITestCase, APIClient
from rest_framework import status
from apps.music.models import Song, UserSongLibrary
from .models import ExportHistory, PlatformExportJob, UnavailableSong
from .services import ExportService, PlatformExportService, SongMatchingService
import json

User = get_user_model()


class ExportServiceTests(TestCase):
    """Test export service functionality"""
    
    def setUp(self):
        self.user = User.objects.create_user(
            email='test@example.com',
            password='testpass123'
        )
        
        # Create test songs
        self.song1 = Song.objects.create(
            title='Test Song 1',
            artist='Test Artist 1',
            album='Test Album 1',
            duration_ms=180000,
            source_platform='spotify',
            external_id='spotify_1'
        )
        
        self.song2 = Song.objects.create(
            title='Test Song 2',
            artist='Test Artist 2',
            album='Test Album 2',
            duration_ms=200000,
            source_platform='apple',
            external_id='apple_1'
        )
        
        # Add to user library
        UserSongLibrary.objects.create(user=self.user, song=self.song1)
        UserSongLibrary.objects.create(user=self.user, song=self.song2)
    
    def test_prepare_export_data(self):
        """Test data preparation for export"""
        queryset = UserSongLibrary.objects.filter(user=self.user)
        data = ExportService.prepare_export_data(queryset)
        
        self.assertEqual(len(data), 2)
        self.assertEqual(data[0]['Song Title'], 'Test Song 1')
        self.assertEqual(data[1]['Artist'], 'Test Artist 2')
        self.assertIn('Duration (mm:ss)', data[0])
    
    def test_format_duration(self):
        """Test duration formatting"""
        duration_str = ExportService._format_duration(180000)
        self.assertEqual(duration_str, '3:00')
        
        duration_str = ExportService._format_duration(125000)
        self.assertEqual(duration_str, '2:05')


class ExportAPITests(APITestCase):
    """Test export API endpoints"""
    
    def setUp(self):
        self.user = User.objects.create_user(
            email='test@example.com',
            password='testpass123'
        )
        self.client = APIClient()
        self.client.force_authenticate(user=self.user)
        
        # Create test songs
        self.song1 = Song.objects.create(
            title='Test Song 1',
            artist='Test Artist 1',
            album='Test Album 1',
            duration_ms=180000,
            source_platform='spotify',
            external_id='spotify_1'
        )
        
        self.song2 = Song.objects.create(
            title='Test Song 2',
            artist='Test Artist 2',
            album='Test Album 2',
            duration_ms=200000,
            source_platform='apple',
            external_id='apple_1'
        )
        
        # Add to user library
        UserSongLibrary.objects.create(user=self.user, song=self.song1)
        UserSongLibrary.objects.create(user=self.user, song=self.song2)
    
    def test_export_songs_csv(self):
        """Test CSV export"""
        # Debug: Check if songs exist
        song_count = UserSongLibrary.objects.filter(user=self.user).count()
        print(f"DEBUG: User has {song_count} songs in library")
        
        # Test 1: Call view directly to verify logic
        from rest_framework.test import APIRequestFactory, force_authenticate
        from .views import ExportSongsView
        
        factory = APIRequestFactory()
        request = factory.get('/api/exports/songs/?export_format=csv')
        force_authenticate(request, user=self.user)
        view = ExportSongsView.as_view()
        response = view(request)
        
        print(f"DEBUG: Direct view call status: {response.status_code}")
        if response.status_code != 200:
             print(f"DEBUG: Direct view call content: {response.data}")

        # Test 2: Client call (URL routing)
        response = self.client.get('/api/exports/songs/?export_format=csv')
        
        # Debug output
        if response.status_code != status.HTTP_200_OK:
            print(f"DEBUG: Response status: {response.status_code}")
            print(f"DEBUG: Response content: {response.content}")
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response['Content-Type'], 'text/csv; charset=utf-8')
        self.assertIn('attachment', response['Content-Disposition'])
        
        # Check export history was created (2 calls = 2 history records)
        self.assertEqual(ExportHistory.objects.filter(user=self.user).count(), 2)
        history = ExportHistory.objects.first() # Most recent
        self.assertEqual(history.format, 'csv')
        self.assertEqual(history.song_count, 2)
    
    def test_export_songs_xlsx(self):
        """Test Excel export"""
        response = self.client.get('/api/exports/songs/?export_format=xlsx')
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIn('spreadsheetml', response['Content-Type'])
    
    def test_export_songs_json(self):
        """Test JSON export"""
        response = self.client.get('/api/exports/songs/?export_format=json')
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response['Content-Type'], 'application/json; charset=utf-8')
    
    def test_export_selected_songs(self):
        """Test exporting only selected songs"""
        response = self.client.get(
            f'/api/exports/songs/?export_format=csv&song_ids={self.song1.id}'
        )
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        
        # Check export history
        history = ExportHistory.objects.first()
        self.assertEqual(history.song_count, 1)
        self.assertTrue(history.is_partial)
    
    def test_export_invalid_song_ids(self):
        """Test exporting with invalid song IDs format"""
        response = self.client.get(
            '/api/exports/songs/?export_format=csv&song_ids=not-a-number'
        )
        
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
    
    def test_export_no_songs(self):
        """Test export when user has no songs"""
        # Remove all songs from library
        UserSongLibrary.objects.filter(user=self.user).delete()
        
        response = self.client.get('/api/exports/songs/')
        self.assertEqual(response.status_code, status.HTTP_404_NOT_FOUND)
    
    def test_export_history_list(self):
        """Test export history listing"""
        # Create some export history
        ExportHistory.objects.create(
            user=self.user,
            format='csv',
            song_count=2,
            file_size_bytes=1024
        )
        
        response = self.client.get('/api/exports/history/')
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data), 1)
        self.assertEqual(response.data[0]['format'], 'csv')
    
    def test_export_stats(self):
        """Test export statistics endpoint"""
        # Create some history
        ExportHistory.objects.create(
            user=self.user,
            format='csv',
            song_count=2,
            file_size_bytes=1024
        )
        ExportHistory.objects.create(
            user=self.user,
            format='xlsx',
            song_count=5,
            file_size_bytes=2048
        )
        
        response = self.client.get('/api/exports/stats/')
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['total_file_exports'], 2)
        self.assertEqual(response.data['total_songs_exported'], 7)
        self.assertEqual(response.data['exports_by_format']['csv'], 1)


class PlatformExportTests(APITestCase):
    """Test platform export functionality"""
    
    def setUp(self):
        self.user = User.objects.create_user(
            email='test@example.com',
            password='testpass123'
        )
        self.client = APIClient()
        self.client.force_authenticate(user=self.user)
        
        # Create test songs
        self.song1 = Song.objects.create(
            title='Test Song 1',
            artist='Test Artist 1',
            album='Test Album 1',
            duration_ms=180000,
            source_platform='spotify',
            external_id='spotify_1'
        )
        
        UserSongLibrary.objects.create(user=self.user, song=self.song1)
    
    def test_create_platform_export_spotify(self):
        """Test creating Spotify export job"""
        response = self.client.post(
            '/api/exports/platform/',
            {
                'platform': 'spotify',
                'playlist_name': 'My Playlist'
            },
            format='json'
        )
        
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['platform'], 'spotify')
        self.assertIn('playlist_url', response.data)
        
        # Check job was created
        self.assertEqual(PlatformExportJob.objects.count(), 1)
        job = PlatformExportJob.objects.first()
        self.assertEqual(job.platform, 'spotify')
        self.assertEqual(job.status, 'completed')
    
    def test_create_platform_export_apple(self):
        """Test creating Apple Music export job"""
        response = self.client.post(
            '/api/exports/platform/',
            {
                'platform': 'apple',
                'playlist_name': 'My Apple Playlist'
            },
            format='json'
        )
        
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['platform'], 'apple')
    
    def test_create_platform_export_invalid_platform(self):
        """Test creating export with invalid platform"""
        response = self.client.post(
            '/api/exports/platform/',
            {'platform': 'invalid'},
            format='json'
        )
        
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
    
    def test_platform_export_job_list(self):
        """Test listing platform export jobs"""
        # Create a job
        job = PlatformExportJob.objects.create(
            user=self.user,
            platform='spotify',
            status='completed',
            total_songs=5,
            successful_songs=4,
            failed_songs=1
        )
        
        response = self.client.get('/api/exports/platform/jobs/')
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data), 1)
        self.assertEqual(response.data[0]['platform'], 'spotify')
        self.assertEqual(response.data[0]['success_rate'], 80.0)
    
    def test_platform_export_job_detail(self):
        """Test getting platform export job details"""
        job = PlatformExportJob.objects.create(
            user=self.user,
            platform='spotify',
            status='completed',
            total_songs=5,
            successful_songs=5,
            failed_songs=0
        )
        
        response = self.client.get(f'/api/exports/platform/jobs/{job.id}/')
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['id'], job.id)


class SongMatchingTests(TestCase):
    """Test song matching service"""
    
    def setUp(self):
        self.song = Song.objects.create(
            title='Test Song',
            artist='Test Artist',
            album='Test Album',
            duration_ms=180000,
            source_platform='spotify',
            external_id='spotify_1'
        )
    
    def test_string_similarity(self):
        """Test string similarity calculation"""
        # Exact match
        score = SongMatchingService._string_similarity('test', 'test')
        self.assertEqual(score, 1.0)
        
        # Substring match
        score = SongMatchingService._string_similarity('test', 'test song')
        self.assertEqual(score, 0.8)
        
        # Partial word match
        score = SongMatchingService._string_similarity('hello world', 'hello there')
        self.assertGreater(score, 0)
    
    def test_calculate_match_score(self):
        """Test match score calculation"""
        score = SongMatchingService._calculate_match_score(
            'Test Song', 'Test Artist',
            'Test Song', 'Test Artist'
        )
        self.assertEqual(score, 1.0)
        
        score = SongMatchingService._calculate_match_score(
            'Test Song', 'Test Artist',
            'Different Song', 'Test Artist'
        )
        self.assertLess(score, 1.0)
        self.assertGreater(score, 0)


class SongAlternativesAPITests(APITestCase):
    """Test song alternatives API"""
    
    def setUp(self):
        self.user = User.objects.create_user(
            email='test@example.com',
            password='testpass123'
        )
        self.client = APIClient()
        self.client.force_authenticate(user=self.user)
        
        self.song = Song.objects.create(
            title='Test Song',
            artist='Test Artist',
            album='Test Album',
            duration_ms=180000,
            source_platform='spotify',
            external_id='spotify_1'
        )
        
        UserSongLibrary.objects.create(user=self.user, song=self.song)
    
    def test_get_alternatives(self):
        """Test getting song alternatives"""
        response = self.client.get(
            f'/api/exports/songs/{self.song.id}/alternatives/?platform=spotify'
        )
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIn('alternatives', response.data)
        self.assertIn('original_song', response.data)
        self.assertGreater(len(response.data['alternatives']), 0)
    
    def test_get_alternatives_invalid_platform(self):
        """Test getting alternatives with invalid platform"""
        response = self.client.get(
            f'/api/exports/songs/{self.song.id}/alternatives/?platform=invalid'
        )
        
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
    
    def test_get_alternatives_song_not_in_library(self):
        """Test getting alternatives for song not in user's library"""
        other_song = Song.objects.create(
            title='Other Song',
            artist='Other Artist',
            album='Other Album',
            duration_ms=180000,
            source_platform='spotify',
            external_id='spotify_2'
        )
        
        response = self.client.get(
            f'/api/exports/songs/{other_song.id}/alternatives/?platform=spotify'
        )
        
        self.assertEqual(response.status_code, status.HTTP_404_NOT_FOUND)


class ModelTests(TestCase):
    """Test export models"""
    
    def setUp(self):
        self.user = User.objects.create_user(
            email='test@example.com',
            password='testpass123'
        )
    
    def test_export_history_creation(self):
        """Test creating export history"""
        history = ExportHistory.objects.create(
            user=self.user,
            format='csv',
            song_count=10,
            file_size_bytes=2048,
            is_partial=False
        )
        
        self.assertEqual(str(history), f"{self.user.email} - csv - {history.created_at.strftime('%Y-%m-%d %H:%M')}")
        self.assertEqual(history.song_count, 10)
    
    def test_platform_export_job_creation(self):
        """Test creating platform export job"""
        job = PlatformExportJob.objects.create(
            user=self.user,
            platform='spotify',
            status='pending',
            total_songs=5
        )
        
        self.assertEqual(str(job), f"{self.user.email} - spotify - pending")
        self.assertEqual(job.successful_songs, 0)
    
    def test_unavailable_song_creation(self):
        """Test creating unavailable song record"""
        song = Song.objects.create(
            title='Test Song',
            artist='Test Artist',
            album='Test Album',
            duration_ms=180000,
            source_platform='spotify',
            external_id='spotify_1'
        )
        
        job = PlatformExportJob.objects.create(
            user=self.user,
            platform='apple',
            status='processing',
            total_songs=1
        )
        
        unavailable = UnavailableSong.objects.create(
            export_job=job,
            original_song=song,
            reason='Not found',
            suggested_alternatives=[
                {'title': 'Alternative', 'artist': 'Test Artist'}
            ]
        )
        
        self.assertEqual(str(unavailable), f"{song.title} - apple")
        self.assertEqual(len(unavailable.suggested_alternatives), 1)
