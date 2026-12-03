import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:country_picker/country_picker.dart';
import '../admin/admin_screen.dart';

class PhoneAuthScreen extends StatefulWidget {
  const PhoneAuthScreen({super.key});
  @override
  State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final phone = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  String countryCode = '+234';
  String countryFlag = '🇳🇬';
  bool registering = false;
  bool waitingForCode = false;
  bool busy = false;
  String? errorText;

  @override
  void dispose() {
    phone.dispose();
    password.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> submitCredentials() async {
    setState(() { busy = true; errorText = null; });
    try {
      final nationalNumber = phone.text.replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^0+'), '');
      final number = '$countryCode$nationalNumber';
      if (nationalNumber.length < 6 || nationalNumber.length > 14) {
        throw const FormatException('Enter a valid phone number for the selected country.');
      }
      if (password.text.length < 8) {
        throw const FormatException('Password must contain at least 8 characters.');
      }
      final auth = Supabase.instance.client.auth;
      if (registering) {
        final result = await auth.signUp(phone: number, password: password.text);
        if (result.session == null) {
          setState(() { waitingForCode = true; });
        } else {
          await Supabase.instance.client.functions.invoke('nexora-bootstrap');
        }
      } else {
        await auth.signInWithPassword(phone: number, password: password.text);
        await Supabase.instance.client.functions.invoke('nexora-bootstrap');
      }
    } on AuthException catch (e) {
      setState(() { errorText = e.message; });
    } on FunctionException {
      setState(() { errorText = 'Your session is active, but account setup failed. Check backend logs.'; });
    } catch (e) {
      setState(() { errorText = e.toString().replaceFirst('FormatException: ', ''); });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  Future<void> resendCode() async {
    setState(() { busy = true; errorText = null; });
    try {
      final nationalNumber = phone.text.replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^0+'), '');
      await Supabase.instance.client.auth.resend(
        type: OtpType.sms, phone: '$countryCode$nationalNumber',
      );
      if (mounted) setState(() => errorText = 'A new code has been requested.');
    } on AuthException catch (e) {
      if (mounted) setState(() => errorText = e.message);
    } catch (e) {
      if (mounted) setState(() => errorText = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> verifyPhone() async {
    if (code.text.trim().length != 6) {
      setState(() => errorText = 'Enter the six-digit code.');
      return;
    }
    setState(() { busy = true; errorText = null; });
    try {
      await Supabase.instance.client.auth.verifyOTP(
        phone: '$countryCode${phone.text.replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^0+'), '')}',
        token: code.text.trim(),
        type: OtpType.sms,
      );
      await Supabase.instance.client.functions.invoke('nexora-bootstrap');
    } on AuthException catch (e) {
      setState(() { errorText = e.message; });
    } on FunctionException {
      setState(() { errorText = 'Phone verified, but account initialization failed. Check backend logs.'; });
    } catch (e) {
      setState(() { errorText = e.toString(); });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = waitingForCode ? 'Verify your number' :
        (registering ? 'Create your account' : 'Welcome back');
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('NEXORA', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 3)),
                  const SizedBox(height: 12),
                  Text(title, textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 28),
                  if (!waitingForCode) ...[
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => showCountryPicker(
                          context: context,
                          showPhoneCode: true,
                          favorite: const ['NG', 'US', 'GB', 'CA'],
                          onSelect: (Country country) => setState(() {
                            countryCode = '+${country.phoneCode}';
                            countryFlag = country.flagEmoji;
                          }),
                        ),
                        child: Container(
                          height: 56, padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(border: Border.all(color: Colors.white24),
                            borderRadius: BorderRadius.circular(12)),
                          child: Center(child: Text('$countryFlag $countryCode  ▾',
                            style: const TextStyle(fontWeight: FontWeight.w700))),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: phone, keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone number', hintText: '8012345678',
                          helperText: 'Choose any country code',
                          border: OutlineInputBorder()))),
                    ]),
                    const SizedBox(height: 14),
                    TextField(controller: password, obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password', border: OutlineInputBorder())),
                    const SizedBox(height: 20),
                    FilledButton(onPressed: busy ? null : submitCredentials,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(busy ? 'Please wait...' :
                          (registering ? 'Create account' : 'Sign in')))),
                    TextButton(onPressed: busy ? null : () =>
                      setState(() { registering = !registering; errorText = null; }),
                      child: Text(registering ? 'Already registered? Sign in' :
                        'New to NEXORA? Create an account')),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: busy ? null : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const AdminLoginScreen()),
                      ),
                      icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
                      label: const Text('Administrator access'),
                    ),
                  ] else ...[
                    TextField(controller: code, keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'SMS verification code', border: OutlineInputBorder())),
                    const SizedBox(height: 18),
                    FilledButton(onPressed: busy ? null : verifyPhone,
                      child: Text(busy ? 'Verifying...' : 'Verify phone')),
                    TextButton(onPressed: busy ? null : resendCode,
                      child: const Text('Resend code')),
                  ],
                  if (errorText != null) ...[
                    const SizedBox(height: 16),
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
