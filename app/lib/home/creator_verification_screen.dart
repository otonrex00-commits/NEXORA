import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CreatorVerificationScreen extends StatefulWidget {
  const CreatorVerificationScreen({super.key});

  @override
  State<CreatorVerificationScreen> createState() => _CreatorVerificationScreenState();
}

class _CreatorVerificationScreenState extends State<CreatorVerificationScreen> {
  final db = Supabase.instance.client;
  final name = TextEditingController();
  final channelUrl = TextEditingController();
  final evidenceUrl = TextEditingController();
  bool busy = false;
  String? error;
  Map<String, dynamic> requests = {};

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { name.dispose(); channelUrl.dispose(); evidenceUrl.dispose(); super.dispose(); }

  Future<void> load() async {
    try {
      final rows = await db.from('creator_verification_requests')
        .select('scope,status,submitted_at,review_note')
        .eq('user_id', db.auth.currentUser!.id);
      if (mounted) {
        setState(() => requests = {
          for (final row in List<Map<String, dynamic>>.from(rows))
            row['scope'].toString(): row,
        });
      }
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> submit(String scope) async {
    if (name.text.trim().length < 2) {
      setState(() => error = 'Enter the public creator or channel name.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      await db.from('creator_verification_requests').insert({
        'user_id': db.auth.currentUser!.id,
        'scope': scope,
        'display_name': name.text.trim(),
        'channel_url': channelUrl.text.trim().isEmpty ? null : channelUrl.text.trim(),
        'evidence_url': evidenceUrl.text.trim().isEmpty ? null : evidenceUrl.text.trim(),
        'status': 'pending',
      });
      await load();
    } catch (e) {
      if (mounted) setState(() => error = 'A request may already exist for this category. $e');
    } finally { if (mounted) setState(() => busy = false); }
  }

  Widget statusCard(String scope, String label) {
    final item = requests[scope] as Map<String, dynamic>?;
    final status = item?['status']?.toString() ?? 'not_requested';
    final badge = status == 'verified' ? 'Verified' : status == 'pending' ? 'Under review' : status == 'rejected' ? 'Not approved' : status == 'revoked' ? 'Revoked' : 'Not requested';
    return Card(child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.verified_outlined, color: Color(0xFFC9A96E)),
          const SizedBox(width: 8),
          Expanded(child: Text('$label verification', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          Chip(label: Text(badge)),
        ]),
        const SizedBox(height: 8),
        Text(scope == 'shorts'
          ? 'Verification for your NEXORA Shorts creator identity.'
          : 'Verification for your NEXORA Videos channel identity.'),
        if (status == 'not_requested')
          Align(alignment: Alignment.centerRight, child: TextButton(
            onPressed: busy ? null : () => submit(scope),
            child: const Text('Request verification'),
          )),
        if (item?['review_note'] != null && item!['review_note'].toString().isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(item['review_note'].toString())),
      ]),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Creator verification')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Earn your creator badges separately',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Shorts and full-video channels are reviewed independently. You can qualify for either badge or both. Submitting a request does not guarantee approval.'),
      const SizedBox(height: 18),
      NexoraInputField(controller: name, decoration: const InputDecoration(labelText: 'Public creator / channel name', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      NexoraInputField(controller: channelUrl, decoration: const InputDecoration(labelText: 'Channel or profile link (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      NexoraInputField(controller: evidenceUrl, decoration: const InputDecoration(labelText: 'Verification evidence link (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 16),
      statusCard('shorts', 'Shorts'),
      statusCard('videos', 'Videos'),
      if (busy) const Center(child: CircularProgressIndicator()),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
    ]),
  );
}
