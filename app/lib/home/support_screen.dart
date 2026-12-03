import 'package:material_ui/material_ui.dart';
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
        'id,subject,category,priority,status,created_at,admin_response')
        .eq('owner_user_id', db.auth.currentUser!.id)
        .order('created_at', ascending: false).limit(50);
      if (mounted) setState(() {
        tickets = List<Map<String, dynamic>>.from(rows);
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() { error = e.toString(); loading = false; });
      }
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your support request has been submitted.')),
      );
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
        TextField(controller: subject, maxLength: 160,
          decoration: const InputDecoration(labelText: 'Subject',
            border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: description, minLines: 4, maxLines: 8,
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
        ...tickets.map((ticket) => Card(child: ListTile(
          title: Text(ticket['subject'].toString()),
          subtitle: Text('${ticket['category']} · ${ticket['status']}'
            '${ticket['admin_response'] == null ? '' : '\nReply: ${ticket['admin_response']}'}'),
          isThreeLine: ticket['admin_response'] != null,
          trailing: const Icon(Icons.chevron_right),
        ))),
      ],
    )),
  );
}
