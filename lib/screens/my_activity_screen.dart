import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/item_claim.dart';
import '../models/lost_found_item.dart';
import '../services/claim_service.dart';
import '../services/item_service.dart';
import '../theme/campus_theme_tokens.dart';
import '../theme/theme_decorations.dart';
import '../widgets/item_badges.dart';
import '../widgets/item_image_view.dart';
import 'item_detail_screen.dart';

/// Shows a student's own Lost & Found posts (with claim counts) and submitted claims.
class MyActivityScreen extends StatefulWidget {
  const MyActivityScreen({
    super.key,
    required this.currentUser,
    this.itemService,
    this.claimService,
  });

  final AppUser currentUser;
  final ItemService? itemService;
  final ClaimService? claimService;

  @override
  State<MyActivityScreen> createState() => _MyActivityScreenState();
}

class _MyActivityScreenState extends State<MyActivityScreen> {
  ItemService? _resolvedItemService;
  ClaimService? _resolvedClaimService;

  late Stream<List<LostFoundItem>> _itemsStream;
  late Stream<List<ItemClaim>> _posterClaimsStream;
  late Stream<List<ItemClaim>> _myClaimsStream;

  @override
  void initState() {
    super.initState();
    _initStreams();
  }

  @override
  void didUpdateWidget(covariant MyActivityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemService != widget.itemService ||
        oldWidget.claimService != widget.claimService ||
        oldWidget.currentUser.uid != widget.currentUser.uid) {
      _initStreams();
    }
  }

  void _initStreams() {
    if (widget.itemService != null) {
      _resolvedItemService = widget.itemService;
    } else if (Firebase.apps.isNotEmpty) {
      _resolvedItemService = ItemService();
    } else {
      _resolvedItemService = null;
    }

    if (widget.claimService != null) {
      _resolvedClaimService = widget.claimService;
    } else if (Firebase.apps.isNotEmpty) {
      _resolvedClaimService = ClaimService();
    } else {
      _resolvedClaimService = null;
    }

    _itemsStream =
        _resolvedItemService?.streamItems() ??
        Stream<List<LostFoundItem>>.value(const <LostFoundItem>[]);

    _posterClaimsStream =
        _resolvedClaimService?.streamClaimsForPoster(widget.currentUser.uid) ??
        Stream<List<ItemClaim>>.value(const <ItemClaim>[]);

    _myClaimsStream =
        _resolvedClaimService?.streamMyClaims(widget.currentUser.uid) ??
        Stream<List<ItemClaim>>.value(const <ItemClaim>[]);
  }

  Future<void> _openItemDetail(LostFoundItem item) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ItemDetailScreen(
          item: item,
          currentUser: widget.currentUser,
          itemService: _resolvedItemService,
          claimService: _resolvedClaimService,
        ),
      ),
    );
  }

  Future<void> _withdrawClaim(ItemClaim claim) async {
    final service = _resolvedClaimService;
    if (service == null || !claim.isPending) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Withdraw Claim?'),
        content: Text(
          'Withdraw your pending claim for "${claim.itemTitle}"? You will not be able to resubmit a new claim for this same item.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await service.withdrawClaim(
        claimId: claim.id,
        claimantUid: widget.currentUser.uid,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Claim withdrawn.')),
      );
    } catch (e) {
      if (!mounted) return;
      final message = e is ClaimOperationException
          ? e.message
          : 'Could not withdraw claim. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Activity'),
          bottom: const TabBar(
            tabs: <Tab>[
              Tab(
                icon: Icon(Icons.post_add_rounded),
                text: 'My Posts',
              ),
              Tab(
                icon: Icon(Icons.fact_check_outlined),
                text: 'My Claims',
              ),
            ],
          ),
        ),
        body: ThemedBackdrop(
          intensity: 0.75,
          child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: StreamBuilder<List<LostFoundItem>>(
                stream: _itemsStream,
                builder: (context, itemSnapshot) {
                  return StreamBuilder<List<ItemClaim>>(
                    stream: _posterClaimsStream,
                    builder: (context, posterClaimSnapshot) {
                      return StreamBuilder<List<ItemClaim>>(
                        stream: _myClaimsStream,
                        builder: (context, myClaimSnapshot) {
                          return TabBarView(
                            children: <Widget>[
                              _MyPostsTab(
                                currentUid: widget.currentUser.uid,
                                items:
                                    itemSnapshot.data ??
                                    const <LostFoundItem>[],
                                posterClaims:
                                    posterClaimSnapshot.data ??
                                    const <ItemClaim>[],
                                hasError: itemSnapshot.hasError,
                                isLoading:
                                    itemSnapshot.connectionState ==
                                        ConnectionState.waiting &&
                                    !itemSnapshot.hasData,
                                onTapItem: _openItemDetail,
                              ),
                              _MyClaimsTab(
                                myClaims:
                                    myClaimSnapshot.data ??
                                    const <ItemClaim>[],
                                items:
                                    itemSnapshot.data ??
                                    const <LostFoundItem>[],
                                hasError: myClaimSnapshot.hasError,
                                isLoading:
                                    myClaimSnapshot.connectionState ==
                                        ConnectionState.waiting &&
                                    !myClaimSnapshot.hasData,
                                onTapItem: _openItemDetail,
                                onWithdrawClaim: _withdrawClaim,
                              ),
                            ],
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class _MyPostsTab extends StatelessWidget {
  const _MyPostsTab({
    required this.currentUid,
    required this.items,
    required this.posterClaims,
    required this.hasError,
    required this.isLoading,
    required this.onTapItem,
  });

  final String currentUid;
  final List<LostFoundItem> items;
  final List<ItemClaim> posterClaims;
  final bool hasError;
  final bool isLoading;
  final ValueChanged<LostFoundItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (hasError) {
      return const EmptyStateView(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load your posts',
        message: 'Please try again in a moment.',
      );
    }
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final myPosts = items
        .where((item) => item.postedByUid == currentUid)
        .toList();

    if (myPosts.isEmpty) {
      return const EmptyStateView(
        icon: Icons.inventory_2_outlined,
        title: 'No posts yet',
        message:
            'Items you report as lost or found will appear here along with incoming claims.',
      );
    }

    final Map<String, List<ItemClaim>> claimsByItem = <String, List<ItemClaim>>{};
    for (final claim in posterClaims) {
      claimsByItem.putIfAbsent(claim.itemId, () => <ItemClaim>[]).add(claim);
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: myPosts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = myPosts[index];
        final itemClaims = claimsByItem[item.id] ?? const <ItemClaim>[];
        final pendingCount = itemClaims.where((c) => c.isPending).length;

        return Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: InkWell(
            onTap: () => onTapItem(item),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            ItemTypeBadge(type: item.type),
                            ItemStatusBadge(status: item.status),
                          ],
                        ),
                      ),
                      Text(
                        formatRelativeTimestamp(item.createdAt),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      ItemImageView(
                        imageUrl: item.imageUrl,
                        category: item.category,
                        width: 58,
                        height: 58,
                        borderRadius: BorderRadius.circular(12),
                        compact: true,
                        blurSensitive: item.isFound || item.isPhotoSensitive,
                        blurLabel: item.isPhotoSensitive
                            ? 'Sensitive Info Hidden'
                            : 'Hidden Until Verified',
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${item.category} • ${item.campusLocation}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.gavel_rounded,
                        size: 16,
                        color: pendingCount > 0
                            ? CampusThemeTokens.of(context).pendingFg
                            : colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _formatClaimSummary(
                          totalCount: itemClaims.length,
                          pendingCount: pendingCount,
                        ),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: pendingCount > 0
                              ? CampusThemeTokens.of(context).pendingFg
                              : colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'View details',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static String _formatClaimSummary({
    required int totalCount,
    required int pendingCount,
  }) {
    if (totalCount == 0) {
      return '0 claims';
    }
    if (pendingCount > 0) {
      return '$pendingCount pending • $totalCount total';
    }
    return totalCount == 1 ? '1 claim' : '$totalCount claims';
  }
}

class _MyClaimsTab extends StatelessWidget {
  const _MyClaimsTab({
    required this.myClaims,
    required this.items,
    required this.hasError,
    required this.isLoading,
    required this.onTapItem,
    required this.onWithdrawClaim,
  });

  final List<ItemClaim> myClaims;
  final List<LostFoundItem> items;
  final bool hasError;
  final bool isLoading;
  final ValueChanged<LostFoundItem> onTapItem;
  final ValueChanged<ItemClaim> onWithdrawClaim;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (hasError) {
      return const EmptyStateView(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load your claims',
        message: 'Please try again in a moment.',
      );
    }
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (myClaims.isEmpty) {
      return const EmptyStateView(
        icon: Icons.fact_check_outlined,
        title: 'No claims submitted yet',
        message:
            'When you submit an ownership or handover claim on an item, its live review status appears here.',
      );
    }

    final Map<String, LostFoundItem> itemsById = <String, LostFoundItem>{
      for (final item in items) item.id: item,
    };

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: myClaims.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final claim = myClaims[index];
        final linkedItem = itemsById[claim.itemId];

        return Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: InkWell(
            onTap: linkedItem != null ? () => onTapItem(linkedItem) : null,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            ItemTypeBadge(type: claim.itemType),
                            ClaimStatusBadge(status: claim.status),
                          ],
                        ),
                      ),
                      Text(
                        formatRelativeTimestamp(claim.createdAt),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    claim.itemTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    claim.verificationDetails,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (claim.contactNote != null &&
                      claim.contactNote!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      'Handoff note: ${claim.contactNote!}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (claim.reviewerNote != null &&
                      claim.reviewerNote!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer.withValues(
                          alpha: 0.45,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Reviewer Note: ${claim.reviewerNote!}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  if (claim.isPending) ...<Widget>[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => onWithdrawClaim(claim),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colorScheme.error,
                          side: BorderSide(color: colorScheme.error),
                        ),
                        icon: const Icon(Icons.undo_rounded, size: 16),
                        label: const Text('Withdraw Claim'),
                      ),
                    ),
                  ] else if (claim.isApproved) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      claim.handoverConfirmed
                          ? 'Handover confirmed!'
                          : 'Approved — tap to view your handover code for pickup.',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: CampusThemeTokens.of(context).resolvedFg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
