import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class IdentityScreen extends StatefulWidget {
  const IdentityScreen({super.key});
  @override
  State<IdentityScreen> createState() => _IdentityScreenState();
}

class _IdentityScreenState extends State<IdentityScreen> {
  final businessName = TextEditingController();
  List<Map<String, dynamic>> identities = [];
  bool loading = true;
  String? error;
  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { businessName.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final data = await Supabase.instance.client.from('identities')
        .select('id,identity_type,display_name,business_category,is_active,created_at')
        .eq('owner_user_id', uid).order('created_at');
      identities = List<Map<String, dynamic>>.from(data);
      if (identities.isNotEmpty && !identities.any((item) => item['is_active'] == true)) {
        await Supabase.instance.client.from('identities').update({'is_active': true})
          .eq('id', identities.first['id']);
        identities.first['is_active'] = true;
      }
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> switchIdentity(String id) async {
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      await Supabase.instance.client.from('identities').update({'is_active': false}).eq('owner_user_id', uid);
      await Supabase.instance.client.from('identities').update({'is_active': true}).eq('id', id);
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> createBusiness() async {
    final name = businessName.text.trim();
    if (name.length < 2) { setState(() => error = 'Enter a business name.'); return; }
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      await Supabase.instance.client.from('identities').update({'is_active': false}).eq('owner_user_id', uid);
      await Supabase.instance.client.from('identities').insert({
        'owner_user_id': uid, 'identity_type': 'business',
        'display_name': name, 'is_active': true,
      });
      businessName.clear();
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  @override
  Widget build(BuildContext context) {
    final hasBusiness = identities.any((item) => item['identity_type'] == 'business');
    return Scaffold(
    appBar: AppBar(title: const Text('Identity switcher')),
    body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(20), children: [
      const Text('One account. Separate identities.', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text('Switching identity changes the profile used for new activity. Your login remains the same.'),
      const SizedBox(height: 18),
      ...identities.map((item) => Card(child: ListTile(
        leading: CircleAvatar(child: Icon(item['identity_type'] == 'business' ? Icons.business_outlined : Icons.person_outline)),
        title: Text(item['display_name'].toString()),
        subtitle: Text(item['identity_type'].toString().toUpperCase()),
        trailing: item['is_active'] == true ? Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary)
          : TextButton(onPressed: () => switchIdentity(item['id'].toString()), child: const Text('Switch')),
      ))),
      const SizedBox(height: 18),
      if (!hasBusiness) ...[
        const Text('Create Business Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        NexoraInputField(controller: businessName, decoration: const InputDecoration(labelText: 'Business display name', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        FilledButton(onPressed: createBusiness, child: const Text('Create and switch')),
      ] else
        const Card(child: ListTile(leading: Icon(Icons.business_outlined),
          title: Text('Business Profile already exists'),
          subtitle: Text('Switch to it above. Use Pages to create additional public identities.'))),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
    ]),
  );
  }
}
