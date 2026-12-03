import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../admin/admin_screen.dart';

class PhoneAuthScreen extends StatefulWidget {
  const PhoneAuthScreen({super.key});
  @override
  State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final email = TextEditingController();
  final phone = TextEditingController();
  final identifier = TextEditingController();
  final password = TextEditingController();
  bool registering = false;
  bool busy = false;
  String? errorText;
  String? noticeText;

  @override
  void dispose() {
    email.dispose();
    phone.dispose();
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
      if (password.text.length < 8) {
        throw const FormatException('Password must contain at least 8 characters.');
      }

      if (registering) {
        final address = email.text.trim().toLowerCase();
        final localPhone = _digitsOnly(phone.text);
        if (!RegExp(r'^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$').hasMatch(address)) {
          throw const FormatException('Enter a valid email address.');
        }
        if (localPhone.length < 7 || localPhone.length > 14) {
          throw const FormatException('Enter a valid phone number without the country code.');
        }
        final result = await auth.signUp(
          email: address,
          password: password.text,
          data: {
            'phone_number': localPhone,
            'phone_country_code': '+234',
          },
        );
        if (result.session == null) {
          setState(() => noticeText =
            'Check your email for the confirmation link. After confirming, sign in with your email and password.');
        } else {
          await Supabase.instance.client.functions.invoke('nexora-bootstrap');
        }
      } else {
        final value = identifier.text.trim();
        if (value.isEmpty) {
          throw const FormatException('Enter your email address or phone number.');
        }
        if (value.contains('@')) {
          await auth.signInWithPassword(
            email: value.toLowerCase(),
            password: password.text,
          );
        } else {
          final localPhone = _digitsOnly(value);
          if (localPhone.length < 7 || localPhone.length > 14) {
            throw const FormatException('Enter a valid phone number.');
          }
          // Country code is intentionally not shown in the field.
          // Nigeria (+234) is currently the default until international
          // number-country selection is connected to the registration flow.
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
    final title = registering ? 'Create your account' : 'Welcome back';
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
                  const SizedBox(height: 10),
                  Text(title, textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(
                    registering
                      ? 'Your email is your main account address. Add a phone number for account recovery and phone sign-in.'
                      : 'Sign in using your email address or registered phone number.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (registering) ...[
                    TextField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'Email address',
                        hintText: 'you@example.com',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      decoration: const InputDecoration(
                        labelText: 'Phone number',
                        hintText: '08012345678',
                        helperText: 'Enter your number only — no country code',
                        prefixIcon: Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ] else
                    TextField(
                      controller: identifier,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username, AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'Email address or phone number',
                        hintText: 'Email or phone number',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: password,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => busy ? null : submitCredentials(),
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      prefixIcon: Icon(Icons.lock_outline),
                      border: OutlineInputBorder(),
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
                      ? 'Already registered? Sign in'
                      : 'New to NEXORA? Create an account'),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: busy ? null : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const AdminLoginScreen()),
                    ),
                    icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
                    label: const Text('Administrator access'),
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
