import 'package:material_ui/material_ui.dart';
import '../home/nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'phone_auth_screen.dart';
import 'profile_setup_screen.dart';
import '../home/nexora_home.dart';
import '../admin/admin_screen.dart';

class NexoraAuthGate extends StatefulWidget {
  const NexoraAuthGate({super.key});

  @override
  State<NexoraAuthGate> createState() => _NexoraAuthGateState();
}

class _NexoraAuthGateState extends State<NexoraAuthGate> {
  String? _loadedUserId;
  Future<_GateDecision>? _gateFuture;

  Future<_GateDecision> _loadGate(String userId) async {
    final db = Supabase.instance.client;
    final restrictions = await db.from('user_restrictions')
        .select('id,reason,starts_at,ends_at')
        .eq('user_id', userId)
        .eq('restriction_type', 'suspended')
        .isFilter('revoked_at', null);

    final now = DateTime.now().toUtc();
    for (final restriction in restrictions) {
      final start = DateTime.tryParse(restriction['starts_at']?.toString() ?? '');
      final end = restriction['ends_at'] == null
          ? null
          : DateTime.tryParse(restriction['ends_at'].toString());
      if (start != null && !start.isAfter(now) && (end == null || end.isAfter(now))) {
        return _GateDecision.suspended(
          restriction['id'].toString(),
          (restriction['reason'] ?? 'Account restriction').toString(),
        );
      }
    }

    final admin = await db.from('platform_admins')
        .select('role,is_active')
        .eq('user_id', userId)
        .maybeSingle();
    if (admin?['is_active'] == true) {
      return const _GateDecision.admin();
    }

    final profile = await db.from('profiles')
        .select('username,display_name')
        .eq('id', userId)
        .maybeSingle();
    if (profile == null ||
        profile['username'] == null ||
        (profile['display_name'] ?? '').toString().trim().isEmpty) {
      return const _GateDecision.profileSetup();
    }
    return const _GateDecision.home();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        final user = auth.currentUser;
        if (user == null) {
          _loadedUserId = null;
          _gateFuture = null;
          return const PhoneAuthScreen();
        }

        // Cache authorization checks per signed-in user. Token refresh events
        // must not trigger repeated database reads and UI loading cycles.
        if (_loadedUserId != user.id || _gateFuture == null) {
          _loadedUserId = user.id;
          _gateFuture = _loadGate(user.id);
        }

        return FutureBuilder<_GateDecision>(
          future: _gateFuture,
          builder: (context, gate) {
            if (gate.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (gate.hasError || gate.data == null) {
              return const _AuthErrorScreen(
                message: 'Unable to verify account permissions. Access is paused until verification succeeds.',
              );
            }
            final decision = gate.data!;
            if (decision.isSuspended) {
              return SuspendedAccountScreen(
                restrictionId: decision.restrictionId!,
                reason: decision.reason!,
              );
            }
            if (decision.isAdmin) return const AdminDashboardScreen();
            if (decision.needsProfileSetup) return const ProfileSetupScreen();
            return const NexoraHome();
          },
        );
      },
    );
  }
}

class _GateDecision {
  const _GateDecision._({
    this.isSuspended = false,
    this.isAdmin = false,
    this.needsProfileSetup = false,
    this.restrictionId,
    this.reason,
  });

  const _GateDecision.home() : this._();
  const _GateDecision.admin() : this._(isAdmin: true);
  const _GateDecision.profileSetup() : this._(needsProfileSetup: true);
  const _GateDecision.suspended(String id, String reason)
      : this._(isSuspended: true, restrictionId: id, reason: reason);

  final bool isSuspended;
  final bool isAdmin;
  final bool needsProfileSetup;
  final String? restrictionId;
  final String? reason;
}

class SuspendedAccountScreen extends StatefulWidget {
  const SuspendedAccountScreen({
    super.key,
    required this.restrictionId,
    required this.reason,
  });

  final String restrictionId;
  final String reason;

  @override
  State<SuspendedAccountScreen> createState() => _SuspendedAccountScreenState();
}

class _SuspendedAccountScreenState extends State<SuspendedAccountScreen> {
  final explanation = TextEditingController();
  bool submitting = false;
  String? message;
  bool submitted = false;

  @override
  void dispose() {
    explanation.dispose();
    super.dispose();
  }

  Future<void> submitAppeal() async {
    final text = explanation.text.trim();
    if (text.length < 10) {
      setState(() => message = 'Please explain your appeal in at least 10 characters.');
      return;
    }
    setState(() { submitting = true; message = null; });
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('Your session has expired. Sign in again.');
      await Supabase.instance.client.from('restriction_appeals').insert({
        'user_id': user.id,
        'restriction_id': widget.restrictionId,
        'explanation': text,
      });
      if (mounted) {
        setState(() {
          submitted = true;
          message = 'Your appeal has been submitted for moderator review.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          message = 'An appeal may already exist for this restriction. Contact NEXORA Support if you need further help.';
        });
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline, size: 52),
          const SizedBox(height: 18),
          Text('Account temporarily restricted',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center),
          const SizedBox(height: 10),
          const Text('Some account actions are unavailable while this restriction is active.',
            textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text('Reason: ${widget.reason}', textAlign: TextAlign.center),
          const SizedBox(height: 24),
          NexoraInputField(
            controller: explanation,
            minLines: 4,
            maxLines: 7,
            maxLength: 3000,
            enabled: !submitted,
            decoration: const InputDecoration(
              labelText: 'Appeal this restriction',
              hintText: 'Explain why you believe this restriction should be reviewed.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: submitting || submitted ? null : submitAppeal,
            child: Text(submitting ? 'Submitting...' : submitted ? 'Appeal submitted' : 'Submit appeal'),
          )),
          if (message != null) Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(message!, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => Supabase.instance.client.auth.signOut(),
            child: const Text('Sign out'),
          ),
        ]),
      ),
    ))),
  );
}

class _AuthErrorScreen extends StatelessWidget {
  const _AuthErrorScreen({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: Padding(padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Supabase.instance.client.auth.signOut(),
          child: const Text('Sign out'),
        ),
      ]))),
  );
}
