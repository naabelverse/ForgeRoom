import 'package:flutter/material.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_bottom_nav.dart';
import '../widgets/forge_card.dart';
import '../widgets/section_header.dart';
import 'history_screen.dart';
import 'input_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const _HomeFeed(),
      const InputScreen(),
      const HistoryScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: ForgeBottomNav(
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
      ),
    );
  }
}

class _HomeFeed extends StatelessWidget {
  const _HomeFeed();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ForgeAnimations.fadeInUp(SectionHeader(
          title: 'Hello,',
          subtitle: 'Ready to design your space?',
        )),
        const SizedBox(height: 8),
        ForgeAnimations.fadeInUp(
          delay: const Duration(milliseconds: 80),
          ForgeCard(
            onTap: () => Navigator.push(
              context,
              ForgeAnimations.fadeThrough(const InputScreen()),
            ),
            child: Row(
              children: [
                Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.add_a_photo_outlined,
                      color: ForgeColors.forgeAmber),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Start a new design',
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      const Text(
                        'Snap a photo, describe your space, get a plan.',
                        style: TextStyle(color: ForgeColors.forgeSlate),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios,
                    size: 16, color: ForgeColors.forgeSlate),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        ForgeAnimations.fadeInUp(
          delay: const Duration(milliseconds: 160),
          SectionHeader(title: 'How ForgeRoom works'),
        ),
        ForgeAnimations.fadeInUp(
          delay: const Duration(milliseconds: 200),
          const _StepList(),
        ),
      ],
    );
  }
}

class _StepList extends StatelessWidget {
  const _StepList();

  static const steps = [
    ('Photo your room', 'We analyze the space with a vision model.'),
    ('Describe & measure', 'Add dimensions, style, and what you need.'),
    ('Get a plan', 'Layout, palette, decoration ideas, real products.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(steps.length, (i) {
        final (title, desc) = steps[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ForgeCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: ForgeColors.forgeBlack,
                  child: Text('${i + 1}',
                      style: const TextStyle(
                          color: ForgeColors.forgeCream,
                          fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(desc,
                          style: const TextStyle(color: ForgeColors.forgeSlate, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}