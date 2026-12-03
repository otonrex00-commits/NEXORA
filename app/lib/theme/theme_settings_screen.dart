import 'package:material_ui/material_ui.dart';
import 'nexora_theme_controller.dart';
import '../home/digital_store_screen.dart';

class ThemeSettingsScreen extends StatelessWidget {
  const ThemeSettingsScreen({super.key});

  static const _accents = <int>[
    0xFF6578F6,
    0xFF8B5CF6,
    0xFF0F9D8A,
    0xFFD97757,
    0xFFCA4D83,
    0xFF3D86C6,
  ];

  @override
  Widget build(BuildContext context) {
    final controller = NexoraThemeController.instance;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Themes')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Make NEXORA yours',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'Your theme changes the app interface, never the official NEXORA logo or opening screen.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Card(
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                title: const Text('Light appearance'),
                subtitle: const Text('Switch between NEXORA dark and light themes.'),
                value: controller.isLight,
                onChanged: controller.setLightMode,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const DigitalStoreScreen())),
              icon: const Icon(Icons.shopping_bag_outlined),
              label: const Text('Explore Digital Store'),
            ),
            const SizedBox(height: 14),
            _themeTile(
              context,
              title: 'Default Theme',
              description: 'The standard NEXORA appearance.',
              selected: controller.selected == NexoraThemeKind.defaultTheme,
              onTap: () => controller.select(NexoraThemeKind.defaultTheme),
            ),
            _themeTile(
              context,
              title: 'Go Theme',
              description: 'Exclusive to eligible NEXORA Go subscribers.',
              locked: true,
              selected: false,
              onTap: () => _showLocked(context, 'Go Theme requires a verified eligible subscription.'),
            ),
            _themeTile(
              context,
              title: 'My Theme',
              description: 'Choose your own accent and light or dark appearance.',
              selected: controller.selected == NexoraThemeKind.myTheme,
              onTap: () => controller.select(NexoraThemeKind.myTheme),
            ),
            if (controller.selected == NexoraThemeKind.myTheme) ...[
              const SizedBox(height: 14),
              Text('Accent colour',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: _accents.map((value) {
                  final selected = controller.myAccent == value;
                  return Semantics(
                    button: true,
                    label: 'Choose accent colour',
                    selected: selected,
                    child: InkWell(
                      onTap: () => controller.setMyAccent(value),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Color(value),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? Theme.of(context).colorScheme.onSurface
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: selected
                            ? const Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),

            ],
            _themeTile(
              context,
              title: 'Premium Themes',
              description: 'Exclusive designs from the NEXORA digital store.',
              locked: true,
              selected: false,
              onTap: () => _showLocked(context, 'Premium Themes unlock after a verified store purchase.'),
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 10),
            Text(
              'Brand protection: the NEXORA launch screen, official logo and permanent identity remain fixed across every theme.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _themeTile(
    BuildContext context, {
    required String title,
    required String description,
    required bool selected,
    required VoidCallback onTap,
    bool locked = false,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        minVerticalPadding: 12,
        onTap: onTap,
        title: Text(title),
        subtitle: Text(description),
        trailing: locked
            ? const Icon(Icons.lock_outline)
            : Icon(selected
                ? Icons.radio_button_checked
                : Icons.radio_button_off),
      ),
    );
  }

  void _showLocked(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
