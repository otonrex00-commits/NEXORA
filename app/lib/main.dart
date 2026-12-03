import 'package:flutter/material.dart';

void main() => runApp(const NexoraApp());

class NexoraApp extends StatelessWidget {
  const NexoraApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'NEXORA',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF10131B),
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF6578F6),
            brightness: Brightness.dark,
          ),
        ),
        home: const NexoraHome(),
      );
}

class NexoraHome extends StatefulWidget {
  const NexoraHome({super.key});

  @override
  State<NexoraHome> createState() => _NexoraHomeState();
}

class _NexoraHomeState extends State<NexoraHome> {
  int selected = 0;
  static const sections = [
    ('Pulse', Icons.dynamic_feed_outlined, 'Your social space'),
    ('Stream', Icons.play_circle_outline, 'Video and creators'),
    ('Connect', Icons.forum_outlined, 'Messages and calls'),
    ('Lens', Icons.camera_alt_outlined, 'Capture and create'),
    ('Arcade', Icons.sports_esports_outlined, 'Play and compete'),
    ('Discover', Icons.explore_outlined, 'Explore NEXORA'),
  ];

  @override
  Widget build(BuildContext context) {
    final active = sections[selected];
    return Scaffold(
      appBar: AppBar(
        title: const Text('NEXORA',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2)),
        actions: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_none)),
          IconButton(onPressed: () {}, icon: const Icon(Icons.account_circle_outlined)),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(active.$1.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF9CA8C7),
                    letterSpacing: 1.8,
                    fontWeight: FontWeight.w700,
                  )),
              const SizedBox(height: 8),
              Text(active.$3,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
              const SizedBox(height: 24),
              Expanded(
                child: GridView.builder(
                  itemCount: sections.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.15,
                  ),
                  itemBuilder: (context, index) {
                    final item = sections[index];
                    final isActive = selected == index;
                    return Semantics(
                      button: true,
                      selected: isActive,
                      label: item.$1,
                      child: Material(
                        color: isActive
                            ? const Color(0xFF242C43)
                            : const Color(0xFF191E2A),
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => setState(() => selected = index),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Icon(item.$2, size: 28,
                                    color: isActive
                                        ? const Color(0xFF9BAAFF)
                                        : Colors.white70),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.$1,
                                        style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 4),
                                    Text(item.$3,
                                        style: const TextStyle(
                                            color: Colors.white60, fontSize: 12)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const Text('Your space. Your people. Your world.',
                  style: TextStyle(color: Colors.white38, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
