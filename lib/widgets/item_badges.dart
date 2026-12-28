import 'package:flutter/material.dart';

import '../models/item_claim.dart';
import '../models/lost_found_item.dart';
import '../theme/campus_theme_tokens.dart';

/// Displays a high-contrast `LOST` or `FOUND` pill badge.
class ItemTypeBadge extends StatelessWidget {
  const ItemTypeBadge({super.key, required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    final tokens = CampusThemeTokens.of(context);
    final bool isLost = type == LostFoundItem.typeLost;
    final Color bg = isLost ? tokens.lostBg : tokens.foundBg;
    final Color fg = isLost ? tokens.lostFg : tokens.foundFg;
    final IconData icon = isLost
        ? Icons.search_off_rounded
        : Icons.where_to_vote_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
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

/// Displays the current lifecycle status (`Open`, `Claimed`, `Resolved`, `Archived`).
class ItemStatusBadge extends StatelessWidget {
  const ItemStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final tokens = CampusThemeTokens.of(context);
    final (String label, Color bg, Color fg) = switch (status) {
      LostFoundItem.statusResolved => (
        'Resolved',
        tokens.resolvedBg,
        tokens.resolvedFg,
      ),
      LostFoundItem.statusClaimed => (
        'Claimed',
        tokens.claimedBg,
        tokens.claimedFg,
      ),
      LostFoundItem.statusArchived => (
        'Archived',
        tokens.archivedBg,
        tokens.archivedFg,
      ),
      _ => (
        'Open',
        tokens.openBg,
        tokens.openFg,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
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

/// Displays the verification status of an [ItemClaim].
class ClaimStatusBadge extends StatelessWidget {
  const ClaimStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final tokens = CampusThemeTokens.of(context);
    final (String label, Color bg, Color fg, IconData icon) = switch (status) {
      ItemClaim.statusApproved => (
        'Approved',
        tokens.approvedBg,
        tokens.approvedFg,
        Icons.verified_rounded,
      ),
      ItemClaim.statusRejected => (
        'Rejected',
        tokens.rejectedBg,
        tokens.rejectedFg,
        Icons.cancel_outlined,
      ),
      ItemClaim.statusWithdrawn => (
        'Withdrawn',
        tokens.withdrawnBg,
        tokens.withdrawnFg,
        Icons.undo_rounded,
      ),
      _ => (
        'Pending Review',
        tokens.pendingBg,
        tokens.pendingFg,
        Icons.hourglass_top_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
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

/// Badge shown on priority Lost items posted by faculty members.
class PriorityBadge extends StatelessWidget {
  const PriorityBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: Colors.amber.shade700,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.priority_high_rounded,
            size: compact ? 11 : 13,
            color: Colors.white,
          ),
          const SizedBox(width: 3),
          Text(
            'Priority',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Badge shown on posts by trusted campus helpers (`posterPoints >= 50`).
class HelperBadge extends StatelessWidget {
  const HelperBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: Colors.teal.shade700,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.verified_rounded,
            size: compact ? 11 : 13,
            color: Colors.white,
          ),
          const SizedBox(width: 3),
          Text(
            'Trusted Helper',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact pill displaying a user's karma points (and optionally returned count).
class KarmaBadge extends StatelessWidget {
  const KarmaBadge({
    super.key,
    required this.points,
    this.returnedCount,
    this.compact = false,
  });

  final int points;
  final int? returnedCount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = returnedCount != null && !compact
        ? '$points pts · $returnedCount returned'
        : '$points pts';

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.stars_rounded,
            size: compact ? 12 : 14,
            color: colorScheme.onSecondaryContainer,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: colorScheme.onSecondaryContainer,
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Badge shown for Faculty Member accounts.
class FacultyBadge extends StatelessWidget {
  const FacultyBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: Colors.indigo.shade700,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.school_rounded,
            size: compact ? 11 : 13,
            color: Colors.white,
          ),
          const SizedBox(width: 3),
          Text(
            'Faculty',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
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
    final tokens = CampusThemeTokens.of(context);

    final emptyAsset = tokens.assets.effectiveEmptyStateAsset;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (emptyAsset != null)
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: tokens.subtleBorder,
                      width: 1.4,
                    ),
                    boxShadow: tokens.elevatedShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    emptyAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      decoration: BoxDecoration(
                        gradient: tokens.aiSurfaceGradient,
                      ),
                      child: Icon(icon, size: 42, color: colorScheme.primary),
                    ),
                  ),
                )
              else
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: tokens.aiSurfaceGradient,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: tokens.subtleBorder,
                      width: 1.2,
                    ),
                  ),
                  child: Icon(icon, size: 38, color: colorScheme.primary),
                ),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.45,
                ),
                textAlign: TextAlign.center,
              ),
              if (actionLabel != null && onAction != null) ...<Widget>[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
