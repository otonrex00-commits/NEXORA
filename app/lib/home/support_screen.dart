import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final subject = TextEditingController();
  final description = TextEditingController();
  String category = 'general';
  bool sending = false;
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> tickets = [];

  SupabaseClient get db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    loadTickets();
  }

  @override
  void dispose() {
    subject.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> loadTickets() async {
    try {
      final rows = await db.from('support_tickets').select(
        'id,subject,category,priority,status,created_at,admin_response,support_ticket_messages(id,sender_user_id,body,created_at)')
        .eq('owner_user_id', db.auth.currentUser!.id)
        .order('created_at', ascending: false).limit(50);
      if (mounted) {
        setState(() {
          tickets = List<Map<String, dynamic>>.from(rows);
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() { error = e.toString(); loading = false; });
      }
    }
  }

  Future<void> replyToTicket(Map<String, dynamic> ticket) async {
    final controller = TextEditingController();
    final reply = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reply to support'),
        content: NexoraInputField(
          controller: controller,
          minLines: 3,
          maxLines: 6,
          maxLength: 5000,
          decoration: const InputDecoration(
            labelText: 'Your message',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reply == null || reply.isEmpty) return;
    try {
      await db.from('support_ticket_messages').insert({
        'ticket_id': ticket['id'],
        'sender_user_id': db.auth.currentUser!.id,
        'body': reply,
      });
      await loadTickets();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> submit() async {
    if (subject.text.trim().length < 3 || description.text.trim().length < 5) {
      setState(() => error = 'Enter a subject and describe the issue in more detail.');
      return;
    }
    setState(() { sending = true; error = null; });
    try {
      await db.from('support_tickets').insert({
        'owner_user_id': db.auth.currentUser!.id,
        'subject': subject.text.trim(),
        'description': description.text.trim(),
        'category': category,
      });
      subject.clear();
      description.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your support request has been submitted.')),
        );
      }
      await loadTickets();
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString());
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Help & Support')),
    body: RefreshIndicator(onRefresh: loadTickets, child: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text('How can we help?', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('Send an issue to the NEXORA support team and follow its progress here.'),
        const SizedBox(height: 20),
        DropdownButtonFormField<String>(
          initialValue: category,
          decoration: const InputDecoration(labelText: 'Issue category',
            border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'general', child: Text('General')),
            DropdownMenuItem(value: 'account', child: Text('Account access')),
            DropdownMenuItem(value: 'safety', child: Text('Safety and moderation')),
            DropdownMenuItem(value: 'technical', child: Text('Technical problem')),
            DropdownMenuItem(value: 'privacy', child: Text('Privacy')),
            DropdownMenuItem(value: 'payments', child: Text('Payments')),
          ],
          onChanged: (value) => setState(() => category = value ?? 'general'),
        ),
        const SizedBox(height: 12),
        NexoraInputField(controller: subject, maxLength: 160,
          decoration: const InputDecoration(labelText: 'Subject',
            border: OutlineInputBorder())),
        const SizedBox(height: 12),
        NexoraInputField(controller: description, minLines: 4, maxLines: 8,
          maxLength: 10000,
          decoration: const InputDecoration(labelText: 'Describe the issue',
            alignLabelWithHint: true, border: OutlineInputBorder())),
        const SizedBox(height: 12),
        FilledButton(onPressed: sending ? null : submit,
          child: Text(sending ? 'Submitting...' : 'Submit support request')),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
        const SizedBox(height: 24),
        Text('Your support requests', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (loading) const Center(child: Padding(
          padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
        if (!loading && tickets.isEmpty) const Text('No support requests yet.'),
        ...tickets.map((ticket) {
          final messages = (ticket['support_ticket_messages'] as List<dynamic>?) ?? [];
          return Card(child: ExpansionTile(
            title: Text(ticket['subject'].toString()),
            subtitle: Text('${ticket['category']} · ${ticket['status']}'),
            children: [
              if (messages.isEmpty && ticket['admin_response'] != null)
                ListTile(
                  leading: const Icon(Icons.support_agent),
                  title: const Text('NEXORA Support'),
                  subtitle: Text(ticket['admin_response'].toString()),
                ),
              ...messages.map((message) => ListTile(
                leading: Icon(
                  message['sender_user_id'] == db.auth.currentUser!.id
                      ? Icons.person_outline
                      : Icons.support_agent,
                ),
                title: Text(
                  message['sender_user_id'] == db.auth.currentUser!.id
                      ? 'You'
                      : 'NEXORA Support',
                ),
                subtitle: Text(message['body'].toString()),
              )),
              if (!['resolved', 'closed'].contains(ticket['status']))
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => replyToTicket(ticket),
                    icon: const Icon(Icons.reply_outlined),
                    label: const Text('Reply'),
                  ),
                ),
            ],
          ));
        }),
      ],
    )),
  );
}
