import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DigitalStoreScreen extends StatefulWidget {
  const DigitalStoreScreen({super.key});
  @override
  State<DigitalStoreScreen> createState() => _DigitalStoreScreenState();
}

class _DigitalStoreScreenState extends State<DigitalStoreScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> orders = [];
  String category = 'all';

  static const categories = <String, String>{
    'all': 'All', 'theme': 'Themes', 'wallpaper': 'Wallpapers',
    'profile_design': 'Profiles', 'emoji_pack': 'Emoji',
    'sticker_pack': 'Stickers', 'chat_personalisation': 'Chat',
    'storage': 'Storage', 'subscription': 'Plans',
  };

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final db = Supabase.instance.client;
      final productRows = await db.from('store_products')
        .select('id,product_key,name,description,category,price_minor,currency,billing_type,purchase_enabled')
        .eq('is_active', true).order('category').order('name');
      products = List<Map<String, dynamic>>.from(productRows);
      final orderRows = await db.from('store_orders')
        .select('id,status,amount_minor,currency,created_at,store_products(name)')
        .order('created_at', ascending: false).limit(20);
      orders = List<Map<String, dynamic>>.from(orderRows);
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = category == 'all'
      ? products : products.where((p) => p['category'] == category).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Digital Store')),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text('A considered collection for your NEXORA experience.',
              style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('Browse optional personalisation and services. Your core communication features remain available without a purchase.',
              style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 18),
            SizedBox(height: 42, child: ListView(
              scrollDirection: Axis.horizontal,
              children: categories.entries.map((entry) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(entry.value),
                  selected: category == entry.key,
                  onSelected: (_) => setState(() => category = entry.key),
                ),
              )).toList(),
            )),
            const SizedBox(height: 18),
            if (loading) const Center(child: Padding(
              padding: EdgeInsets.all(28), child: CircularProgressIndicator())),
            if (error != null) Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('The store could not be loaded. Pull down to retry.\n$error'))),
            if (!loading && error == null && visible.isEmpty)
              const Padding(padding: EdgeInsets.all(24),
                child: Text('No products in this collection yet.')),
            ...visible.map(_productCard),
            const SizedBox(height: 24),
            Text('Purchase history', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (!loading && orders.isEmpty)
              const Card(child: ListTile(
                leading: Icon(Icons.receipt_long_outlined),
                title: Text('No purchases yet'),
                subtitle: Text('Your completed and pending store orders will appear here.'))),
            ...orders.map((order) {
              final product = order['store_products'];
              final name = product is Map ? product['name']?.toString() : 'NEXORA purchase';
              final amount = (order['amount_minor'] as num).toInt() / 100;
              return Card(child: ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(name ?? 'NEXORA purchase'),
                subtitle: Text('${order['status']} · ${order['created_at']}'),
                trailing: Text('${order['currency']} ${amount.toStringAsFixed(2)}'),
              ));
            }),
          ],
        ),
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> product) {
    final categoryName = categories[product['category']] ?? 'Digital item';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(_iconFor(product['category']?.toString() ?? ''),
              color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(product['name'].toString(),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(product['description'].toString(),
              style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Text(categoryName.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 1.1)),
          ])),
          const SizedBox(width: 8),
          const Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('Wallet checkout inactive', textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11)),
            SizedBox(height: 6),
            Icon(Icons.account_balance_wallet_outlined, size: 20),
          ]),
        ]),
      ),
    );
  }

  IconData _iconFor(String value) => switch (value) {
    'theme' => Icons.palette_outlined,
    'wallpaper' => Icons.wallpaper_outlined,
    'profile_design' => Icons.account_circle_outlined,
    'emoji_pack' => Icons.sentiment_satisfied_alt_outlined,
    'sticker_pack' => Icons.sticky_note_2_outlined,
    'chat_personalisation' => Icons.chat_bubble_outline,
    'storage' => Icons.cloud_outlined,
    'subscription' => Icons.workspace_premium_outlined,
    _ => Icons.shopping_bag_outlined,
  };
}
