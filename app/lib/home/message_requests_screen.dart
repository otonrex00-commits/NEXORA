import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'public_profile_screen.dart';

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
  List<Map<String, dynamic>> sentRequests = [];
  final Map<String, String> avatarUrls = {};
  int selectedTab = 0;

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
      final results = await Future.wait([
        db.from('message_requests').select('id,requester_user_id,recipient_user_id,initial_message,created_at')
          .eq('recipient_user_id', uid).eq('status', 'pending').order('created_at', ascending: false),
        db.from('message_requests').select('id,requester_user_id,recipient_user_id,initial_message,created_at')
          .eq('requester_user_id', uid).eq('status', 'pending').order('created_at', ascending: false),
      ]);
      final items = List<Map<String, dynamic>>.from(results[0]);
      final sent = List<Map<String, dynamic>>.from(results[1]);
      final ids = <String>{
        ...items.map((e) => e['requester_user_id'].toString()),
        ...sent.map((e) => e['recipient_user_id'].toString()),
      }.toList();
      Map<String, Map<String, dynamic>> profiles = {};
      avatarUrls.clear();
      if (ids.isNotEmpty) {
        final rows = await db.from('profiles').select('id,username,display_name,avatar_path').inFilter('id', ids);
        profiles = {for (final row in List<Map<String, dynamic>>.from(rows)) row['id'].toString(): row};
      }
      for (final item in items) {
        item['profile'] = profiles[item['requester_user_id'].toString()] ?? {};
      }
      for (final item in sent) {
        item['profile'] = profiles[item['recipient_user_id'].toString()] ?? {};
      }
      for (final profile in profiles.values) {
        final path = profile['avatar_path']?.toString();
        if (path != null && path.isNotEmpty) {
          try { avatarUrls[profile['id'].toString()] = await db.storage.from('nexora-media').createSignedUrl(path, 1800); } catch (_) {}
        }
      }
      if (mounted) setState(() { requests = items; sentRequests = sent; });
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

  Future<void> cancelRequest(Map<String, dynamic> item) async {
    try {
      await db.rpc('cancel_dm_request', params: {'p_request_id': item['id'].toString()});
      await load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message request cancelled.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Unable to cancel request: $e')));
    }
  }

  Future<void> blockRequester(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Block this account?'),
      content: const Text('This account will no longer be able to message or interact with you.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Block')),
      ],
    ));
    if (confirmed != true) return;
    try {
      await db.from('blocked_users').upsert({
        'blocker_user_id': db.auth.currentUser!.id,
        'blocked_user_id': item['requester_user_id'],
      }, onConflict: 'blocker_user_id,blocked_user_id');
      await db.rpc('decline_dm_request', params: {'p_request_id': item['id'].toString()});
      await load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Account blocked.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Unable to block account: $e')));
    }
  }

  Future<void> openRequesterProfile(Map<String, dynamic> item) async {
    final profile = item['profile'] as Map<String, dynamic>? ?? {};
    final id = (profile['id'] ?? '').toString();
    if (id.isNotEmpty && mounted) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PublicProfileScreen(userId: id),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleRequests = selectedTab == 0 ? requests : sentRequests;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Message requests'),
        actions: [IconButton(tooltip: 'Refresh', onPressed: load, icon: const Icon(Icons.refresh))],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 6), child: Row(children: [
          Expanded(child: FilledButton.tonal(onPressed: () => setState(() => selectedTab = 0), child: Text('Received (${requests.length})'))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.tonal(onPressed: () => setState(() => selectedTab = 1), child: Text('Sent (${sentRequests.length})'))),
        ])),
        Expanded(child: RefreshIndicator(
        onRefresh: load,
        child: loading
            ? ListView(children: const [SizedBox(height: 260, child: Center(child: CircularProgressIndicator()))])
            : error != null
                ? ListView(children: [
                    const SizedBox(height: 80),
                    Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load requests.\n$error', textAlign: TextAlign.center))),
                    Center(child: FilledButton.tonal(onPressed: load, child: const Text('Try again'))),
                  ])
                : visibleRequests.isEmpty
                    ? ListView(children: [
                        const SizedBox(height: 90),
                        Icon(selectedTab == 0 ? Icons.mark_chat_unread_outlined : Icons.outbox_outlined, size: 42),
                        const SizedBox(height: 12),
                        Center(child: Text(selectedTab == 0 ? 'No incoming requests' : 'No pending sent requests', style: const TextStyle(fontWeight: FontWeight.w700))),
                        const SizedBox(height: 6),
                        Center(child: Text(selectedTab == 0 ? 'Requests from people you do not follow will appear here.' : 'Requests you send will appear here until they are accepted or declined.')),
                      ])
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: visibleRequests.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = visibleRequests[index];
                          final profile = item['profile'] as Map<String, dynamic>? ?? {};
                          final username = (profile['username'] ?? 'NEXORA member').toString();
                          final display = (profile['display_name'] ?? username).toString();
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  CircleAvatar(
                                    backgroundImage: avatarUrls[(profile['id'] ?? '').toString()] == null ? null : NetworkImage(avatarUrls[(profile['id'] ?? '').toString()]!),
                                    child: avatarUrls[(profile['id'] ?? '').toString()] == null ? const Icon(Icons.person_outline) : null,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(child: InkWell(onTap: () => openRequesterProfile(item), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(display, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text('@$username', style: Theme.of(context).textTheme.bodySmall),
                                    Text('View profile', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
                                  ]))),
                                  Text(_date(item['created_at']), style: Theme.of(context).textTheme.labelSmall),
                                ]),
                                const SizedBox(height: 12),
                                Text((item['initial_message'] ?? '').toString()),
                                const SizedBox(height: 14),
                                if (selectedTab == 0)
                                  Row(children: [
                                    Expanded(child: OutlinedButton(onPressed: () => handle(item, false), child: const Text('Decline'))),
                                    const SizedBox(width: 6),
                                    Expanded(child: OutlinedButton(onPressed: () => blockRequester(item), child: const Text('Block'))),
                                    const SizedBox(width: 6),
                                    Expanded(child: FilledButton(onPressed: () => handle(item, true), child: const Text('Accept'))),
                                  ])
                                else
                                  SizedBox(width: double.infinity, child: OutlinedButton.icon(
                                    onPressed: () => cancelRequest(item), icon: const Icon(Icons.close), label: const Text('Cancel request'),
                                  )),
                              ]),
                            ),
                          );
                        },
                      ),
      )),
      ]),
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
