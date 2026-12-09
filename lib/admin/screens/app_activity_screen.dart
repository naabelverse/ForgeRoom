import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/charts.dart';

/// '1 design', '2 designs'.
String plural(int n, String one) => '$n $one${n == 1 ? '' : 's'}';

const _groups = [
  ('', 'All'),
  ('feature', 'Used a feature'),
  ('error', 'Errors'),
  ('security', 'Sign-in & security'),
  ('deleted', 'Account deleted'),
];

/// The tag shown in the feed for an event type.
(String, ChipTone) eventKind(String? type) => switch (type) {
      'pdf_download' ||
      'share_image' ||
      'share_pdf' ||
      'share_text' ||
      'ikea_tap' ||
      'paywall_open' ||
      'design_saved' ||
      'shopping_list_open' ||
      'explore_style_open' ||
      'notifications_open' =>
        ('Feature', ChipTone.ok),
      'app_error' => ('Error', ChipTone.critical),
      'login_failed' || 'password_reset_request' => ('Security', ChipTone.warning),
      _ => ('Account', ChipTone.neutral),
    };

/// What happened, in words.
String eventText(Json e) {
  final meta = e['meta'] is Map ? e['meta'] as Map : const {};
  return switch (e['type']) {
    'pdf_download' => 'Downloaded the PDF plan',
    'share_image' => 'Shared the before/after image',
    'share_pdf' => 'Shared the PDF plan',
    'share_text' => 'Shared the design as text',
    'ikea_tap' => 'Opened an IKEA link',
    'paywall_open' => 'Opened the Pro offer',
    'design_saved' => 'Saved a design',
    'shopping_list_open' => 'Opened the shopping list',
    'explore_style_open' when '${e['label'] ?? ''}'.isNotEmpty => 'Opened ${e['label']} in Explore',
    'explore_style_open' => 'Opened a style in Explore',
    'notifications_open' => 'Opened the notifications',
    'app_error' => 'App error',
    'login_failed' => 'Wrong password',
    'password_reset_request' => 'Asked for a password reset',
    'account_deleted' => 'Account deleted by ${meta['by'] == 'admin' ? 'an admin' : 'the user'}, '
        '${plural((meta['designs'] as num?)?.toInt() ?? 0, 'design')}',
    final other => '$other',
  };
}

/// The user's name; events without an account say why.
String eventUser(Json e) {
  final u = e['userId'];
  if (u is Map) return u['name']?.toString() ?? '';
  return e['type'] == 'account_deleted' ? 'Deleted user' : '(no account)';
}

String platformText(Object? platform, Object? version) {
  final name = switch (platform) {
    'web' => 'Web',
    'android' => 'Android',
    'ios' => 'iOS',
    _ => 'Unknown',
  };
  final v = version?.toString() ?? '';
  return v.isEmpty ? name : '$name · $v';
}

const _featureNames = {
  'ikea_tap': 'IKEA taps',
  'pdf_download': 'PDF downloads',
  'share': 'Shares',
  'paywall_open': 'Pro offer opens',
  'shopping_list_open': 'Shopping list opens',
  'explore_style_open': 'Explore style opens',
  'notifications_open': 'Notification opens',
};

/// App activity: who uses the app, which features, errors and sign-in problems,
/// with a feed of the events behind the numbers.
class AppActivityScreen extends StatefulWidget {
  const AppActivityScreen({super.key, this.userId, this.userName, this.onOpenUser});

  /// Starts the feed filtered to one user.
  final String? userId;
  final String? userName;
  final ValueChanged<String>? onOpenUser;

  @override
  State<AppActivityScreen> createState() => _AppActivityScreenState();
}

class _AppActivityScreenState extends State<AppActivityScreen> with PagedList<AppActivityScreen> {
  String _group = '';
  String _platform = '';
  String _days = '7';
  String? _userId;

  Json? _summary;
  String? _summaryError;

  @override
  String get listPath => '/api/admin/app-activity';

  @override
  Map<String, String> get listQuery => {
        'group': _group,
        'platform': _platform,
        'days': _days,
        if (_userId != null) 'userId': _userId!,
      };

  @override
  void initState() {
    super.initState();
    _userId = widget.userId;
    _loadSummary();
    reload();
  }

