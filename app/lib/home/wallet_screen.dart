import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'digital_store_screen.dart';
import 'crypto_wallet_screen.dart';
import '../services/crypto_wallet_auth.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  bool loading = true;
  String? error;
  String status = 'not_created';
  String currency = 'NGN';
  int balanceMinor = 0;
  List<Map<String, dynamic>> transactions = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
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
        transactions = [];
      } else {
        status = balance['status'].toString();
        currency = balance['currency'].toString().trim();
        balanceMinor = (balance['balance_minor'] as num).toInt();
        final rows = await db.from('wallet_transactions')
          .select('id,transaction_type,amount_minor,currency,status,created_at')
          .eq('wallet_account_id', balance['wallet_account_id'])
          .order('created_at', ascending: false).limit(50);
        transactions = List<Map<String, dynamic>>.from(rows);
      }
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }

  String money(int minor, {bool signed = false}) {
    final amount = (minor.abs() / 100).toStringAsFixed(2);
    final sign = signed && minor > 0 ? '+' : '';
    final negative = minor < 0 ? '-' : '';
    return '$currency $sign$negative$amount';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('NEXORA Wallet')),
    body: RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('AVAILABLE BALANCE',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 1.4)),
                const SizedBox(height: 12),
                Text(loading ? '••••••' : money(balanceMinor),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Text('Wallet status: ${status.replaceAll('_', ' ')}'),
                const SizedBox(height: 6),
                const Text('Balance is calculated from the server-controlled ledger. Pending funds are not spendable.'),
              ]),
            ),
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
            padding: const EdgeInsets.all(14),
            child: Text('Wallet data could not be loaded. Pull down to retry.\n$error'))),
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
            final amountLabel = '$prefix${money(amount)}';
            final transactionStatus = row['status'].toString();
            final createdAt = row['created_at'].toString();
            return Card(child: ListTile(
              leading: Icon(incoming ? Icons.south_west : Icons.north_east),
              title: Text(type.replaceAll('_', ' ').toUpperCase()),
              subtitle: Text('$transactionStatus · $createdAt'),
              trailing: Text(amountLabel,
                style: TextStyle(fontWeight: FontWeight.w700,
                  color: incoming ? Colors.green : Theme.of(context).colorScheme.onSurface)),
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
          const Text('Payments are not enabled yet. Funding, transfers, purchases and payouts will remain unavailable until a payment provider, signed webhook verification, settlement reconciliation and required country checks are completed.'),
        ],
      ),
    ),
  );

  Widget _actionTile(IconData icon, String title, String description, bool enabled,
      {VoidCallback? onTap}) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      minVerticalPadding: 10,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(description),
      trailing: enabled ? const Icon(Icons.chevron_right) : const Text('Not active'),
      onTap: enabled ? onTap : null,
    ),
  );
}
