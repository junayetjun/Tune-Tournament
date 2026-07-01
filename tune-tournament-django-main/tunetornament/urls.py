from django.contrib import admin
from django.urls import path, include
from django.conf import settings
from django.conf.urls.static import static
from rest_framework import permissions
from drf_yasg.views import get_schema_view
from drf_yasg import openapi

schema_view = get_schema_view(
   openapi.Info(
      title="Tunetornament API",
      default_version='v1',
      description="API documentation for Tunetornament App",
      terms_of_service="https://www.google.com/policies/terms/",
      contact=openapi.Contact(email="contact@tunetornament.local"),
      license=openapi.License(name="BSD License"),
   ),
   public=True,
   permission_classes=(permissions.AllowAny,),
)

from .views import api_root

urlpatterns = [
    path('', api_root, name='api_root'),
    path('admin/', admin.site.urls),
    
    # Auth & Users
    path('api/auth/', include('apps.users.urls')),
    path('api/auth/social/', include('social_django.urls', namespace='social')),
    
    # Domain Apps
    path('api/music/', include('apps.music.urls')),
    path('api/playlists/', include('apps.playlists.urls')),
    path('api/tournaments/', include('apps.tournaments.urls')),
    path('api/exports/', include('apps.exports.urls')),
    path('api/integrations/', include('apps.integrations.urls')),

    # Documentation
    path('swagger<format>/', schema_view.without_ui(cache_timeout=0), name='schema-json'),
    path('swagger/', schema_view.with_ui('swagger', cache_timeout=0), name='schema-swagger-ui'),
    path('redoc/', schema_view.with_ui('redoc', cache_timeout=0), name='schema-redoc'),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
