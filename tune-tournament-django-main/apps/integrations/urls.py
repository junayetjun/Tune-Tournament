from django.urls import path
from .views import (
    ReExportPlaylistView, 
    IntegrationPlaylistsView, 
    IntegrationSongsView, 
    IntegrationSearchView,
    SpotifyAuthURLView,
    SpotifyCallbackView,
    AppleMusicTokenView,
    AppleAuthPageView,
    AppleAuthSuccessView,
    AppleMusicDebugView,
    UserIntegrationsView,
    DisconnectIntegrationView
)

urlpatterns = [
    path('re-export/', ReExportPlaylistView.as_view(), name='re_export_playlist'),
    path('playlists/', IntegrationPlaylistsView.as_view(), name='integration_playlists'),
    path('songs/', IntegrationSongsView.as_view(), name='integration_songs'),
    path('search/', IntegrationSearchView.as_view(), name='integration_search'),
    
    # Auth Endpoints
    path('spotify/auth/', SpotifyAuthURLView.as_view(), name='spotify_auth_url'),
    path('spotify/callback/', SpotifyCallbackView.as_view(), name='spotify_callback'),
    path('apple/token/', AppleMusicTokenView.as_view(), name='apple_token'),
    path('apple/auth/', AppleAuthPageView.as_view(), name='apple_auth_page'),
    path('apple/success/', AppleAuthSuccessView.as_view(), name='apple_auth_success'),
    path('apple/test/', AppleMusicDebugView.as_view(), name='apple_test_debug'),
    path('list/', UserIntegrationsView.as_view(), name='user_integrations_list'),
    path('disconnect/', DisconnectIntegrationView.as_view(), name='disconnect_integration'),
]
