import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/auth_notifier.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import 'forge_button.dart';

const supportEmail = 'support@forgeroom.naabel.com';

const _faqs = [
  (
    'How does ForgeRoom design my room?',
    'Add a photo of your room, its size and your preferred style. The AI '
        'studies the photo (furniture, windows, lighting, problem spots) and '
        'writes a plan for that exact room: layout, colour palette, decoration '
        'ideas and furniture you can buy, plus a picture of the redesigned room. '
        'No photo? It plans from your description and room size instead.',
  ),
  (
    'What kind of photo works best?',
    'Stand in a corner and take one wide photo in daylight so most of the room '
        'is visible. Blurry, very dark or close-up photos give weaker results.',
  ),
  (
    'Why does my report say "Demo mode"?',
    'The AI service isn\'t set up right now, so ForgeRoom showed a sample plan '
        'instead of analysing your photo. Please try again later; if it keeps '
        'happening, contact us.',
  ),
  (
    'Are the ideas OK for a rented home?',
    'Yes. Plans avoid drilling, permanent paint and structural changes, and aim '
        'to stay budget-friendly.',
  ),
  (
    'Are furniture prices up to date?',
    'Products and prices come from IKEA Malaysia and may be up to a day old. '
        'Saved designs keep the price from when they were made, so check the IKEA '
        'page before buying. If a product couldn\'t be found, you\'ll see a link to '
        'search IKEA instead.',
  ),
  (
    'What happens to my photo?',
    'Your photo is sent to our AI providers (Anthropic and OpenAI) to analyse '
        'the room and create the render. We don\'t keep the original photo; only '
        'the generated render is stored on our server. See the Privacy policy in '
        'Profile for details.',
  ),
];

/// Profile → Help & support: FAQ plus an email-us button.
void showHelpSupportSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          const _Grabber(),
          const _SheetTitle(
            icon: Icons.help_outline_rounded,
            title: 'Help & support',
            subtitle: 'Common questions, answered.',
          ),
          const SizedBox(height: 8),
          for (final (q, a) in _faqs)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 12),
              // Default is centre, which indents answers shorter than one line.
              expandedAlignment: Alignment.centerLeft,
              shape: const Border(),
              title: Text(q,
                  style: ForgeType.ui(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              children: [
                Text(a,
                    style: ForgeType.ui(
                        color: ForgeColors.forgeSlate, fontSize: 13, height: 1.45)),
              ],
            ),
          const SizedBox(height: 20),
          Text('Still need help? Email us and include what you were doing when it went wrong.',
              style: ForgeType.ui(color: ForgeColors.forgeSlate, fontSize: 12.5)),
          const SizedBox(height: 10),
          ForgeButton(
            label: 'Email support',
            icon: Icons.mail_outline_rounded,
            onPressed: () => _emailSupport(ctx),
          ),
        ],
      ),
    ),
  );
}

Future<void> _emailSupport(BuildContext context) async {
  // Build the query by hand: Uri.queryParameters encodes spaces as '+', which
  // most mail apps show literally.
  final uri = Uri.parse('mailto:$supportEmail'
      '?subject=${Uri.encodeComponent('ForgeRoom support')}');
  final opened = await launchUrl(uri);
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No email app found. Write to $supportEmail')),
    );
  }
}

/// Profile → Rate ForgeRoom: 1–5 stars plus an optional comment, saved to the
/// backend (the app is a PWA, so there is no store rating to send people to).
void showRateAppSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
    ),
    builder: (ctx) => const _RateAppSheet(),
  );
}

class _RateAppSheet extends StatefulWidget {
  const _RateAppSheet();

  @override
  State<_RateAppSheet> createState() => _RateAppSheetState();
}

class _RateAppSheetState extends State<_RateAppSheet> {
  int _rating = 0;
  bool _sending = false;
  String? _error;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final res = await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/feedback'),
        headers: context.read<AuthNotifier>().service.authHeaders(),
        body: jsonEncode({'rating': _rating, 'comment': _comment.text.trim()}),
      );
      if (!mounted) return;
      if (res.statusCode != 201) {
        final msg = (jsonDecode(res.body) as Map?)?['error']?.toString();
        throw Exception(msg ?? 'Could not send your rating.');
      }
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Thanks for rating ForgeRoom!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 14, 20, 22 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Grabber(),
            const _SheetTitle(
              icon: Icons.star_outline_rounded,
              title: 'Rate ForgeRoom',
              subtitle: 'How is ForgeRoom working for you?',
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i star${i == 1 ? '' : 's'}',
                    iconSize: 36,
                    onPressed: _sending ? null : () => setState(() => _rating = i),
                    icon: Icon(
                      i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: ForgeColors.forgeAmber,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _comment,
              enabled: !_sending,
              maxLines: 4,
              maxLength: 1000,
              decoration: const InputDecoration(
                hintText: 'Tell us what you like or what we could improve (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 4),
              Text(_error!,
                  style: ForgeType.ui(color: ForgeColors.forgeError, fontSize: 12.5)),
            ],
            const SizedBox(height: 12),
            ForgeButton(
              label: 'Send rating',
              loading: _sending,
              onPressed: _rating == 0 ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _Grabber extends StatelessWidget {
  const _Grabber();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 38,
          height: 4,
          margin: const EdgeInsets.only(bottom: 18),
          decoration: BoxDecoration(
            color: ForgeColors.forgeBorder,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: ForgeColors.forgeRust, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: ForgeType.display(
                        color: ForgeColors.forgeBlack, fontSize: 22, letterSpacing: -0.3)),
                const SizedBox(height: 3),
                Text(subtitle,
                    style: ForgeType.ui(
                        color: ForgeColors.forgeSlate, fontSize: 12.5, height: 1.35)),
              ],
            ),
          ),
        ],
      );
}
