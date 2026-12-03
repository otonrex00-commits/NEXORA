import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
        .select('id,notification_type,title,body,read_at,created_at')
        .eq('recipient_user_id', Supabase.instance.client.auth.currentUser!.id)
        .order('created_at', ascending: false).limit(100);
      items = List<Map<String, dynamic>>.from(data);
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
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
            leading: Icon(unread ? Icons.notifications_active_outlined : Icons.notifications_none,
              color: unread ? const Color(0xFF9BAAFF) : Theme.of(context).colorScheme.onSurfaceVariant),
            title: Text((item['title'] ?? item['notification_type'] ?? 'Update').toString()),
            subtitle: Text((item['body'] ?? '').toString()),
            trailing: unread ? TextButton(onPressed: () => markRead(item['id'].toString()), child: const Text('Read')) : null,
          ));
        })),
  );
}
