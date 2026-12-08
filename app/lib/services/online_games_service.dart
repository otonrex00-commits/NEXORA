import 'package:supabase_flutter/supabase_flutter.dart';

/// Backend access for account-synchronised Nexora games.
/// Score submissions remain provisional until a trusted game validator exists.
class OnlineGamesService {
  OnlineGamesService([SupabaseClient? client])
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  String? get currentUserId => _db.auth.currentUser?.id;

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

  Future<Map<String, dynamic>?> duelSession(String challengeId) async {
    final row = await _db.from('game_sessions')
        .select('id,challenge_id,player_x,player_o,board,current_turn,status,winner_user_id,move_count,updated_at')
        .eq('challenge_id', challengeId)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  Stream<List<Map<String, dynamic>>> watchDuelSession(String challengeId) {
    return _db.from('game_sessions')
        .stream(primaryKey: ['id'])
        .eq('challenge_id', challengeId)
        .map((rows) => rows.map((row) => Map<String, dynamic>.from(row)).toList());
  }

  Future<Map<String, dynamic>> makeDuelMove({
    required String sessionId,
    required int cell,
  }) async {
    final result = await _db.rpc('make_duel_move', params: {
      'p_session_id': sessionId,
      'p_cell': cell,
    });
    return Map<String, dynamic>.from(result as Map);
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
