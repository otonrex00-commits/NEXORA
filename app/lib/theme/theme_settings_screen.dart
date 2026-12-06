import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'nexora_theme_controller.dart';
import '../home/digital_store_screen.dart';

class ThemeSettingsScreen extends StatefulWidget {
  const ThemeSettingsScreen({super.key});

  @override
  State<ThemeSettingsScreen> createState() => _ThemeSettingsScreenState();
}

class _ThemeSettingsScreenState extends State<ThemeSettingsScreen> {
  @override
  void initState() {
    super.initState();
    NexoraThemeController.instance.refreshEntitlements().then((_) {
      if (mounted) setState(() {});
    });
  }

  static const _accents = <int>[
    0xFFC9A96E,
    0xFFE5D3AC,
    0xFF8B5CF6,
    0xFF0F9D8A,
    0xFFD97757,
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
            const SizedBox(height: 14),
            Text('App wallpaper',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: controller.wallpaperBytes == null
                    ? const Icon(Icons.wallpaper_outlined)
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          controller.wallpaperBytes!,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                title: const Text('Custom background image'),
                subtitle: Text(controller.hasWallpaper
                    ? 'Your wallpaper is active on this device.'
                    : 'The default background stays pure black until you choose an image.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _chooseWallpaper,
              ),
            ),
            if (controller.hasWallpaper)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _removeWallpaper,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove wallpaper'),
                ),
              ),
            const SizedBox(height: 14),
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
            const SizedBox(height: 18),
            Text('Premium home screen styles',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Luxury interface finishes for the NEXORA home screen and app surfaces. Preview each style before unlocking.',
              style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            _premiumThemeTile(context, controller, NexoraThemeKind.diamond,
              'Diamond', 'Ice glass, pale silver and cool blue highlights.',
              const Color(0xFF8FBDE8), const Color(0xFFF1F6FC)),
            _premiumThemeTile(context, controller, NexoraThemeKind.gold,
              'Gold', 'Black stone surfaces with warm champagne-gold details.',
              const Color(0xFFD6B15E), const Color(0xFF17130B)),
            _premiumThemeTile(context, controller, NexoraThemeKind.obsidian,
              'Obsidian', 'Deep black, graphite panels and polished silver.',
              const Color(0xFFC5CCDA), const Color(0xFF080A0F)),
            _premiumThemeTile(context, controller, NexoraThemeKind.aurora,
              'Aurora', 'Midnight teal with subtle mint and violet accents.',
              const Color(0xFF62D6C6), const Color(0xFF0B1720)),
            const SizedBox(height: 12),
            Card(child: ListTile(
              leading: const Icon(Icons.phone_iphone_outlined),
              title: const Text('Premium home screen display'),
              subtitle: const Text('The selected premium style carries through the NEXORA main home screen, navigation, cards and controls. Phone launcher icons and wallpapers are separate OS features.'),
              trailing: const Icon(Icons.workspace_premium_outlined),
            )),
            const SizedBox(height: 20),
            Card(
              child: ListTile(
                leading: const Icon(Icons.policy_outlined),
                title: const Text('Open-source licenses'),
                subtitle: const Text('Review third-party software licenses used by NEXORA.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'NEXORA Connect',
                ),
              ),
            ),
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

  Future<void> _chooseWallpaper() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 78,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        throw Exception('Choose a JPEG, PNG or WebP image for your wallpaper.');
      }
      final oriented = img.bakeOrientation(decoded);
      final resized = oriented.width >= oriented.height
          ? img.copyResize(oriented, width: 1440)
          : img.copyResize(oriented, height: 1440);
      var output = img.encodeJpg(resized, quality: 78);
      if (output.length > 1500 * 1024) {
        final smaller = oriented.width >= oriented.height
            ? img.copyResize(oriented, width: 1080)
            : img.copyResize(oriented, height: 1080);
        output = img.encodeJpg(smaller, quality: 66);
      }
      if (output.length > 1500 * 1024) {
        throw Exception('This image is too large. Choose a smaller wallpaper.');
      }
      await NexoraThemeController.instance.setWallpaperBytes(
        Uint8List.fromList(output),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('App wallpaper updated. The NEXORA splash screen is unchanged.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not set wallpaper: $e')),
        );
      }
    }
  }

  Future<void> _removeWallpaper() async {
    await NexoraThemeController.instance.clearWallpaper();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Default black background restored.')),
      );
    }
  }

  Widget _premiumThemeTile(
    BuildContext context,
    NexoraThemeController controller,
    NexoraThemeKind kind,
    String name,
    String description,
    Color accent,
    Color surface,
  ) {
    final unlocked = controller.isUnlocked(kind);
    final selected = controller.selected == kind;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _previewPremium(context, controller, kind, name,
          description, accent, surface, unlocked),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
              width: 72, height: 64,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.75), width: 1.4),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(height: 5, width: 28, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(8))),
                  const Spacer(),
                  Row(children: [
                    Expanded(child: Container(height: 18, decoration: BoxDecoration(color: accent.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(5)))),
                    const SizedBox(width: 4),
                    Expanded(child: Container(height: 18, decoration: BoxDecoration(color: accent.withValues(alpha: 0.48), borderRadius: BorderRadius.circular(5)))),
                  ]),
                ]),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$name Theme', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(description, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 5),
              Text(unlocked ? (selected ? 'ACTIVE' : 'UNLOCKED') : 'PREMIUM · PREVIEW',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: accent, fontWeight: FontWeight.w900, letterSpacing: 1.0)),
            ])),
            Icon(unlocked ? (selected ? Icons.check_circle : Icons.chevron_right) : Icons.lock_outline),
          ]),
        ),
      ),
    );
  }

  Future<void> _previewPremium(
    BuildContext context,
    NexoraThemeController controller,
    NexoraThemeKind kind,
    String name,
    String description,
    Color accent,
    Color surface,
    bool unlocked,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$name Theme preview'),
        content: Container(
          width: 320,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent, width: 1.2),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('NEXORA', style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 2)),
            const SizedBox(height: 12),
            Container(height: 44, decoration: BoxDecoration(color: accent.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 8),
            Text('Home screen preview', style: TextStyle(color: name == 'Diamond' ? const Color(0xFF182235) : Colors.white, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(description, style: TextStyle(color: name == 'Diamond' ? const Color(0xFF526078) : Colors.white70)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
          FilledButton(
            onPressed: unlocked ? () async {
              final applied = await controller.select(kind);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (mounted && applied) setState(() {});
            } : () {
              Navigator.pop(dialogContext);
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const DigitalStoreScreen()));
            },
            child: Text(unlocked ? 'Apply theme' : 'View in Store'),
          ),
        ],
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
