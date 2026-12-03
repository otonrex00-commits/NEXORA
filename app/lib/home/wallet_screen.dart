import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final account = await Supabase.instance.client.from('wallet_accounts')
        .select('id,currency,status').eq('owner_user_id', userId).maybeSingle();
      if (account == null) {
        status = 'not_created';
        transactions = [];
      } else {
        status = account['status'].toString();
        currency = account['currency'].toString().trim();
        final rows = await Supabase.instance.client.from('wallet_transactions')
          .select('id,transaction_type,amount_minor,currency,status,created_at')
          .eq('wallet_account_id', account['id']).order('created_at', ascending: false).limit(100);
        transactions = List<Map<String, dynamic>>.from(rows);
        balanceMinor = 0;
        for (final row in transactions) {
          if (row['status'] != 'posted') continue;
          final amount = (row['amount_minor'] as num).toInt();
          final type = row['transaction_type'].toString();
          if (type == 'deposit' || type == 'transfer_in' || type == 'refund') {
            balanceMinor += amount;
          } else {
            balanceMinor -= amount;
          }
        }
      }
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }

  String money(int minor) {
    final amount = (minor.abs() / 100).toStringAsFixed(2);
    return '$currency ${minor < 0 ? '-' : ''}$amount';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Wallet')),
    body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(20), children: [
      Card(color: const Color(0xFF202A43), child: Padding(padding: const EdgeInsets.all(22), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('AVAILABLE BALANCE', style: TextStyle(letterSpacing: 1.5, color: Colors.white70)),
          const SizedBox(height: 10),
          Text(loading ? '••••••' : money(balanceMinor),
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Text('Account status: ${status.replaceAll('_', ' ')}',
            style: const TextStyle(color: Colors.white70)),
        ]))),
      const SizedBox(height: 18),
      const Text('Wallet actions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      const Card(child: ListTile(leading: Icon(Icons.account_balance_wallet_outlined),
        title: Text('Add money and transfers are not enabled yet'),
        subtitle: Text('A verified payment provider, webhook verification and ledger reconciliation must be connected before real funds can move.'))),
      const SizedBox(height: 18),
      const Text('Recent activity', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (loading) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
      if (error != null) Text(error!, style: const TextStyle(color: Colors.redAccent)),
      if (!loading && transactions.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 22),
        child: Text('No transactions yet.', style: TextStyle(color: Colors.white60))),
      ...transactions.map((row) => Card(child: ListTile(
        leading: const Icon(Icons.receipt_long_outlined),
        title: Text(row['transaction_type'].toString().replaceAll('_', ' ').toUpperCase()),
        subtitle: Text('${row['status']} · ${row['created_at']}'),
        trailing: Text(money((row['amount_minor'] as num).toInt())),
      ))),
    ])),
  );
}
