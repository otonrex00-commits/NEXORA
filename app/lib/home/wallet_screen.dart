import 'dart:convert';
import 'nexora_keyboard.dart';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/wallet_access_service.dart';
import 'digital_store_screen.dart';
import 'crypto_wallet_screen.dart';
import '../services/crypto_wallet_auth.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  static const _currencyKey = 'nexora.wallet.display_currency';
  static const _currencies = <String, String>{
    'NGN': 'Nigerian naira',
    'GHS': 'Ghanaian cedi',
    'USD': 'US dollar',
    'GBP': 'British pound',
    'EUR': 'Euro',
    'ZAR': 'South African rand',
    'KES': 'Kenyan shilling',
    'CAD': 'Canadian dollar',
  };

  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _unlockPassword = TextEditingController();
  final _localAuth = LocalAuthentication();

  bool _accessLoading = true;
  bool _configured = false;
  bool _unlocked = false;
  bool _biometricEnabled = false;
  bool _biometricAvailable = false;
  bool _enableBiometricOnSetup = false;
  bool _savingPassword = false;
  bool _showPassword = false;
  String? _accessError;

  bool loading = false;
  bool rateLoading = false;
  String? error;
  String status = 'not_created';
  String currency = 'NGN';
  String displayCurrency = 'NGN';
  double exchangeRate = 1;
  bool rateAvailable = true;
  int balanceMinor = 0;
  List<Map<String, dynamic>> transactions = [];

  @override
  void initState() {
    super.initState();
    _prepareAccess();
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmPassword.dispose();
    _unlockPassword.dispose();
    super.dispose();
  }

  String _localCurrency() {
    final country = WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    const countryCurrencies = <String, String>{
      'NG': 'NGN', 'GH': 'GHS', 'US': 'USD', 'GB': 'GBP',
      'IE': 'EUR', 'DE': 'EUR', 'FR': 'EUR', 'IT': 'EUR',
      'ES': 'EUR', 'PT': 'EUR', 'ZA': 'ZAR', 'KE': 'KES',
      'CA': 'CAD',
    };
    return countryCurrencies[country] ?? 'USD';
  }

  Future<void> _prepareAccess() async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception('Sign in to access your wallet.');
      final configured = await WalletAccessService.isConfigured(userId: userId);
      final biometricEnabled = await WalletAccessService.biometricEnabled(userId: userId);
      var biometricAvailable = false;
      try {
        biometricAvailable = await _localAuth.isDeviceSupported() &&
            await _localAuth.canCheckBiometrics;
      } on PlatformException {
        biometricAvailable = false;
      }
      if (!mounted) return;
      setState(() {
        _configured = configured;
        _biometricEnabled = biometricEnabled;
        _biometricAvailable = biometricAvailable;
        _accessLoading = false;
      });
      if (!configured) {
        return;
      }
      if (biometricEnabled && biometricAvailable) {
        try {
          final ok = await _localAuth.authenticate(
            localizedReason: 'Unlock your NEXORA Wallet',
            options: const AuthenticationOptions(
              biometricOnly: true,
              stickyAuth: true,
            ),
          );
          if (ok && mounted) {
            setState(() => _unlocked = true);
            await load();
          }
        } on PlatformException {
          // Password remains available if biometrics fail or are unavailable.
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _accessLoading = false;
          _accessError = 'Wallet security could not be opened on this device. Try again.';
        });
      }
    }
  }

  Future<void> _createWalletPassword() async {
    final password = _password.text;
    if (password.length < 8) {
      setState(() => _accessError = 'Use at least 8 characters for your wallet password.');
      return;
    }
    if (password != _confirmPassword.text) {
      setState(() => _accessError = 'The passwords do not match.');
      return;
    }
    setState(() { _savingPassword = true; _accessError = null; });
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception('Sign in to secure your wallet.');
      await WalletAccessService.configurePassword(userId: userId, password: password);
      var biometricEnabled = false;
      if (_enableBiometricOnSetup && _biometricAvailable) {
        try {
          biometricEnabled = await _localAuth.authenticate(
            localizedReason: 'Enable Face ID or fingerprint for your NEXORA Wallet',
            options: const AuthenticationOptions(
              biometricOnly: true,
              stickyAuth: true,
            ),
          );
        } on PlatformException {
          biometricEnabled = false;
        }
      }
      await WalletAccessService.setBiometricEnabled(userId: userId, enabled: biometricEnabled);
      if (!mounted) return;
      setState(() {
        _configured = true;
        _biometricEnabled = biometricEnabled;
        _unlocked = true;
        _password.clear();
        _confirmPassword.clear();
      });
      await load();
    } catch (_) {
      if (mounted) setState(() => _accessError = 'Could not save wallet security settings. Please try again.');
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  Future<void> _unlockWithPassword() async {
    setState(() { _savingPassword = true; _accessError = null; });
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception('Sign in to unlock your wallet.');
      final valid = await WalletAccessService.verifyPassword(userId: userId, password: _unlockPassword.text);
      if (!mounted) return;
      if (!valid) {
        setState(() => _accessError = 'That wallet password is incorrect.');
        return;
      }
      setState(() { _unlocked = true; _unlockPassword.clear(); });
      await load();
    } catch (_) {
      if (mounted) setState(() => _accessError = 'Unable to verify your wallet password. Try again.');
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  Future<void> load() async {
    if (!_unlocked || !mounted) return;
    setState(() { loading = true; error = null; });
    try {
      final db = Supabase.instance.client;
      final userId = db.auth.currentUser!.id;
      final balance = await db.from('wallet_account_balances')
        .select('wallet_account_id,currency,status,balance_minor')
        .eq('owner_user_id', userId).maybeSingle();
      if (balance == null) {
        status = 'not_created';
        balanceMinor = 0;
        currency = _localCurrency();
        transactions = [];
      } else {
        status = balance['status'].toString();
        currency = balance['currency'].toString().trim().toUpperCase();
        balanceMinor = (balance['balance_minor'] as num).toInt();
        final rows = await db.from('wallet_transactions')
          .select('id,transaction_type,amount_minor,currency,status,created_at')
          .eq('wallet_account_id', balance['wallet_account_id'])
          .order('created_at', ascending: false).limit(50);
        transactions = List<Map<String, dynamic>>.from(rows);
      }
      final prefs = await SharedPreferences.getInstance();
      displayCurrency = prefs.getString(_currencyKey) ?? _localCurrency();
      if (!_currencies.containsKey(displayCurrency)) displayCurrency = currency;
      await _refreshExchangeRate();
    } catch (e) {
      error = 'Wallet data could not be loaded. Pull down to retry.';
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }

  Future<void> _selectCurrency(String? next) async {
    if (next == null || !_currencies.containsKey(next)) return;
    setState(() { displayCurrency = next; rateLoading = true; rateAvailable = false; });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_currencyKey, next);
    await _refreshExchangeRate();
    if (mounted) setState(() => rateLoading = false);
  }

  Future<void> _refreshExchangeRate() async {
    if (displayCurrency == currency) {
      exchangeRate = 1;
      rateAvailable = true;
      return;
    }
    try {
      final response = await http.get(
        Uri.parse('https://open.er-api.com/v6/latest/$currency'),
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) throw Exception('Exchange-rate service unavailable');
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final rates = payload['rates'] as Map<String, dynamic>?;
      final value = rates?[displayCurrency];
      if (payload['result'] != 'success' || value is! num) {
        throw Exception('Exchange rate unavailable');
      }
      exchangeRate = value.toDouble();
      rateAvailable = true;
    } catch (_) {
      exchangeRate = 1;
      rateAvailable = false;
    }
  }

  String _symbol(String code) => const {
    'NGN': '₦', 'GHS': 'GH₵', 'USD': r'$', 'GBP': '£',
    'EUR': '€', 'ZAR': 'R', 'KES': 'KSh', 'CAD': r'C$',
  }[code] ?? '$code ';

  String money(int minor, {String? code}) {
    final currencyCode = code ?? displayCurrency;
    final value = minor.abs() / 100 * (code == null ? exchangeRate : 1);
    final sign = minor < 0 ? '-' : '';
    return '${_symbol(currencyCode)}$sign${value.toStringAsFixed(2)}';
  }

  Widget _accessGate() {
    final isSetup = !_configured;
    return Scaffold(
      appBar: AppBar(title: const Text('NEXORA Wallet Security')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 76, height: 76,
                  decoration: BoxDecoration(
                    color: const Color(0xFF171717),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFF252525)),
                  ),
                  child: const Icon(Icons.account_balance_wallet_outlined,
                    color: Color(0xFFC9A96E), size: 34),
                ),
                const SizedBox(height: 24),
                Text(isSetup ? 'Protect your wallet' : 'Unlock your wallet',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(isSetup
                  ? 'Create a separate wallet password. You can optionally enable Face ID or fingerprint on this device.'
                  : 'Enter your wallet password to view your balance and activity.',
                  style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 24),
                if (isSetup) ...[
                  NexoraInputField(
                    controller: _password,
                    obscureText: !_showPassword,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: 'Create wallet password',
                      helperText: 'At least 8 characters',
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _showPassword = !_showPassword),
                        icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  NexoraInputField(
                    controller: _confirmPassword,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Confirm wallet password'),
                  ),
                  if (_biometricAvailable) ...[
                    const SizedBox(height: 16),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF101010),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF252525)),
                      ),
                      child: SwitchListTile(
                        value: _enableBiometricOnSetup,
                        onChanged: (value) => setState(() => _enableBiometricOnSetup = value),
                        secondary: const Icon(Icons.fingerprint, color: Color(0xFFC9A96E)),
                        title: const Text('Enable Face ID / fingerprint'),
                        subtitle: const Text('Optional. Your wallet password remains available.'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _savingPassword ? null : _createWalletPassword,
                    child: Text(_savingPassword ? 'Securing wallet…' : 'Create wallet password'),
                  ),
                ] else ...[
                  NexoraInputField(
                    controller: _unlockPassword,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _unlockWithPassword(),
                    decoration: const InputDecoration(labelText: 'Wallet password'),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _savingPassword ? null : _unlockWithPassword,
                    child: Text(_savingPassword ? 'Checking…' : 'Unlock wallet'),
                  ),
                  if (_biometricEnabled)
                    TextButton.icon(
                      onPressed: () async {
                        try {
                          final ok = await _localAuth.authenticate(
                            localizedReason: 'Unlock your NEXORA Wallet',
                            options: const AuthenticationOptions(
                              biometricOnly: true, stickyAuth: true),
                          );
                          if (ok && mounted) {
                            setState(() => _unlocked = true);
                            await load();
                          }
                        } on PlatformException {
                          if (mounted) setState(() => _accessError = 'Biometric unlock is unavailable. Use your wallet password.');
                        }
                      },
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('Use Face ID / fingerprint'),
                    ),
                ],
                if (_accessError != null) ...[
                  const SizedBox(height: 12),
                  Text(_accessError!, style: const TextStyle(color: Color(0xFFFF8A80))),
                ],
                const SizedBox(height: 18),
                Text(
                  'Your wallet password verifier is stored locally in protected device storage. It is not sent to NEXORA servers.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_accessLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_unlocked) return _accessGate();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nexora Connect Wallet'),
        actions: [
          IconButton(
            tooltip: 'Wallet security',
            onPressed: () => setState(() => _unlocked = false),
            icon: const Icon(Icons.lock_outline),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF101010),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFF252525)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('AVAILABLE BALANCE',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: const Color(0xFFA1A1AA), letterSpacing: 1.3))),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: displayCurrency,
                      dropdownColor: const Color(0xFF171717),
                      iconEnabledColor: const Color(0xFFC9A96E),
                      style: const TextStyle(color: Color(0xFFE5D3AC), fontWeight: FontWeight.w700),
                      items: _currencies.entries.map((entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.key),
                      )).toList(),
                      onChanged: rateLoading ? null : _selectCurrency,
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Text(loading ? '••••••' : (rateLoading ? 'Updating rate…' :
                  (rateAvailable ? money(balanceMinor) : 'Exchange rate unavailable')),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(_currencies[displayCurrency] ?? displayCurrency,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFFA1A1AA))),
                if (displayCurrency != currency && rateAvailable)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Converted from $currency · indicative live exchange rate',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF71717A))),
                  ),
                const SizedBox(height: 14),
                Text('Wallet status: ${status.replaceAll('_', ' ')}',
                  style: const TextStyle(color: Color(0xFFA1A1AA))),
                const SizedBox(height: 6),
                const Text('Your available balance comes from the server-controlled ledger. Pending funds are not spendable.',
                  style: TextStyle(color: Color(0xFFA1A1AA), fontSize: 12)),
              ]),
            ),
            const SizedBox(height: 22),
            Text('Your Wallet', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            _actionTile(Icons.add_card_outlined, 'Add money',
              'Fund your wallet using a supported payment method.', false),
            _actionTile(Icons.send_outlined, 'Send & Gift',
              'Send eligible payments and gifts to friends.', false),
            _actionTile(Icons.shopping_bag_outlined, 'Digital Store',
              'Browse themes, wallpapers, profile designs and more.', true,
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const DigitalStoreScreen()))),
            _actionTile(Icons.workspace_premium_outlined, 'Subscriptions',
              'Review plans, benefits and renewal options.', false),
            _actionTile(Icons.currency_bitcoin, 'Crypto wallet',
              'Explore NEXORA non-custodial wallet setup on test networks.', true,
              onTap: () async {
                final authenticated = await CryptoWalletAuth.authenticate(context);
                if (!authenticated || !context.mounted) return;
                await Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const CryptoWalletScreen(),
                ));
              }),
            _actionTile(Icons.account_balance_outlined, 'Receive money',
              'Receive funds where supported and where your account is eligible.', false),
            const SizedBox(height: 22),
            Text('Recent activity', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (loading) const Center(child: Padding(
              padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
            if (error != null) Card(child: Padding(
              padding: const EdgeInsets.all(14), child: Text(error!))),
            if (!loading && error == null && transactions.isEmpty)
              const Card(child: ListTile(
                leading: Icon(Icons.receipt_long_outlined),
                title: Text('No transactions yet'),
                subtitle: Text('Your funding, purchases, refunds and eligible transfers will appear here.'))),
            ...transactions.map((row) {
              final amount = (row['amount_minor'] as num).toInt();
              final type = row['transaction_type'].toString();
              final incoming = ['deposit','transfer_in','refund'].contains(type);
              final prefix = incoming ? '+' : '-';
              final amountLabel = '$prefix${money(amount, code: row['currency']?.toString() ?? currency)}';
              final transactionStatus = row['status'].toString();
              final createdAt = row['created_at'].toString();
              return Card(child: ListTile(
                leading: Icon(incoming ? Icons.south_west : Icons.north_east),
                title: Text(type.replaceAll('_', ' ').toUpperCase()),
                subtitle: Text('$transactionStatus · $createdAt'),
                trailing: Text(amountLabel,
                  style: TextStyle(fontWeight: FontWeight.w700,
                    color: incoming ? const Color(0xFFC9A96E) : Theme.of(context).colorScheme.onSurface)),
              ));
            }),
            const SizedBox(height: 22),
            Text('Creator & Business Earnings',
              style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Card(child: ListTile(
              leading: Icon(Icons.insights_outlined),
              title: Text('Additional earning tools'),
              subtitle: Text('Eligible creators and businesses will see earnings, sales reports and payout tools here when supported in their country.'))),
            const SizedBox(height: 14),
            const Text('Payments are not enabled yet. Funding, transfers, purchases and payouts remain unavailable until a payment provider, verified webhooks, settlement reconciliation and required country checks are completed.'),
          ],
        ),
      ),
    );
  }

  Widget _actionTile(IconData icon, String title, String description, bool enabled,
      {VoidCallback? onTap}) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      minVerticalPadding: 10,
      leading: Icon(icon, color: const Color(0xFFC9A96E)),
      title: Text(title),
      subtitle: Text(description),
      trailing: enabled ? const Icon(Icons.chevron_right) : const Text('Not active'),
      onTap: enabled ? onTap : null,
    ),
  );
}
