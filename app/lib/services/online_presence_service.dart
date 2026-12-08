import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Publishes an opt-in heartbeat while the authenticated app is foregrounded.
/// Presence becomes stale after two minutes if the app is closed unexpectedly.
class OnlinePresenceService with WidgetsBindingObserver {
  OnlinePresenceService._();

  static final OnlinePresenceService instance = OnlinePresenceService._();

  final SupabaseClient _db = Supabase.instance.client;
  Timer? _heartbeatTimer;
  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    await refresh();
    _heartbeatTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => refresh(),
    );
  }

  Future<void> refresh() async {
    final user = _db.auth.currentUser;
    if (user == null) return;
    try {
      final preferences = await _db
          .from('user_preferences')
          .select('show_online_status')
          .eq('user_id', user.id)
          .maybeSingle();
      if (preferences?['show_online_status'] == false) {
        await _db.from('user_presence').delete().eq('user_id', user.id);
        return;
      }
      await _db.from('user_presence').upsert({
        'user_id': user.id,
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id');
    } catch (_) {
      // Presence is best-effort and must never block navigation or messaging.
    }
  }

  Future<void> _markAway() async {
    final user = _db.auth.currentUser;
    if (user == null) return;
    try {
      final away = DateTime.now().toUtc().subtract(const Duration(minutes: 3));
      await _db.from('user_presence').upsert({
        'user_id': user.id,
        'last_seen_at': away.toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id');
    } catch (_) {
      // A stale timestamp is safe; clients treat it as offline.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _markAway();
    }
  }

  Future<void> stop() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    if (_started) {
      WidgetsBinding.instance.removeObserver(this);
      await _markAway();
    }
    _started = false;
  }
}
