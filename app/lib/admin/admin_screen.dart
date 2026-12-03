import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _adminDb = Supabase.instance.client;

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});
  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final username = TextEditingController(text: 'otonrex');
  final password = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    username.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> signIn() async {
    final handle = username.text.trim().toLowerCase();
    if (handle != 'otonrex' || password.text.isEmpty) {
      setState(() => error = 'Administrator credentials are not valid.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      await _adminDb.auth.signInWithPassword(
        email: 'otonrex@nexora-admin.invalid',
        password: password.text,
      );
      final user = _adminDb.auth.currentUser;
      if (user == null) throw Exception('Administrator session could not be created.');
      final role = await _adminDb.from('platform_admins')
        .select('role,is_active').eq('user_id', user.id).maybeSingle();
      if (role == null || role['is_active'] != true) {
        await _adminDb.auth.signOut();
        throw Exception('This account has not been granted NEXORA administrator access.');
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (e) {
      if (mounted) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Administrator access')),
    body: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.admin_panel_settings_outlined, size: 52),
          const SizedBox(height: 18),
          Text('NEXORA CONTROL', textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800, letterSpacing: 1.4)),
          const SizedBox(height: 8),
          const Text('Restricted administrator sign-in. Access is checked against the server.',
            textAlign: TextAlign.center),
          const SizedBox(height: 28),
          TextField(controller: username, autocorrect: false,
            decoration: const InputDecoration(labelText: 'Administrator username',
              border: OutlineInputBorder())),
          const SizedBox(height: 14),
          TextField(controller: password, obscureText: true,
            onSubmitted: (_) => busy ? null : signIn(),
            decoration: const InputDecoration(labelText: 'Password',
              border: OutlineInputBorder())),
          const SizedBox(height: 20),
          FilledButton(onPressed: busy ? null : signIn,
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(busy ? 'Verifying access...' : 'Sign in as administrator'))),
          if (error != null) ...[
            const SizedBox(height: 14),
            Text(error!, textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.redAccent)),
          ],
        ]),
      ),
    )),
  );
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> reports = [];
  List<Map<String, dynamic>> tickets = [];
  List<Map<String, dynamic>> restrictions = [];

  String get adminId => _adminDb.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final role = await _adminDb.from('platform_admins')
        .select('user_id').eq('user_id', adminId).eq('is_active', true).maybeSingle();
      if (role == null) {
        await _adminDb.auth.signOut();
        throw Exception('Administrator access has been revoked.');
      }
      final results = await Future.wait([
        _adminDb.from('content_reports').select(
          'id,reporter_user_id,target_type,target_id,reason,details,status,created_at')
          .inFilter('status', ['open', 'reviewing']).order('created_at', ascending: false).limit(100),
        _adminDb.from('support_tickets').select(
          'id,owner_user_id,subject,description,category,priority,status,created_at,admin_response')
          .inFilter('status', ['open', 'in_progress', 'waiting_user'])
          .order('created_at', ascending: false).limit(100),
        _adminDb.from('user_restrictions').select(
          'id,user_id,restriction_type,reason,starts_at,ends_at,revoked_at')
          .isFilter('revoked_at', null).order('created_at', ascending: false).limit(100),
      ]);
      reports = List<Map<String, dynamic>>.from(results[0]);
      tickets = List<Map<String, dynamic>>.from(results[1]);
      restrictions = List<Map<String, dynamic>>.from(results[2]);
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> audit(String action, String targetType, String targetId,
      Map<String, dynamic> details) async {
    await _adminDb.from('admin_audit_logs').insert({
      'admin_user_id': adminId,
      'action': action,
      'target_type': targetType,
      'target_id': targetId,
      'details': details,
    });
  }

  Future<void> updateReport(Map<String, dynamic> report, String status) async {
    try {
      await _adminDb.from('content_reports').update({'status': status})
        .eq('id', report['id']);
      await _adminDb.from('moderation_actions').insert({
        'target_type': report['target_type'],
        'target_id': report['target_id'],
        'action': status == 'dismissed' ? 'report_dismissed' : 'reviewed',
        'reason': status == 'dismissed' ? 'Report dismissed after administrator review.' : 'Report moved to $status.',
        'related_report_id': report['id'],
        'admin_user_id': adminId,
      });
      await audit('report_status_changed', report['target_type'].toString(),
        report['target_id'].toString(), {'report_id': report['id'], 'status': status});
      await load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> restrictAccount(Map<String, dynamic> report) async {
    if (report['target_type'] != 'user') return;
    final reason = TextEditingController(text: report['reason'].toString());
    String type = 'posting';
    String duration = '7';
    final approved = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('Apply account restriction'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            initialValue: type,
            decoration: const InputDecoration(labelText: 'Restriction'),
            items: const [
              DropdownMenuItem(value: 'posting', child: Text('Prevent posting')),
              DropdownMenuItem(value: 'messaging', child: Text('Prevent messaging')),
              DropdownMenuItem(value: 'media_upload', child: Text('Prevent media uploads')),
              DropdownMenuItem(value: 'suspended', child: Text('Suspend account actions')),
            ],
            onChanged: (v) => refresh(() => type = v ?? 'posting'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: duration,
            decoration: const InputDecoration(labelText: 'Duration'),
            items: const [
              DropdownMenuItem(value: '1', child: Text('24 hours')),
              DropdownMenuItem(value: '7', child: Text('7 days')),
              DropdownMenuItem(value: '30', child: Text('30 days')),
              DropdownMenuItem(value: '0', child: Text('Until manually revoked')),
            ],
            onChanged: (v) => refresh(() => duration = v ?? '7'),
          ),
          const SizedBox(height: 12),
          TextField(controller: reason, minLines: 2, maxLines: 4,
            decoration: const InputDecoration(labelText: 'Reason',
              border: OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apply')),
        ],
      )));
    if (approved != true) { reason.dispose(); return; }
    if (reason.text.trim().length < 3) {
      reason.dispose();
      if (mounted) setState(() => error = 'Enter a clear reason for the restriction.');
      return;
    }
    try {
      final ends = duration == '0' ? null :
        DateTime.now().toUtc().add(Duration(days: int.parse(duration))).toIso8601String();
      await _adminDb.from('user_restrictions').insert({
        'user_id': report['target_id'],
        'restriction_type': type,
        'reason': reason.text.trim(),
        'ends_at': ends,
        'created_by': adminId,
      });
      await _adminDb.from('moderation_actions').insert({
        'target_type': 'user',
        'target_id': report['target_id'],
        'action': 'restriction_applied',
        'reason': reason.text.trim(),
        'related_report_id': report['id'],
        'admin_user_id': adminId,
      });
      await audit('restriction_applied', 'user', report['target_id'].toString(),
        {'restriction': type, 'ends_at': ends});
      await updateReport(report, 'resolved');
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      reason.dispose();
    }
  }

  Future<void> replyToTicket(Map<String, dynamic> ticket) async {
    final controller = TextEditingController(text: (ticket['admin_response'] ?? '').toString());
    final reply = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Reply to support request'),
      content: TextField(controller: controller, minLines: 3, maxLines: 7,
        decoration: const InputDecoration(labelText: 'Message to user',
          border: OutlineInputBorder())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: const Text('Send reply')),
      ],
    ));
    controller.dispose();
    if (reply == null || reply.isEmpty) return;
    try {
      await _adminDb.from('support_tickets').update({
        'admin_response': reply,
        'status': 'waiting_user',
        'assigned_admin_id': adminId,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', ticket['id']);
      await audit('support_reply_sent', 'support_ticket',
        ticket['id'].toString(), {'reply_length': reply.length});
      await load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> updateTicket(Map<String, dynamic> ticket, String status) async {
    try {
      await _adminDb.from('support_tickets').update({
        'status': status,
        'assigned_admin_id': adminId,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', ticket['id']);
      await audit('support_ticket_updated', 'support_ticket',
        ticket['id'].toString(), {'status': status});
      await load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> revokeRestriction(Map<String, dynamic> restriction) async {
    try {
      await _adminDb.from('user_restrictions').update({
        'revoked_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', restriction['id']);
      await audit('restriction_revoked', 'user', restriction['user_id'].toString(),
        {'restriction_id': restriction['id']});
      await load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Widget sectionTitle(String title, int count) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
    child: Row(children: [
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
      Chip(label: Text('$count')),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('NEXORA Admin'),
      actions: [
        IconButton(onPressed: load, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
        IconButton(onPressed: () async {
          await _adminDb.auth.signOut();
          if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
        }, tooltip: 'Sign out', icon: const Icon(Icons.logout)),
      ],
    ),
    body: RefreshIndicator(onRefresh: load, child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        const Text('Platform operations', style: TextStyle(color: Colors.white60)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _metric('Open reports', reports.length, Icons.flag_outlined)),
          const SizedBox(width: 8),
          Expanded(child: _metric('Support cases', tickets.length, Icons.support_agent)),
          const SizedBox(width: 8),
          Expanded(child: _metric('Active limits', restrictions.length, Icons.lock_outline)),
        ]),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
        if (loading) const Padding(padding: EdgeInsets.all(30),
          child: Center(child: CircularProgressIndicator())),
        if (!loading) ...[
          sectionTitle('Content reports', reports.length),
          if (reports.isEmpty) const Text('No reports waiting for review.'),
          ...reports.map((r) => Card(child: Padding(padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r['target_type']} · ${r['reason']}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text((r['details'] ?? 'No additional details').toString()),
              const SizedBox(height: 6),
              Text('Target ID: ${r['target_id']}',
                style: const TextStyle(fontSize: 11, color: Colors.white54)),
              Wrap(spacing: 8, children: [
                TextButton(onPressed: () => updateReport(r, 'reviewing'),
                  child: const Text('Review')),
                if (r['target_type'] == 'user')
                  TextButton(onPressed: () => restrictAccount(r),
                    child: const Text('Restrict account')),
                TextButton(onPressed: () => updateReport(r, 'dismissed'),
                  child: const Text('Dismiss')),
                TextButton(onPressed: () => updateReport(r, 'resolved'),
                  child: const Text('Resolve')),
              ]),
            ])))),
          sectionTitle('Support inbox', tickets.length),
          if (tickets.isEmpty) const Text('No open support cases.'),
          ...tickets.map((t) => Card(child: Padding(padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['subject'].toString(),
                style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(t['description'].toString()),
              const SizedBox(height: 6),
              Text('${t['category']} · ${t['priority']} · ${t['status']}',
                style: const TextStyle(color: Colors.white60, fontSize: 12)),
              Wrap(spacing: 8, children: [
                TextButton(onPressed: () => replyToTicket(t),
                  child: const Text('Reply')),
                TextButton(onPressed: () => updateTicket(t, 'in_progress'),
                  child: const Text('Take case')),
                TextButton(onPressed: () => updateTicket(t, 'waiting_user'),
                  child: const Text('Await user')),
                TextButton(onPressed: () => updateTicket(t, 'resolved'),
                  child: const Text('Resolve')),
              ]),
            ])))),
          sectionTitle('Active restrictions', restrictions.length),
          if (restrictions.isEmpty) const Text('No active restrictions.'),
          ...restrictions.map((r) => Card(child: ListTile(
            title: Text('${r['restriction_type']}'),
            subtitle: Text('Account: ${r['user_id']}\n${r['reason']}'),
            isThreeLine: true,
            trailing: IconButton(tooltip: 'Revoke restriction',
              onPressed: () => revokeRestriction(r),
              icon: const Icon(Icons.lock_open_outlined)),
          ))),
        ],
      ],
    )),
  );

  Widget _metric(String label, int count, IconData icon) => Card(
    child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      Icon(icon, size: 22),
      const SizedBox(height: 8),
      Text('$count', style: Theme.of(context).textTheme.titleLarge),
      Text(label, textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 11, color: Colors.white60)),
    ])),
  );
}
