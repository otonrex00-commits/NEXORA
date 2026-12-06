import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import '../home/nexora_keyboard.dart';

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
  bool keyboardVisible = false;
  TextEditingController? activeKeyboardController;
  String? errorText;
  String? noticeText;

  bool get _usesNexoraKeyboard =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void dispose() {
    identifier.dispose();
    password.dispose();
    super.dispose();
  }

  String _digitsOnly(String value) =>
      value.replaceAll(RegExp(r'[^0-9]'), '');

  String _normalisePhone(String value) {
    final trimmed = value.trim();
    final digits = _digitsOnly(trimmed);
    if (digits.length < 7 || digits.length > 15) {
      throw const FormatException('Enter a valid email address or phone number.');
    }
    if (trimmed.startsWith('+') || digits.startsWith('234')) {
      return '+$digits';
    }
    final localDigits = digits.replaceFirst(RegExp(r'^0+'), '');
    if (localDigits.length < 7 || localDigits.length > 14) {
      throw const FormatException('Enter a valid email address or phone number.');
    }
    // A number without a country prefix is treated as Nigerian; users abroad
    // can enter their full international number with the leading +.
    return '+234$localDigits';
  }

  void _openNexoraKeyboard(TextEditingController controller) {
    FocusScope.of(context).unfocus();
    setState(() {
      activeKeyboardController = controller;
      keyboardVisible = true;
    });
  }

  void _closeNexoraKeyboard() {
    FocusScope.of(context).unfocus();
    setState(() {
      keyboardVisible = false;
      activeKeyboardController = null;
    });
  }

  Future<void> submitCredentials() async {
    FocusScope.of(context).unfocus();
    setState(() {
      keyboardVisible = false;
      activeKeyboardController = null;
      busy = true;
      errorText = null;
      noticeText = null;
    });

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
        final validEmail =
            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);
        if (!validEmail) {
          throw const FormatException('Use your email address to create a NEXORA account.');
        }
        final result = await auth.signUp(
          email: value.toLowerCase(),
          password: password.text,
        );
        if (result.session == null) {
          setState(() {
            noticeText = 'Check your email to confirm your account.';
          });
        } else {
          await Supabase.instance.client.functions.invoke('nexora-bootstrap');
        }
      } else {
        if (value.contains('@')) {
          await auth.signInWithPassword(
            email: value.toLowerCase(),
            password: password.text,
          );
        } else {
          await auth.signInWithPassword(
            phone: _normalisePhone(value),
            password: password.text,
          );
        }
        await Supabase.instance.client.functions.invoke('nexora-bootstrap');
      }
    } on AuthException catch (e) {
      setState(() {
        errorText = e.message;
      });
    } on FunctionException {
      setState(() {
        errorText = 'Your session is active, but account setup failed. Please try again.';
      });
    } catch (e) {
      setState(() {
        errorText = e.toString().replaceFirst('FormatException: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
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
                  const Text(
                    'NEXORA',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3.2,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    registering ? 'Create account' : 'Sign in',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: identifier,
                    readOnly: _usesNexoraKeyboard,
                    onTap: _usesNexoraKeyboard
                        ? () => _openNexoraKeyboard(identifier)
                        : null,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    autofillHints: const [
                      AutofillHints.username,
                      AutofillHints.email,
                      AutofillHints.telephoneNumber,
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Email or phone number',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: password,
                    readOnly: _usesNexoraKeyboard,
                    onTap: _usesNexoraKeyboard
                        ? () => _openNexoraKeyboard(password)
                        : null,
                    obscureText: obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: registering
                        ? const [AutofillHints.newPassword]
                        : const [AutofillHints.password],
                    onSubmitted: (_) {
                      if (!busy) submitCredentials();
                    },
                    decoration: InputDecoration(
                      labelText: 'Password',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: obscurePassword ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() {
                          obscurePassword = !obscurePassword;
                        }),
                        icon: Icon(
                          obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: busy ? null : submitCredentials,
                      child: Text(
                        busy
                            ? 'Please wait...'
                            : (registering ? 'Create account' : 'Sign in'),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                              registering = !registering;
                              errorText = null;
                              noticeText = null;
                            }),
                    child: Text(
                      registering
                          ? 'Already have an account? Sign in'
                          : 'Create an account',
                    ),
                  ),
                  if (noticeText != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      noticeText!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.primary),
                    ),
                  ],
                  if (errorText != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      errorText!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ],
                  if (_usesNexoraKeyboard &&
                      keyboardVisible &&
                      activeKeyboardController != null) ...[
                    const SizedBox(height: 16),
                    NexoraKeyboard(
                      controller: activeKeyboardController!,
                      onDone: _closeNexoraKeyboard,
                    ),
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