  Future<void> _loadSummary() async {
    setState(() => _summaryError = null);
    try {
      final body = await api.get('/api/admin/app-activity/summary');
      if (mounted) setState(() => _summary = body);
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _summaryError = e.message);
    }
  }

  void _filter(VoidCallback change) {
    setState(change);
    reload();
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(children: [
      // The CSV follows the filters on screen.
      AdminPageHeader(
          eyebrow: 'Monitor', title: 'App activity', actions: [ExportButton('app-events', query: listQuery)]),
      if (_summaryError != null)
        Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: ErrorPanel(message: _summaryError!, onRetry: _loadSummary))
      else if (_summary == null)
        const LoadingPanel()
      else
        ..._summaryWidgets(_summary!),
      FilterBar(children: [
        for (final (value, label) in _groups)
          ChoiceChip(
            label: Text(label),
            selected: _group == value,
            showCheckmark: false,
            selectedColor: ForgeColors.ink,
            backgroundColor: ForgeColors.paper,
            side: BorderSide(color: _group == value ? ForgeColors.ink : ForgeColors.line),
            labelStyle: ForgeType.ui(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _group == value ? ForgeColors.forgeCream : ForgeColors.ink),
            onSelected: (_) => _filter(() => _group = value),
          ),
        FilterDropdown(
          value: _platform,
          options: const [('', 'All platforms'), ('web', 'Web'), ('android', 'Android'), ('ios', 'iOS')],
          onChanged: (v) => _filter(() => _platform = v),
        ),
        FilterDropdown(
          value: _days,
          options: const [('7', 'Last 7 days'), ('1', 'Last 24 hours'), ('30', 'Last 30 days'), ('90', 'Last 90 days')],
          onChanged: (v) => _filter(() => _days = v),
        ),
        if (_userId != null)
          InputChip(
            label: Text('User: ${widget.userName ?? ''}'),
            onDeleted: () => _filter(() => _userId = null),
          ),
      ]),
      listOr(AdminTable<Json>(
        rows: items,
        idOf: (e) => '${e['_id']}',
        page: page,
        total: total,
        limit: limit,
        onPage: (p) => reload(toPage: p),
        onSelect: (e) {
          final u = e['userId'];
          if (u is Map) widget.onOpenUser?.call('${u['_id']}');
        },
        emptyText: 'No app activity matches these filters.',
        columns: [
          AdminColumn('When', width: 110, (e) => Text(timeAgo(e['createdAt'], DateTime.now()))),
          AdminColumn('User', flex: 2, (e) => Text(eventUser(e), maxLines: 1, overflow: TextOverflow.ellipsis)),
          AdminColumn('What happened', flex: 4, (e) {
            final (tag, tone) = eventKind(e['type'] as String?);
            // A Row, not a Wrap: a long text wraps beside its tag instead of dropping below it.
            return Row(children: [
              StateChip(tag, tone),
              const SizedBox(width: 8),
              Flexible(child: Text(eventText(e))),
            ]);
          }),
          AdminColumn(
              'Details', flex: 2, (e) => Text('${e['label'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis)),
          AdminColumn('Platform', width: 140, (e) => Text(platformText(e['platform'], e['appVersion']))),
        ],
      )),
    ]);
  }

  List<Widget> _summaryWidgets(Json s) {
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final total = n(s['totalUsers']);
    final daily = (s['dailyActive'] as List? ?? const []).cast<Map>();
    final platforms = (s['platforms'] as Map?) ?? const {};
    final versions = (s['versions'] as List? ?? const []);
    final features = (s['features'] as Map?) ?? const {};
    final errors = (s['errors'] as Map?) ?? const {};
    final security = (s['security'] as Map?) ?? const {};

    final platSum = platforms.values.fold<int>(0, (a, v) => a + n(v));
    String pct(String k) => '${(n(platforms[k]) / platSum * 100).round()}%';
    final topKey = _featureNames.keys
        .fold<String?>(null, (best, k) => n(features[k]) > (best == null ? 0 : n(features[best])) ? k : best);

    String tooltip(Map d) {
      final day = DateTime.tryParse('${d['day']}');
      return '${day == null ? d['day'] : DateFormat('d MMM').format(day)}: ${n(d['n'])} active';
    }

    Widget tile(double width, String label, String value, String sub) => SizedBox(
          width: width,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            eyebrowText(label),
            const SizedBox(height: 6),
            Text(value, style: ForgeType.display(fontSize: 30, color: ForgeColors.ink, height: 1.1)),
            const SizedBox(height: 4),
            Text(sub, style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
          ]),
        );

    return [
      AdminCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          eyebrowText('Daily active users · last 30 days'),
          const SizedBox(height: 12),
          StackedBarChart(
            [for (final d in daily) (n(d['n']), 0)],
            tooltips: [for (final d in daily) tooltip(d)],
            height: 140,
          ),
          const SizedBox(height: 10),
          Text(
            'Today ${n(s['activeToday'])} · this week ${n(s['active7'])} · this month ${n(s['active30'])} of $total users',
            style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft),
          ),
        ]),
      ),
      const SizedBox(height: 20),
      // Five tiles share one row when there is room (min 180 px each), else they wrap.
      LayoutBuilder(builder: (context, box) {
        final w = (box.maxWidth - 4 * 24) / 5 < 180 ? 180.0 : (box.maxWidth - 4 * 24) / 5;
        return Wrap(spacing: 24, runSpacing: 20, children: [
          tile(w, 'Active today', '${n(s['activeToday'])}', 'of $total users'),
          tile(
            w,
            'Platform',
            platSum == 0 ? '—' : '${pct('web')} web',
            '${platSum == 0 ? '—' : '${pct('android')} Android'}'
                '${versions.isEmpty ? '' : ' · latest ${(versions.first as Map)['version']}'}',
          ),
          tile(
            w,
            'Most used feature',
            topKey == null ? '—' : _featureNames[topKey]!,
            'IKEA ${n(features['ikea_tap'])} · PDF ${n(features['pdf_download'])} · Share ${n(features['share'])}'
                ' · Pro offer ${n(features['paywall_open'])} · List ${n(features['shopping_list_open'])}'
                ' · Explore ${n(features['explore_style_open'])} · 7 days',
          ),
          tile(w, 'App errors', '${n(errors['count'])}', '${plural(n(errors['users']), 'user')} affected · 7 days'),
          tile(
            w,
            'Sign-in & security',
            '${n(security['login_failed'])}',
            '${n(security['login_failed']) == 1 ? 'wrong password' : 'wrong passwords'} · '
                '${plural(n(security['password_reset_request']), 'reset')} · '
                '${plural(n(security['account_deleted']), 'account')} deleted · 7 days',
          ),
        ]);
      }),
      const SizedBox(height: 28),
    ];
  }
}
