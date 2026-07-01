from django.db import models
from django.conf import settings

class UserIntegration(models.Model):
    PLATFORM_CHOICES = [
        ('spotify', 'Spotify'),
        ('apple', 'Apple Music'),
    ]

    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='integrations')
    platform = models.CharField(max_length=20, choices=PLATFORM_CHOICES)
    
    access_token = models.TextField()
    refresh_token = models.TextField(null=True, blank=True)
    expires_at = models.DateTimeField(null=True, blank=True)
    
    external_user_id = models.CharField(max_length=255, null=True, blank=True, help_text="User ID from the platform")
    
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        unique_together = ('user', 'platform')
        indexes = [
            models.Index(fields=['user', 'platform']),
        ]

    def __str__(self):
        return f"{self.user.email} - {self.platform}"
