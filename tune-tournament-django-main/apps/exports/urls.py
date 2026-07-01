from django.urls import path
from .views import (
    ExportSongsView,
    ExportHistoryListView,
    PlatformExportCreateView,
    PlatformExportJobListView,
    PlatformExportJobDetailView,
    SongAlternativesView,
    ExportStatsView
)

urlpatterns = [
    # File exports
    path('songs/', ExportSongsView.as_view(), name='export-songs'),
    path('history/', ExportHistoryListView.as_view(), name='export-history'),
    path('stats/', ExportStatsView.as_view(), name='export-stats'),
    
    # Platform exports (to Spotify/Apple Music)
    path('platform/', PlatformExportCreateView.as_view(), name='platform-export-create'),
    path('platform/jobs/', PlatformExportJobListView.as_view(), name='platform-export-list'),
    path('platform/jobs/<int:pk>/', PlatformExportJobDetailView.as_view(), name='platform-export-detail'),
    
    # Song alternatives
    path('songs/<int:song_id>/alternatives/', SongAlternativesView.as_view(), name='song-alternatives'),
]
