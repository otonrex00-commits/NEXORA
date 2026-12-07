import 'package:supabase_flutter/supabase_flutter.dart';

/// Backend access for account-synchronised Nexora games.
/// Score submissions remain provisional until a trusted game validator exists.
class OnlineGamesService {
  OnlineGamesService([SupabaseClient? client])
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  Future<String> createChallenge({
    required String opponentUserId,
    required String gameKey,
    String? conversationId,
  }) async {
    final result = await _db.rpc('create_game_challenge', params: {
      'p_opponent_user_id': opponentUserId,
      'p_game_key': gameKey,
      'p_conversation_id': conversationId,
    });
    return result.toString();
  }

  Future<String> respondToChallenge({
    required String challengeId,
    required bool accept,
  }) async {
    final result = await _db.rpc('respond_game_challenge', params: {
      'p_challenge_id': challengeId,
      'p_accept': accept,
    });
    return result.toString();
  }

  Future<String> submitSoloScore({
    required String gameKey,
    required int score,
  }) async {
    final result = await _db.rpc('submit_solo_game_score', params: {
      'p_game_key': gameKey,
      'p_score': score,
    });
    return result.toString();
  }

  Future<String> submitScore({
    required String challengeId,
    required int score,
  }) async {
    final result = await _db.rpc('submit_game_score', params: {
      'p_challenge_id': challengeId,
      'p_score': score,
    });
    return result.toString();
  }

  Future<List<Map<String, dynamic>>> leaderboard({
    required String gameKey,
    String scope = 'global',
    int limit = 50,
  }) async {
    final rows = await _db.rpc('get_game_leaderboard', params: {
      'p_game_key': gameKey,
      'p_scope': scope,
      'p_limit': limit,
    });
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<int> rewardBalance() async {
    final result = await _db.rpc('get_my_game_reward_balance');
    return (result as num).toInt();
  }

  Future<List<Map<String, dynamic>>> myRewards({int limit = 100}) async {
    final userId = _db.auth.currentUser?.id;
    if (userId == null) throw StateError('Sign in to view your game rewards.');
    final rows = await _db.from('game_reward_ledger')
        .select('id,reward_key,points,created_at,challenge_id')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> challenges({
    int limit = 30,
  }) async {
    final rows = await _db.from('game_challenges')
        .select('id,game_key,challenger_user_id,challenged_user_id,conversation_id,status,expires_at,created_at')
        .order('created_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(rows);
  }
}
