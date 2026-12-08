import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'public_profile_screen.dart';
import 'profile_privacy_screen.dart';
import 'message_requests_screen.dart';
import 'destination_screen.dart';
import 'arcade_screen.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});
  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> items = [];
  int pendingMessageRequests = 0;
  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final data = await Supabase.instance.client.from('notifications')
        .select('id,actor_user_id,entity_id,notification_type,title,body,read_at,created_at')
        .eq('recipient_user_id', Supabase.instance.client.auth.currentUser!.id)
        .order('created_at', ascending: false).limit(100);
      items = List<Map<String, dynamic>>.from(data);
      final requests = await Supabase.instance.client.from('message_requests')
        .select('id').eq('recipient_user_id', Supabase.instance.client.auth.currentUser!.id)
        .eq('status', 'pending');
      pendingMessageRequests = List<Map<String, dynamic>>.from(requests).length;
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> openNotification(Map<String, dynamic> item) async {
    final id = item['id'].toString();
    if (item['read_at'] == null) await markRead(id);
    if (!mounted) return;
    final type = item['notification_type']?.toString() ?? '';
    if (type == 'follow_request') {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const ProfilePrivacyScreen()));
      return;
    }
    if (type == 'game_challenge') {
      final challengeId = item['entity_id']?.toString();
      if (challengeId == null || challengeId.isEmpty) return;
      try {
        final challenge = await Supabase.instance.client.from('game_challenges')
          .select('conversation_id,game_key').eq('id', challengeId).maybeSingle();
        if (!mounted || challenge == null) return;
        final conversationId = challenge['conversation_id']?.toString();
        final gameKey = challenge['game_key']?.toString() ?? 'nexora_match';
        if (conversationId != null && conversationId.isNotEmpty) {
          final conversation = await Supabase.instance.client.from('conversations')
            .select('title').eq('id', conversationId).maybeSingle();
          if (!mounted) return;
          await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => ConversationScreen(
              conversationId: conversationId,
              title: conversation?['title']?.toString() ?? 'Conversation',
            ),
          ));
        } else {
          await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => ArcadeScreen(initialGame: gameKey, challengeId: challengeId),
          ));
        }
      } catch (e) {
        if (mounted) setState(() => error = 'Unable to open game invitation: $e');
      }
      return;
    }

    final actor = item['actor_user_id']?.toString();
    if (actor != null && actor.isNotEmpty) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PublicProfileScreen(userId: actor)));
    }
  }

  Future<void> markRead(String id) async {
    try {
      await Supabase.instance.client.from('notifications').update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id).eq('recipient_user_id', Supabase.instance.client.auth.currentUser!.id);
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: RefreshIndicator(onRefresh: load, child: loading
      ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Text(error!))
      : ListView(padding: const EdgeInsets.all(12), children: [
          if (pendingMessageRequests > 0)
            Card(child: ListTile(
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const MessageRequestsScreen()));
                await load();
              },
              leading: Icon(Icons.mark_chat_unread_outlined, color: Theme.of(context).colorScheme.primary),
              title: const Text('New message requests'),
              subtitle: Text('$pendingMessageRequests pending request${pendingMessageRequests == 1 ? '' : 's'} need your review'),
              trailing: Container(
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(20)),
                alignment: Alignment.center,
                child: Text('$pendingMessageRequests', style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimary, fontSize: 12, fontWeight: FontWeight.w800)),
              ),
            )),
          if (items.isEmpty && pendingMessageRequests == 0)
            const Padding(padding: EdgeInsets.only(top: 100), child: Center(child: Text('You are all caught up.'))),
          ...items.map((item) {
            final unread = item['read_at'] == null;
            return Card(child: ListTile(
              onTap: () => openNotification(item),
              leading: Icon(unread ? Icons.notifications_active_outlined : Icons.notifications_none,
                color: unread ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant),
              title: Text((item['title'] ?? item['notification_type'] ?? 'Update').toString()),
              subtitle: Text((item['body'] ?? '').toString()),
              trailing: unread ? Icon(Icons.circle, size: 8, color: Theme.of(context).colorScheme.primary) : null,
            ));
          }),
        ])),
  );
}
