from django.urls import path
from .views import GetMatchupView, RecordMatchResultView

urlpatterns = [
    path('matchup/', GetMatchupView.as_view(), name='get_matchup'),
    path('record/', RecordMatchResultView.as_view(), name='record_match'),
]
