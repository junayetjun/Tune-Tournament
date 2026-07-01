from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework import status
from .services import RankingService
from apps.music.serializers import SongSerializer

class GetMatchupView(APIView):
    def get(self, request):
        song_a, song_b = RankingService.get_matchup(request.user)
        if not song_a or not song_b:
            return Response({"error": "Need at least 2 songs in library"}, status=status.HTTP_400_BAD_REQUEST)
        
        return Response({
            "song_a": SongSerializer(song_a).data,
            "song_b": SongSerializer(song_b).data
        })

class RecordMatchResultView(APIView):
    def post(self, request):
        song_a_id = request.data.get('song_a_id')
        song_b_id = request.data.get('song_b_id')
        winner_id = request.data.get('winner_id')

        if not all([song_a_id, song_b_id, winner_id]):
            return Response({"error": "Missing data"}, status=status.HTTP_400_BAD_REQUEST)

        match = RankingService.record_result(request.user, song_a_id, song_b_id, winner_id)
        return Response({"status": "Match recorded", "match_id": match.id})
