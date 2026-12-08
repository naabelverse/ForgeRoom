import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_notification.dart';
import '../providers/notifications_provider.dart';
import '../services/event_log.dart';
import '../utils/notification_prefs.dart';
import '../utils/theme.dart';

/// Shared notifications bottom sheet used by the Home bell. It renders the
/// unified feed from [NotificationsProvider] — design completions (derived from
/// History) plus backend announcements (recommendations / app updates) — newest
/// first, filtered by the user's category toggles. Opening the sheet clears the
/// unread badge. Tapping a design-completion row routes to History.
void showNotificationsSheet(
  BuildContext context, {
  required VoidCallback onOpenHistory,
}) {
  final notifications = context.read<NotificationsProvider>();
  final items = notifications.feed();

  // Opening the sheet counts as seeing the items: clear the unread badge.
  notifications.markAllRead();
  EventLog.add('notifications_open');

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
    ),
    builder: (ctx) {
      final maxListHeight = MediaQuery.of(ctx).size.height * 0.5;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ForgeColors.forgeBorder,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      color: ForgeColors.forgeRust,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Notifications',
                      style: ForgeType.display(
                        color: ForgeColors.forgeBlack,
                        fontSize: 22,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (items.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(ForgeRadius.control),
                      ),
                      child: Text(
                        '${items.length}',
                        style: ForgeType.ui(
                          color: ForgeColors.forgeRust,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              if (items.isEmpty)
                _notificationsEmptyState()
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxListHeight),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _NotificationTile(
                      item: items[i],
                      onTap: () {
                        Navigator.of(ctx).pop();
                        // Only a *saved* design completion has a History
                        // destination; an unsaved one isn't there yet.
                        if (_isNavigable(items[i])) {
                          onOpenHistory();
                        }
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Calm empty state shown when there is nothing in the feed yet.
Widget _notificationsEmptyState() {
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
    decoration: BoxDecoration(
      color: ForgeColors.forgeSurface,
      borderRadius: BorderRadius.circular(ForgeRadius.card),
      border: Border.all(color: ForgeColors.forgeBorder),
    ),
    child: Column(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.check_rounded,
            color: ForgeColors.forgeRust,
            size: 22,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          "You're all caught up",
          style: ForgeType.display(
            color: ForgeColors.forgeBlack,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          "We'll ping you when a design finishes or new inspiration drops.",
          textAlign: TextAlign.center,
          style: ForgeType.ui(
            color: ForgeColors.forgeSlate,
            fontSize: 12.5,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}

/// Compact relative time for notification rows (e.g. "Just now", "3 min ago",
/// "Yesterday", or a short date for older items).
String _notifTime(DateTime dt) {
  final now = DateTime.now();
  final diff = now.difference(dt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) {
    final h = diff.inHours;
    return '$h hour${h == 1 ? '' : 's'} ago';
  }
  final d = diff.inDays;
  if (d == 1) return 'Yesterday';
  if (d < 7) return '$d days ago';
  return '${dt.day}/${dt.month}/${dt.year}';
}

IconData _categoryIcon(NotificationCategory c) {
  switch (c) {
    case NotificationCategory.designCompletion:
      return Icons.auto_awesome_rounded;
    case NotificationCategory.recommendation:
      return Icons.recommend_outlined;
    case NotificationCategory.appUpdate:
      return Icons.rocket_launch_outlined;
  }
}

String _subtitle(AppNotification n) {
  final when = _notifTime(n.createdAt);
  if (n.body.isEmpty) return when;
  return '${n.body} · $when';
}

/// A row routes to History only when it's a design completion that has been
/// saved (i.e. it carries a design id). Unsaved completions and announcements
/// are non-navigational: no routing, no chevron.
bool _isNavigable(AppNotification n) =>
    n.category == NotificationCategory.designCompletion && n.payload != null;

/// A single notification row from the unified feed.
class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});
  final AppNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ForgeColors.forgeSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                ),
                alignment: Alignment.center,
                child: Icon(
                  _categoryIcon(item.category),
                  color: ForgeColors.forgeRust,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ForgeType.ui(
                        color: ForgeColors.forgeBlack,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitle(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ForgeType.ui(
                        color: ForgeColors.forgeSlate,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_isNavigable(item))
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 12,
                  color: ForgeColors.forgeSlate.withValues(alpha: 0.5),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
