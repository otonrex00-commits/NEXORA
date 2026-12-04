import 'package:material_ui/material_ui.dart';

class CryptoWalletScreen extends StatelessWidget {
  const CryptoWalletScreen({super.key});

  static const _networks = <_TestNetwork>[
    _TestNetwork('Base Sepolia', 'EVM · Chain ID 84532', 'ETH', Icons.layers_outlined),
    _TestNetwork('Ethereum Sepolia', 'EVM · Chain ID 11155111', 'ETH', Icons.diamond_outlined),
    _TestNetwork('Polygon Amoy', 'EVM · Chain ID 80002', 'POL', Icons.hexagon_outlined),
    _TestNetwork('BNB Smart Chain Testnet', 'EVM · Chain ID 97', 'tBNB', Icons.token_outlined),
    _TestNetwork('Solana Devnet', 'Solana test cluster', 'SOL', Icons.bolt_outlined),
    _TestNetwork('TRON Nile', 'TRON test network', 'tTRX', Icons.account_tree_outlined),
    _TestNetwork('Bitcoin Signet', 'Native Bitcoin test network', 'BTC', Icons.currency_bitcoin),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('NEXORA Crypto'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.tertiaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'TESTNET ONLY',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onTertiaryContainer,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined, size: 30, color: colors.primary),
                  const SizedBox(height: 12),
                  Text('Your keys. Your control.',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    )),
                  const SizedBox(height: 8),
                  const Text(
                    'NEXORA is being prepared as a non-custodial wallet. '
                    'Wallet keys will be generated and signed on your device. '
                    'Your recovery phrase will never be uploaded to NEXORA servers.',
                  ),
                  const SizedBox(height: 14),
                  const _StatusLine(
                    icon: Icons.lock_outline,
                    text: 'Recovery phrase: 12/24 words, device-only handling',
                  ),
                  const _StatusLine(
                    icon: Icons.cloud_off_outlined,
                    text: 'Private keys and recovery words: never stored in Supabase',
                  ),
                  const _StatusLine(
                    icon: Icons.science_outlined,
                    text: 'Only test networks are configured in this phase',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text('Test networks',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            )),
          const SizedBox(height: 6),
          Text('Network adapters will be connected and validated one at a time.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            )),
          const SizedBox(height: 10),
          ..._networks.map((network) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              minVerticalPadding: 10,
              leading: CircleAvatar(
                backgroundColor: colors.secondaryContainer,
                child: Icon(network.icon, color: colors.onSecondaryContainer),
              ),
              title: Text(network.name,
                style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(network.detail),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(network.gasAsset,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('Testnet', style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.tertiary,
                  )),
                ],
              ),
            ),
          )),
          const SizedBox(height: 18),
          Text('Supported asset plan',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            )),
          const SizedBox(height: 8),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _AssetChip('BTC · Signet'),
              _AssetChip('ETH · Testnets'),
              _AssetChip('USDC · Verified contracts pending'),
              _AssetChip('USDT · Verified contracts pending'),
              _AssetChip('SOL · Devnet'),
              _AssetChip('BNB · BSC Testnet'),
              _AssetChip('POL · Network fees'),
              _AssetChip('TRX · Network fees'),
            ],
          ),
          const SizedBox(height: 18),
          Card(
            color: colors.surfaceContainerHighest,
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Wallet creation, recovery phrase display, signing, deposits and '
                'withdrawals are not active yet. They will remain unavailable '
                'until the audited wallet SDK, recovery tests and testnet '
                'transaction checks are complete. Do not send real cryptocurrency '
                'to any address shown during development.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TestNetwork {
  const _TestNetwork(this.name, this.detail, this.gasAsset, this.icon);
  final String name;
  final String detail;
  final String gasAsset;
  final IconData icon;
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class _AssetChip extends StatelessWidget {
  const _AssetChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(label),
    visualDensity: VisualDensity.compact,
  );
}
