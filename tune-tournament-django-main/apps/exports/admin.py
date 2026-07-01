from django.contrib import admin
from .models import ExportHistory, PlatformExportJob, UnavailableSong


@admin.register(ExportHistory)
class ExportHistoryAdmin(admin.ModelAdmin):
    list_display = ('user', 'format', 'song_count', 'file_size_bytes', 'is_partial', 'created_at')
    list_filter = ('format', 'is_partial', 'created_at')
    search_fields = ('user__email',)
    readonly_fields = ('created_at',)
    date_hierarchy = 'created_at'
    
    def has_add_permission(self, request):
        return False  # Exports are created programmatically


@admin.register(PlatformExportJob)
class PlatformExportJobAdmin(admin.ModelAdmin):
    list_display = (
        'user', 'platform', 'status', 'total_songs', 
        'successful_songs', 'failed_songs', 'created_at'
    )
    list_filter = ('platform', 'status', 'created_at')
    search_fields = ('user__email', 'playlist_id')
    readonly_fields = ('created_at', 'completed_at')
    date_hierarchy = 'created_at'
    
    fieldsets = (
        ('Job Information', {
            'fields': ('user', 'platform', 'status')
        }),
        ('Statistics', {
            'fields': ('total_songs', 'successful_songs', 'failed_songs')
        }),
        ('Platform Details', {
            'fields': ('playlist_id', 'playlist_url')
        }),
        ('Error Information', {
            'fields': ('error_message',),
            'classes': ('collapse',)
        }),
        ('Timestamps', {
            'fields': ('created_at', 'completed_at')
        }),
    )


@admin.register(UnavailableSong)
class UnavailableSongAdmin(admin.ModelAdmin):
    list_display = ('original_song', 'export_job', 'reason', 'created_at')
    list_filter = ('export_job__platform', 'created_at')
    search_fields = ('original_song__title', 'original_song__artist')
    readonly_fields = ('created_at',)
    date_hierarchy = 'created_at'
    
    def has_add_permission(self, request):
        return False  # Created programmatically during export
