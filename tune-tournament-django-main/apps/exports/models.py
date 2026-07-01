from django.db import models
from django.conf import settings
from django.core.validators import FileExtensionValidator


class ExportHistory(models.Model):
    """
    Track user export history for analytics and debugging
    """
    FORMAT_CHOICES = [
        ('csv', 'CSV'),
        ('xlsx', 'Excel XLSX'),
        ('json', 'JSON'),
    ]
    
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL, 
        on_delete=models.CASCADE, 
        related_name='export_history'
    )
    format = models.CharField(max_length=10, choices=FORMAT_CHOICES)
    song_count = models.PositiveIntegerField(default=0)
    file_size_bytes = models.PositiveIntegerField(default=0)
    created_at = models.DateTimeField(auto_now_add=True)
    is_partial = models.BooleanField(
        default=False, 
        help_text="True if only selected songs were exported"
    )
    
    class Meta:
        ordering = ['-created_at']
        verbose_name_plural = "Export Histories"
        indexes = [
            models.Index(fields=['user', '-created_at']),
        ]
    
    def __str__(self):
        return f"{self.user.email} - {self.format} - {self.created_at.strftime('%Y-%m-%d %H:%M')}"


class PlatformExportJob(models.Model):
    """
    Track re-export jobs to streaming platforms (Spotify/Apple Music)
    """
    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('processing', 'Processing'),
        ('completed', 'Completed'),
        ('failed', 'Failed'),
    ]
    
    PLATFORM_CHOICES = [
        ('spotify', 'Spotify'),
        ('apple', 'Apple Music'),
    ]
    
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL, 
        on_delete=models.CASCADE, 
        related_name='platform_exports'
    )
    platform = models.CharField(max_length=20, choices=PLATFORM_CHOICES)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='pending')
    total_songs = models.PositiveIntegerField(default=0)
    successful_songs = models.PositiveIntegerField(default=0)
    failed_songs = models.PositiveIntegerField(default=0)
    playlist_id = models.CharField(
        max_length=255, 
        null=True, 
        blank=True,
        help_text="External playlist ID on the platform"
    )
    playlist_url = models.URLField(null=True, blank=True)
    error_message = models.TextField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    completed_at = models.DateTimeField(null=True, blank=True)
    
    class Meta:
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['user', 'status']),
            models.Index(fields=['platform', 'status']),
        ]
    
    def __str__(self):
        return f"{self.user.email} - {self.platform} - {self.status}"


class UnavailableSong(models.Model):
    """
    Track songs that couldn't be found on target platform during re-export
    """
    export_job = models.ForeignKey(
        PlatformExportJob, 
        on_delete=models.CASCADE, 
        related_name='unavailable_songs'
    )
    original_song = models.ForeignKey(
        'music.Song', 
        on_delete=models.CASCADE,
        related_name='export_failures'
    )
    reason = models.CharField(max_length=255, default="Not found on platform")
    suggested_alternatives = models.JSONField(
        default=list,
        help_text="List of alternative songs suggested to user"
    )
    created_at = models.DateTimeField(auto_now_add=True)
    
    class Meta:
        ordering = ['-created_at']
        unique_together = ('export_job', 'original_song')
    
    def __str__(self):
        return f"{self.original_song.title} - {self.export_job.platform}"
