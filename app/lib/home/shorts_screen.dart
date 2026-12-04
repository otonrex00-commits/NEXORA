import 'package:material_ui/material_ui.dart';
import 'destination_screen.dart';
import 'creator_verification_screen.dart';

class ShortsScreen extends StatelessWidget {
  const ShortsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('NEXORA SHORTS'),
          actions: [
            IconButton(
              tooltip: 'Shorts creator verification',
              icon: const Icon(Icons.verified_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const CreatorVerificationScreen(),
              )),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC9A96E).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.smart_display_outlined,
                      size: 38,
                      color: Color(0xFFC9A96E),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Short videos, made to move',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'This is the dedicated vertical-video destination. '
                    'Shorts publishing and swipeable playback need a separate '
                    'video format and playback pipeline before real Shorts can appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 22),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const CreatorVerificationScreen(),
                    )),
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Shorts creator verification'),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DestinationScreen(index: 3),
                      ),
                    ),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Open Lens'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
