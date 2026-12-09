import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/auth_notifier.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import 'forge_button.dart';

const supportEmail = 'support@naabel.com';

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
          Text('Didn\'t find your answer? Send us a message and we\'ll get back to you.',
              style: ForgeType.ui(color: ForgeColors.forgeSlate, fontSize: 12.5)),
          const SizedBox(height: 10),
          ForgeButton(
            label: 'Send us a message',
            icon: Icons.mail_outline_rounded,
            onPressed: () => _showSupportMessageSheet(ctx),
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

/// Help & support → Send us a message: topic + message, emailed to support by
/// the backend with the user's account email as Reply-To.
/// [topic] and [message] pre-fill it, e.g. a refund request for one order.
void showSupportMessageSheet(BuildContext context, {String? topic, String message = ''}) =>
    _showSupportMessageSheet(context, topic: topic, message: message);

void _showSupportMessageSheet(BuildContext context, {String? topic, String message = ''}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
    ),
    builder: (ctx) => _SupportMessageSheet(topic: topic, message: message),
  );
}

// Keys match backend/routes/support.js.
const _topics = [
  ('design', 'My design', Icons.chair_outlined),
  ('bug', 'Bug', Icons.bug_report_outlined),
  ('idea', 'Suggestion', Icons.lightbulb_outline_rounded),
  ('payment', 'Payment', Icons.receipt_long_outlined),
];

class _SupportMessageSheet extends StatefulWidget {
  const _SupportMessageSheet({this.topic, this.message = ''});
  final String? topic;
  final String message;

  @override
  State<_SupportMessageSheet> createState() => _SupportMessageSheetState();
}

class _SupportMessageSheetState extends State<_SupportMessageSheet> {
  late String _topic = widget.topic ?? _topics.first.$1;
  bool _sending = false;
  String? _error;
  late final _message = TextEditingController(text: widget.message);

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final res = await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/support'),
        headers: context.read<AuthNotifier>().service.authHeaders(),
        body: jsonEncode({'topic': _topic, 'message': _message.text.trim()}),
      );
      if (!mounted) return;
      if (res.statusCode != 201) {
        String? msg;
        try {
          msg = (jsonDecode(res.body) as Map?)?['error']?.toString();
        } catch (_) {} // e.g. the global rate limiter's plain-text body
        throw msg ?? 'Could not send your message. Please try again.';
      }
      final messenger = ScaffoldMessenger.of(context);
      // Close Help & support too: a snackbar draws under any open sheet.
      Navigator.of(context).popUntil((r) => r is! ModalBottomSheetRoute);
      messenger.showSnackBar(
        const SnackBar(content: Text('Message sent. We\'ll reply by email.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is String
            ? e
            : 'Couldn\'t reach ForgeRoom. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = context.read<AuthNotifier>().service.currentUser?.email;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 14, 20, 22 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Grabber(),
            Row(
              children: [
                const Expanded(
                  child: _SheetTitle(
                    icon: Icons.mail_outline_rounded,
                    title: 'Send us a message',
                    subtitle: 'Tell us what\'s wrong, missing or worth adding.',
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: ForgeColors.inkSoft),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text('What\'s this about?',
                style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (key, label, icon) in _topics)
                  _TopicChip(
                    label: label,
                    icon: icon,
                    selected: _topic == key,
                    onTap: _sending ? null : () => setState(() => _topic = key),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Your message',
                style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            TextField(
              controller: _message,
              enabled: !_sending,
              minLines: 5,
              maxLines: 8,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'What happened, what you expected instead, or what '
                    'would make ForgeRoom better.',
              ),
            ),
            if (email != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: ForgeColors.paper,
                  borderRadius: BorderRadius.circular(ForgeRadius.control),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_rounded, size: 18, color: ForgeColors.olive),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          const TextSpan(text: 'We\'ll reply to '),
                          TextSpan(
                            text: email,
                            style: const TextStyle(
                                color: ForgeColors.ink, fontWeight: FontWeight.w600),
                          ),
                        ]),
                        style: ForgeType.ui(color: ForgeColors.inkSoft, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style: ForgeType.ui(color: ForgeColors.forgeError, fontSize: 12.5)),
            ],
            const SizedBox(height: 16),
            const Divider(height: 1, color: ForgeColors.line),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _emailSupport(context),
                    child: Text.rich(
                      const TextSpan(children: [
                        TextSpan(text: 'Or email\n'),
                        TextSpan(
                          text: supportEmail,
                          style: TextStyle(color: ForgeColors.clay, fontWeight: FontWeight.w600),
                        ),
                      ]),
                      style: ForgeType.ui(color: ForgeColors.inkSoft, fontSize: 12, height: 1.4),
                    ),
                  ),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _message,
                  builder: (context, value, _) => ForgeButton(
                    label: 'Send message',
                    expand: false,
                    loading: _sending,
                    onPressed: value.text.trim().isEmpty ? null : _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TopicChip extends StatelessWidget {
  const _TopicChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ForgeRadius.chip),
      side: BorderSide(
        color: selected ? ForgeColors.clay : ForgeColors.line,
        width: selected ? 1.5 : 1,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? ForgeColors.clayTint : Colors.white,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon,
                      size: 16,
                      color: selected ? ForgeColors.clayDeep : ForgeColors.inkSoft),
                  const SizedBox(width: 7),
                  Text(label,
                      style: ForgeType.ui(
                          fontSize: 13.5,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
                ],
              ),
            ),
          ),
        ),
      ),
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
