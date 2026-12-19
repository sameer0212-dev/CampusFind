import 'package:flutter/material.dart';

import '../models/item_claim.dart';
import '../models/lost_found_item.dart';

/// Displays a high-contrast `LOST` or `FOUND` pill badge.
class ItemTypeBadge extends StatelessWidget {
  const ItemTypeBadge({super.key, required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    final bool isLost = type == LostFoundItem.typeLost;
    final Color bg = isLost ? const Color(0xFFFBE9E7) : const Color(0xFFE0F2F1);
    final Color fg = isLost ? const Color(0xFFC62828) : const Color(0xFF00695C);
    final IconData icon = isLost
        ? Icons.search_off_rounded
        : Icons.where_to_vote_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            isLost ? 'LOST' : 'FOUND',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

/// Displays the current lifecycle status (`Open`, `Claimed`, `Resolved`).
class ItemStatusBadge extends StatelessWidget {
  const ItemStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final (String label, Color bg, Color fg) = switch (status) {
      LostFoundItem.statusResolved => (
        'Resolved',
        const Color(0xFFE8F5E9),
        const Color(0xFF2E7D32),
      ),
      LostFoundItem.statusClaimed => (
        'Claimed',
        const Color(0xFFFFF8E1),
        const Color(0xFFEF6C00),
      ),
      LostFoundItem.statusArchived => (
        'Archived',
        colorScheme.surfaceContainerHigh,
        colorScheme.onSurfaceVariant,
      ),
      _ => (
        'Open',
        colorScheme.primaryContainer,
        colorScheme.onPrimaryContainer,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Displays the verification status of an [ItemClaim] (`Pending Review`, `Approved`, `Rejected`).
class ClaimStatusBadge extends StatelessWidget {
  const ClaimStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (String label, Color bg, Color fg, IconData icon) = switch (status) {
      ItemClaim.statusApproved => (
        'Approved',
        const Color(0xFFE8F5E9),
        const Color(0xFF2E7D32),
        Icons.verified_rounded,
      ),
      ItemClaim.statusRejected => (
        'Rejected',
        const Color(0xFFFFEBEE),
        const Color(0xFFC62828),
        Icons.cancel_outlined,
      ),
      ItemClaim.statusWithdrawn => (
        'Withdrawn',
        const Color(0xFFECEFF1),
        const Color(0xFF455A64),
        Icons.undo_rounded,
      ),
      _ => (
        'Pending Review',
        const Color(0xFFFFF8E1),
        const Color(0xFFEF6C00),
        Icons.hourglass_top_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Maps a [LostFoundItem.category] string to a Material icon.
IconData iconForItemCategory(String category) {
  return switch (category) {
    'Electronics' => Icons.devices_rounded,
    'ID Cards & Documents' => Icons.badge_rounded,
    'Books & Stationery' => Icons.menu_book_rounded,
    'Wallets & Bags' => Icons.work_outline_rounded,
    'Keys' => Icons.key_rounded,
    'Accessories' => Icons.watch_rounded,
    _ => Icons.inventory_2_outlined,
  };
}

/// Formats a timestamp as a concise relative string (e.g. `5m ago`).
String formatRelativeTimestamp(DateTime? dateTime, {DateTime? now}) {
  if (dateTime == null) {
    return 'Just now';
  }
  final current = now ?? DateTime.now();
  final diff = current.difference(dateTime);

  if (diff.isNegative || diff.inSeconds < 60) {
    return 'Just now';
  }
  if (diff.inMinutes < 60) {
    return '${diff.inMinutes}m ago';
  }
  if (diff.inHours < 24) {
    return '${diff.inHours}h ago';
  }
  if (diff.inDays < 7) {
    return '${diff.inDays}d ago';
  }
  return formatShortDate(dateTime);
}

/// Formats a [DateTime] as `YYYY-MM-DD`.
String formatShortDate(DateTime dateTime) {
  final local = dateTime.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}

/// Formats a [DateTime] as `YYYY-MM-DD HH:MM`.
String formatDateTime(DateTime dateTime) {
  final local = dateTime.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${formatShortDate(local)} at $hour:$minute';
}

/// Shared empty/error state widget used across feed, activity, and staff screens.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 38, color: colorScheme.primary),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              if (actionLabel != null && onAction != null) ...<Widget>[
                const SizedBox(height: 16),
                FilledButton.tonal(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
