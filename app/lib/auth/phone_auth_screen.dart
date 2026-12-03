import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PhoneAuthScreen extends StatefulWidget {
  const PhoneAuthScreen({super.key});
  @override
  State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final identifier = TextEditingController();
  final password = TextEditingController();
  bool registering = false;
  bool busy = false;
  bool obscurePassword = true;
  String? errorText;
  String? noticeText;

  @override
  void dispose() {
    identifier.dispose();
    password.dispose();
    super.dispose();
  }

  String _digitsOnly(String value) =>
      value.replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^0+'), '');

  Future<void> submitCredentials() async {
    FocusScope.of(context).unfocus();
    setState(() { busy = true; errorText = null; noticeText = null; });
    try {
      final auth = Supabase.instance.client.auth;
      final value = identifier.text.trim();
      if (value.isEmpty || password.text.isEmpty) {
        throw const FormatException('Enter your email or phone number and password.');
      }
      if (password.text.length < 8) {
        throw const FormatException('Password must contain at least 8 characters.');
      }

      if (registering) {
        // Email is the primary NEXORA account identifier. Any standard email
        // provider/domain (including Gmail) is accepted by Supabase Auth.
        if (!value.contains('@') ||
            !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+).hasMatch(value)) {
          throw const FormatException('Use your email address to create a NEXORA account.');
        }
        final result = await auth.signUp(
          email: value.toLowerCase(),
          password: password.text,
        );
        if (result.session == null) {
          setState(() => noticeText = 'Check your email to confirm your account.');
        } else {
          await Supabase.instance.client.functions.invoke('nexora-bootstrap');
        }
      } else if (value.toLowerCase() == 'otonrex') {
        // The administrator uses the same sign-in form. No separate admin
        // entry point is displayed. The Auth Gate verifies the server role.
        await auth.signInWithPassword(
          email: 'otonrex@nexora-admin.invalid',
          password: password.text,
        );
      } else {
        if (value.contains('@')) {
          await auth.signInWithPassword(
            email: value.toLowerCase(),
            password: password.text,
          );
        } else {
          final localPhone = _digitsOnly(value);
          if (localPhone.length < 7 || localPhone.length > 14) {
            throw const FormatException('Enter a valid email address or phone number.');
          }
          await auth.signInWithPassword(
            phone: '+234$localPhone',
            password: password.text,
          );
        }
        await Supabase.instance.client.functions.invoke('nexora-bootstrap');
      }
    } on AuthException catch (e) {
      setState(() { errorText = e.message; });
    } on FunctionException {
      setState(() { errorText = 'Your session is active, but account setup failed. Please try again.'; });
    } catch (e) {
      setState(() {
        errorText = e.toString().replaceFirst('FormatException: ', '');
      });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Image.asset(
                      'assets/brand/nexora-mark.jpg',
                      width: 104,
                      height: 104,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('NEXORA',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 3.2)),
                  const SizedBox(height: 28),
                  Text(
                    registering ? 'Create account' : 'Sign in',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: identifier,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.username, AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Email or phone number',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: password,
                    obscureText: obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: registering
                        ? const [AutofillHints.newPassword]
                        : const [AutofillHints.password],
                    onSubmitted: (_) => busy ? null : submitCredentials(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: obscurePassword ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => obscurePassword = !obscurePassword),
                        icon: Icon(obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: busy ? null : submitCredentials,
                      child: Text(busy ? 'Please wait...' :
                        (registering ? 'Create account' : 'Sign in')),
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => setState(() {
                      registering = !registering;
                      errorText = null;
                      noticeText = null;
                    }),
                    child: Text(registering
                      ? 'Already have an account? Sign in'
                      : 'Create an account'),
                  ),
                  if (noticeText != null) ...[
                    const SizedBox(height: 12),
                    Text(noticeText!, textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.primary)),
                  ],
                  if (errorText != null) ...[
                    const SizedBox(height: 12),
                    Text(errorText!, textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
).hasMatch(value)) {
          throw const FormatException('Use your email address to create a NEXORA account.');
        }
        final result = await auth.signUp(
          email: value.toLowerCase(),
          password: password.text,
        );
        if (result.session == null) {
          setState(() => noticeText = 'Check your email to confirm your account.');
        } else {
          await Supabase.instance.client.functions.invoke('nexora-bootstrap');
        }
      } else if (value.toLowerCase() == 'otonrex') {
        // The administrator uses the same sign-in form. No separate admin
        // entry point is displayed. The Auth Gate verifies the server role.
        await auth.signInWithPassword(
          email: 'otonrex@nexora-admin.invalid',
          password: password.text,
        );
      } else {
        if (value.contains('@')) {
          await auth.signInWithPassword(
            email: value.toLowerCase(),
            password: password.text,
          );
        } else {
          final localPhone = _digitsOnly(value);
          if (localPhone.length < 7 || localPhone.length > 14) {
            throw const FormatException('Enter a valid email address or phone number.');
          }
          await auth.signInWithPassword(
            phone: '+234$localPhone',
            password: password.text,
          );
        }
        await Supabase.instance.client.functions.invoke('nexora-bootstrap');
      }
    } on AuthException catch (e) {
      setState(() { errorText = e.message; });
    } on FunctionException {
      setState(() { errorText = 'Your session is active, but account setup failed. Please try again.'; });
    } catch (e) {
      setState(() {
        errorText = e.toString().replaceFirst('FormatException: ', '');
      });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Image.asset(
                      'assets/brand/nexora-mark.jpg',
                      width: 104,
                      height: 104,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('NEXORA',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 3.2)),
                  const SizedBox(height: 28),
                  Text(
                    registering ? 'Create account' : 'Sign in',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: identifier,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.username, AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Email or phone number',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: password,
                    obscureText: obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: registering
                        ? const [AutofillHints.newPassword]
                        : const [AutofillHints.password],
                    onSubmitted: (_) => busy ? null : submitCredentials(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: obscurePassword ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => obscurePassword = !obscurePassword),
                        icon: Icon(obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: busy ? null : submitCredentials,
                      child: Text(busy ? 'Please wait...' :
                        (registering ? 'Create account' : 'Sign in')),
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => setState(() {
                      registering = !registering;
                      errorText = null;
                      noticeText = null;
                    }),
                    child: Text(registering
                      ? 'Already have an account? Sign in'
                      : 'Create an account'),
                  ),
                  if (noticeText != null) ...[
                    const SizedBox(height: 12),
                    Text(noticeText!, textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.primary)),
                  ],
                  if (errorText != null) ...[
                    const SizedBox(height: 12),
                    Text(errorText!, textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
