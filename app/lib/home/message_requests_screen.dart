import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MessageRequestsScreen extends StatefulWidget {
  const MessageRequestsScreen({super.key});

  @override
  State<MessageRequestsScreen> createState() => _MessageRequestsScreenState();
}

class _MessageRequestsScreenState extends State<MessageRequestsScreen> {
  final db = Supabase.instance.client;
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> requests = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (!mounted) return;
    setState(() { loading = true; error = null; });
    try {
      final uid = db.auth.currentUser?.id;
      if (uid == null) throw Exception('Sign in again to view message requests.');
      final data = await db.from('message_requests')
          .select('id,requester_user_id,initial_message,created_at')
          .eq('recipient_user_id', uid)
          .eq('status', 'pending')
          .order('created_at', ascending: false);
      final items = List<Map<String, dynamic>>.from(data);
      final ids = items.map((e) => e['requester_user_id'].toString()).toSet().toList();
      Map<String, Map<String, dynamic>> profiles = {};
      if (ids.isNotEmpty) {
        final rows = await db.from('profiles')
            .select('id,username,display_name,avatar_path')
            .inFilter('id', ids);
        profiles = {
          for (final row in List<Map<String, dynamic>>.from(rows))
            row['id'].toString(): row,
        };
      }
      for (final item in items) {
        item['profile'] = profiles[item['requester_user_id'].toString()] ?? {};
      }
      if (mounted) setState(() => requests = items);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> handle(Map<String, dynamic> item, bool accept) async {
    final id = item['id'].toString();
    try {
      if (accept) {
        await db.rpc('accept_dm_request', params: {'p_request_id': id});
      } else {
        await db.rpc('decline_dm_request', params: {'p_request_id': id});
      }
      if (!mounted) return;
      setState(() => requests.removeWhere((row) => row['id'].toString() == id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(accept ? 'Request accepted. Conversation added to Connect.' : 'Request declined.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to ${accept ? 'accept' : 'decline'} request: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Message requests'),
        actions: [IconButton(tooltip: 'Refresh', onPressed: load, icon: const Icon(Icons.refresh))],
      ),
      body: RefreshIndicator(
        onRefresh: load,
        child: loading
            ? ListView(children: const [SizedBox(height: 260, child: Center(child: CircularProgressIndicator()))])
            : error != null
                ? ListView(children: [
                    const SizedBox(height: 80),
                    Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load requests.\n$error', textAlign: TextAlign.center))),
                    Center(child: FilledButton.tonal(onPressed: load, child: const Text('Try again'))),
                  ])
                : requests.isEmpty
                    ? ListView(children: const [
                        SizedBox(height: 90),
                        Icon(Icons.mark_chat_unread_outlined, size: 42),
                        SizedBox(height: 12),
                        Center(child: Text('No message requests', style: TextStyle(fontWeight: FontWeight.w700))),
                        SizedBox(height: 6),
                        Center(child: Text('New requests from people you do not follow will appear here.')),
                      ])
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: requests.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = requests[index];
                          final profile = item['profile'] as Map<String, dynamic>? ?? {};
                          final username = (profile['username'] ?? 'NEXORA member').toString();
                          final display = (profile['display_name'] ?? username).toString();
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  const CircleAvatar(child: Icon(Icons.person_outline)),
                                  const SizedBox(width: 12),
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(display, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text('@$username', style: Theme.of(context).textTheme.bodySmall),
                                  ])),
                                  Text(_date(item['created_at']), style: Theme.of(context).textTheme.labelSmall),
                                ]),
                                const SizedBox(height: 12),
                                Text((item['initial_message'] ?? '').toString()),
                                const SizedBox(height: 14),
                                Row(children: [
                                  Expanded(child: OutlinedButton(
                                    onPressed: () => handle(item, false),
                                    child: const Text('Decline'),
                                  )),
                                  const SizedBox(width: 10),
                                  Expanded(child: FilledButton(
                                    onPressed: () => handle(item, true),
                                    child: const Text('Accept'),
                                  )),
                                ]),
                              ]),
                            ),
                          );
                        },
                      ),
      ),
    );
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse((value ?? '').toString())?.toLocal();
    if (date == null) return '';
    final now = DateTime.now();
    if (date.year == now.year && date.month == now.month && date.day == now.day) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    return '${date.day}/${date.month}/${date.year}';
  }
}
