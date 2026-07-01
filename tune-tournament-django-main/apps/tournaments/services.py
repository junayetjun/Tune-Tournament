from apps.music.models import Song
from .models import Match, RatingHistory
from django.db import transaction

class RankingService:
    @staticmethod
    def get_matchup(user):
        """
        Finds two songs in the user's library with the closest ranking scores.
        """
        # Get user's songs ordered by ranking
        user_songs = [us.song for us in user.library.all().order_by('song__rating_score')]
        
        if len(user_songs) < 2:
            return None, None

        # Simple logic: find two adjacent songs in the sorted list
        # In a real app, we might want to randomize which adjacent pair we pick
        import random
        idx = random.randint(0, len(user_songs) - 2)
        return user_songs[idx], user_songs[idx+1]

    @staticmethod
    def record_result(user, song_a_id, song_b_id, winner_id):
        with transaction.atomic():
            song_a = Song.objects.get(id=song_a_id)
            song_b = Song.objects.get(id=song_b_id)
            winner = Song.objects.get(id=winner_id)
            
            match = Match.objects.create(
                user=user,
                song_a=song_a,
                song_b=song_b,
                winner=winner
            )

            loser = song_b if winner == song_a else song_a
            
            # Increment wins and losses
            winner.wins += 1
            loser.losses += 1

            # Elo Calculation
            K = 32
            winner_expected = 1 / (1 + 10 ** ((loser.rating_score - winner.rating_score) / 400.0))
            loser_expected = 1 / (1 + 10 ** ((winner.rating_score - loser.rating_score) / 400.0))

            old_winner_score = winner.rating_score
            old_loser_score = loser.rating_score

            winner.rating_score = old_winner_score + K * (1 - winner_expected)
            loser.rating_score = old_loser_score + K * (0 - loser_expected)
            
            winner.save()
            loser.save()
            
            # Log history
            RatingHistory.objects.create(song=winner, old_score=old_winner_score, new_score=winner.rating_score, match=match)
            RatingHistory.objects.create(song=loser, old_score=old_loser_score, new_score=loser.rating_score, match=match)
            
            return match
