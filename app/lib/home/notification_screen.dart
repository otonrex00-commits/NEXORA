import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'public_profile_screen.dart';
import 'profile_privacy_screen.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});
  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> items = [];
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
      : items.isEmpty ? const Center(child: Text('You are all caught up.'))
      : ListView.builder(padding: const EdgeInsets.all(12), itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          final unread = item['read_at'] == null;
          return Card(child: ListTile(
            onTap: () => openNotification(item),
            leading: Icon(unread ? Icons.notifications_active_outlined : Icons.notifications_none,
              color: unread ? const Color(0xFF9BAAFF) : Theme.of(context).colorScheme.onSurfaceVariant),
            title: Text((item['title'] ?? item['notification_type'] ?? 'Update').toString()),
            subtitle: Text((item['body'] ?? '').toString()),
            trailing: unread ? const Icon(Icons.circle, size: 8, color: Color(0xFF9BAAFF)) : null,
          ));
        })),
  );
}
