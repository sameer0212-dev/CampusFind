import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../models/abuse_report.dart';
import '../models/app_user.dart';
import '../models/item_claim.dart';
import '../models/lost_found_item.dart';
import '../services/abuse_report_service.dart';
import '../services/auth_service.dart';
import '../services/claim_service.dart';
import '../services/item_service.dart';
import '../services/user_service.dart';
import '../theme/campus_theme_tokens.dart';
import '../theme/theme_decorations.dart';
import '../widgets/claim_review_widgets.dart';
import '../widgets/item_badges.dart';
import '../widgets/report_abuse_dialog.dart';
import '../widgets/theme_switcher_button.dart';
import 'item_detail_screen.dart';
import 'role_home_widgets.dart';
import 'student_home_screen.dart';

/// Role-aware moderation & governance dashboard for `moderator` and `admin` users.
class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({
    super.key,
    required this.user,
    required this.authService,
    this.itemService,
    this.claimService,
    this.userService,
    this.abuseReportService,
  });

  final AppUser user;
  final AuthService authService;
  final ItemService? itemService;
  final ClaimService? claimService;
  final UserService? userService;
  final AbuseReportService? abuseReportService;

  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  ItemService? _resolvedItemService;
  ClaimService? _resolvedClaimService;
  UserService? _resolvedUserService;
  AbuseReportService? _resolvedAbuseReportService;

  late Stream<List<LostFoundItem>> _itemsStream;
  late Stream<List<ItemClaim>> _claimsStream;
  late Stream<List<AppUser>> _usersStream;
  late Stream<List<AbuseReport>> _reportsStream;

  bool _isMutating = false;

  bool get _isAdmin => widget.user.role == UserRole.admin;

  @override
  void initState() {
    super.initState();
    _initServices();
  }

  @override
  void didUpdateWidget(covariant StaffDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemService != widget.itemService ||
        oldWidget.claimService != widget.claimService ||
        oldWidget.userService != widget.userService ||
        oldWidget.abuseReportService != widget.abuseReportService ||
        oldWidget.user.role != widget.user.role) {
      _initServices();
    }
  }

  void _initServices() {
    final hasFirebase = Firebase.apps.isNotEmpty;

    _resolvedItemService =
        widget.itemService ?? (hasFirebase ? ItemService() : null);
    _resolvedClaimService =
        widget.claimService ?? (hasFirebase ? ClaimService() : null);
    _resolvedUserService =
        widget.userService ?? (hasFirebase ? UserService() : null);
    _resolvedAbuseReportService =
        widget.abuseReportService ?? (hasFirebase ? AbuseReportService() : null);

    _itemsStream =
        _resolvedItemService?.streamItems() ??
        Stream<List<LostFoundItem>>.value(const <LostFoundItem>[]);
    _claimsStream =
        _resolvedClaimService?.streamAllClaims() ??
        Stream<List<ItemClaim>>.value(const <ItemClaim>[]);
    _reportsStream =
        _resolvedAbuseReportService?.streamAllReports() ??
        Stream<List<AbuseReport>>.value(const <AbuseReport>[]);
    _usersStream = (_isAdmin && _resolvedUserService != null)
        ? _resolvedUserService!.streamAllUsers()
        : Stream<List<AppUser>>.value(const <AppUser>[]);
  }

  void _openCampusFeed() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => StudentHomeScreen(
          user: widget.user,
          authService: widget.authService,
          itemService: _resolvedItemService,
          claimService: _resolvedClaimService,
        ),
      ),
    );
  }

  Future<void> _inspectItem(LostFoundItem item) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ItemDetailScreen(
          item: item,
          currentUser: widget.user,
          itemService: _resolvedItemService,
          claimService: _resolvedClaimService,
        ),
      ),
    );
  }

  Future<void> _reviewClaim(
    ItemClaim claim, {
    required bool isApprove,
  }) async {
    final service = _resolvedClaimService;
    if (service == null || _isMutating) {
      return;
    }

    final result = await showClaimReviewDialog(
      context,
      isApprove: isApprove,
      claimantName: claim.claimantName.isNotEmpty
          ? claim.claimantName
          : claim.claimantEmail,
    );

    if (result == null || !result.confirmed || !mounted) {
      return;
    }

    setState(() => _isMutating = true);
    try {
      await service.reviewClaim(
        claimId: claim.id,
        itemId: claim.itemId,
        decision: isApprove
            ? ItemClaim.statusApproved
            : ItemClaim.statusRejected,
        reviewerNote: result.reviewerNote,
      );
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isApprove
                ? 'Handoff approved and item marked as resolved.'
                : 'Claim rejected.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      final message = e is ClaimOperationException
          ? e.message
          : 'Failed to review claim. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _archiveStaleItems() async {
    final service = _resolvedItemService;
    if (service == null || _isMutating) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Archive Old Items?'),
        content: const Text(
          'Archive all item reports older than 90 days that have no unresolved claims? Historical records will be preserved and hidden from the active campus feed.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Archive Now'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isMutating = true);
    try {
      final count = await service.archiveStaleItems(olderThanDays: 90);
      if (!mounted) return;
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'No eligible items older than 90 days to archive.'
                : 'Archived $count old item report(s).',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not archive old items. Please try again.'),
        ),
      );
    }
  }

  Future<void> _reviewAbuseReport(AbuseReport report, String newStatus) async {
    final service = _resolvedAbuseReportService;
    if (service == null || _isMutating) return;

    setState(() => _isMutating = true);
    try {
      await service.reviewReport(
        reportId: report.id,
        reviewerUid: widget.user.uid,
        status: newStatus,
      );
      if (!mounted) return;
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Report marked as $newStatus.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMutating = false);
      final message = e is AbuseReportException
          ? e.message
          : 'Could not update report status.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _confirmHandover(ItemClaim claim) async {
    final service = _resolvedClaimService;
    if (service == null || _isMutating) return;

    final code = await showHandoverCodeDialog(
      context,
      claimantName: claim.claimantName.isNotEmpty
          ? claim.claimantName
          : claim.claimantEmail,
    );
    if (code == null || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await service.confirmHandover(claimId: claim.id, enteredCode: code);
      if (!mounted) return;
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Physical handover confirmed.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMutating = false);
      final message = e is ClaimOperationException
          ? e.message
          : 'Could not confirm handover.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _markItemResolved(LostFoundItem item) async {
    final service = _resolvedItemService;
    if (service == null || _isMutating || item.isResolved) {
      return;
    }

    setState(() => _isMutating = true);
    try {
      await service.updateItemStatus(item.id, LostFoundItem.statusResolved);
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${item.title}" marked as resolved.')),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to resolve item: $e')),
      );
    }
  }

  Future<void> _deleteItem(LostFoundItem item) async {
    final service = _resolvedItemService;
    if (service == null || _isMutating) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Item Post?'),
        content: Text(
          'Permanently remove "${item.title}" from CampusFind? This cannot be undone.',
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isMutating = true);
    try {
      await service.deleteItem(item.id);
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted "${item.title}".')),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete item: $e')),
      );
    }
  }

  Future<void> _updateUserRole(AppUser targetUser, UserRole newRole) async {
    final service = _resolvedUserService;
    if (service == null || _isMutating || targetUser.role == newRole) {
      return;
    }

    setState(() => _isMutating = true);
    try {
      await service.updateUserRole(uid: targetUser.uid, role: newRole);
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Updated ${targetUser.displayName.isNotEmpty ? targetUser.displayName : targetUser.email} to ${newRole.label}.',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update role: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    final tabCount = _isAdmin ? 4 : 3;

    return DefaultTabController(
      key: ValueKey<int>(tabCount),
      length: tabCount,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isAdmin ? 'CampusFind Admin' : 'CampusFind Moderator'),
          actions: <Widget>[
            const ThemeSwitcherButton(),
            if (isWide) ...<Widget>[
              TextButton.icon(
                onPressed: _openCampusFeed,
                icon: const Icon(Icons.dynamic_feed_rounded, size: 18),
                label: const Text('Campus Feed'),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: RoleBadge(role: widget.user.role),
              ),
              SignOutButton(authService: widget.authService),
              const SizedBox(width: 12),
            ] else ...<Widget>[
              IconButton(
                onPressed: _openCampusFeed,
                tooltip: 'Campus Feed',
                icon: const Icon(Icons.dynamic_feed_rounded),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: RoleBadge(role: widget.user.role),
              ),
              SignOutButton(authService: widget.authService, compact: true),
              const SizedBox(width: 4),
            ],
          ],
        ),
        body: ThemedBackdrop(
          intensity: 0.7,
          child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: StreamBuilder<List<LostFoundItem>>(
                stream: _itemsStream,
                builder: (context, itemSnapshot) {
                  final items = itemSnapshot.data ?? const <LostFoundItem>[];
                  return StreamBuilder<List<ItemClaim>>(
                    stream: _claimsStream,
                    builder: (context, claimSnapshot) {
                      return StreamBuilder<List<AbuseReport>>(
                        stream: _reportsStream,
                        builder: (context, reportSnapshot) {
                          final claims =
                              claimSnapshot.data ?? const <ItemClaim>[];
                          final reports =
                              reportSnapshot.data ?? const <AbuseReport>[];
                          final openCount = items.where((i) => i.isOpen).length;
                          final pendingClaims = claims
                              .where((c) => c.isPending)
                              .toList();
                          final openReportsCount = reports
                              .where((r) => r.isActionable)
                              .length;
                          final resolvedCount = items
                              .where((i) => i.isResolved)
                              .length;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  8,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    _StaffRoleBanner(user: widget.user),
                                    const SizedBox(height: 12),
                                    _MetricsRow(
                                      openItemsCount: openCount,
                                      pendingClaimsCount: pendingClaims.length,
                                      resolvedItemsCount: resolvedCount,
                                    ),
                                  ],
                                ),
                              ),
                              TabBar(
                                isScrollable: !isWide,
                                tabs: <Tab>[
                                  Tab(
                                    icon: const Icon(Icons.gavel_rounded),
                                    text:
                                        'Claims (${pendingClaims.length})',
                                  ),
                                  Tab(
                                    icon: const Icon(
                                      Icons.inventory_2_outlined,
                                    ),
                                    text: 'Items (${items.length})',
                                  ),
                                  Tab(
                                    icon: const Icon(Icons.flag_outlined),
                                    text: 'Reports ($openReportsCount)',
                                  ),
                                  if (_isAdmin)
                                    const Tab(
                                      icon: Icon(Icons.manage_accounts_rounded),
                                      text: 'Users & Roles',
                                    ),
                                ],
                              ),
                              const Divider(height: 1),
                              Expanded(
                                child: TabBarView(
                                  children: <Widget>[
                                    _PendingClaimsTab(
                                      pendingClaims: pendingClaims,
                                      items: items,
                                      hasError: claimSnapshot.hasError,
                                      isLoading:
                                          claimSnapshot.connectionState ==
                                              ConnectionState.waiting &&
                                          !claimSnapshot.hasData,
                                      isBusy: _isMutating,
                                      onInspectItem: _inspectItem,
                                      onApprove: (claim) =>
                                          _reviewClaim(claim, isApprove: true),
                                      onReject: (claim) =>
                                          _reviewClaim(claim, isApprove: false),
                                      onConfirmHandover: _confirmHandover,
                                    ),
                                    _AllItemsTab(
                                      items: items,
                                      hasError: itemSnapshot.hasError,
                                      isLoading:
                                          itemSnapshot.connectionState ==
                                              ConnectionState.waiting &&
                                          !itemSnapshot.hasData,
                                      isBusy: _isMutating,
                                      onInspectItem: _inspectItem,
                                      onMarkResolved: _markItemResolved,
                                      onDeleteItem: _deleteItem,
                                      onArchiveStale: _archiveStaleItems,
                                    ),
                                    _AbuseReportsTab(
                                      reports: reports,
                                      hasError: reportSnapshot.hasError,
                                      isLoading:
                                          reportSnapshot.connectionState ==
                                              ConnectionState.waiting &&
                                          !reportSnapshot.hasData,
                                      isBusy: _isMutating,
                                      onUpdateStatus: _reviewAbuseReport,
                                    ),
                                    if (_isAdmin)
                                      _UsersAndRolesTab(
                                        currentUid: widget.user.uid,
                                        usersStream: _usersStream,
                                        isBusy: _isMutating,
                                        onRoleChanged: _updateUserRole,
                                      ),
                                  ],
                                ),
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

class _StaffRoleBanner extends StatelessWidget {
  const _StaffRoleBanner({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isAdmin = user.role == UserRole.admin;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: isAdmin
          ? colorScheme.errorContainer.withValues(alpha: 0.35)
          : colorScheme.tertiaryContainer.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            Icon(
              isAdmin
                  ? Icons.admin_panel_settings_rounded
                  : Icons.shield_rounded,
              color: colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isAdmin
                        ? 'Administrator Privileges Active'
                        : 'Moderator Privileges Active',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${user.displayName.isNotEmpty ? user.displayName : user.email} • ${user.campus}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            KarmaBadge(
              points: user.points,
              returnedCount: user.returnedCount,
              compact: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricsRow extends StatelessWidget {
  const _MetricsRow({
    required this.openItemsCount,
    required this.pendingClaimsCount,
    required this.resolvedItemsCount,
  });

  final int openItemsCount;
  final int pendingClaimsCount;
  final int resolvedItemsCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _MetricCard(
            label: 'Open Items',
            count: openItemsCount,
            icon: Icons.campaign_outlined,
            tint: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MetricCard(
            label: 'Pending Claims',
            count: pendingClaimsCount,
            icon: Icons.hourglass_top_rounded,
            tint: CampusThemeTokens.of(context).pendingFg,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MetricCard(
            label: 'Resolved Items',
            count: resolvedItemsCount,
            icon: Icons.verified_rounded,
            tint: CampusThemeTokens.of(context).resolvedFg,
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.tint,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 16, color: tint),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$count',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: tint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingClaimsTab extends StatelessWidget {
  const _PendingClaimsTab({
    required this.pendingClaims,
    required this.items,
    required this.hasError,
    required this.isLoading,
    required this.isBusy,
    required this.onInspectItem,
    required this.onApprove,
    required this.onReject,
    required this.onConfirmHandover,
  });

  final List<ItemClaim> pendingClaims;
  final List<LostFoundItem> items;
  final bool hasError;
  final bool isLoading;
  final bool isBusy;
  final ValueChanged<LostFoundItem> onInspectItem;
  final ValueChanged<ItemClaim> onApprove;
  final ValueChanged<ItemClaim> onReject;
  final ValueChanged<ItemClaim> onConfirmHandover;

  @override
  Widget build(BuildContext context) {
    if (hasError) {
      return const EmptyStateView(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load claims queue',
        message: 'Check your connection or Firestore rules.',
      );
    }
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (pendingClaims.isEmpty) {
      return const EmptyStateView(
        icon: Icons.task_alt_rounded,
        title: 'No pending claims',
        message: 'All ownership and handover claims have been reviewed.',
      );
    }

    final Map<String, LostFoundItem> itemsById = <String, LostFoundItem>{
      for (final item in items) item.id: item,
    };

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: pendingClaims.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final claim = pendingClaims[index];
        final linkedItem = itemsById[claim.itemId];

        return ClaimReviewCard(
          claim: claim,
          showItemHeader: true,
          isBusy: isBusy,
          onInspectItem: linkedItem != null
              ? () => onInspectItem(linkedItem)
              : null,
          onApprove: () => onApprove(claim),
          onReject: () => onReject(claim),
          onConfirmHandover: () => onConfirmHandover(claim),
        );
      },
    );
  }
}

class _AllItemsTab extends StatelessWidget {
  const _AllItemsTab({
    required this.items,
    required this.hasError,
    required this.isLoading,
    required this.isBusy,
    required this.onInspectItem,
    required this.onMarkResolved,
    required this.onDeleteItem,
    required this.onArchiveStale,
  });

  final List<LostFoundItem> items;
  final bool hasError;
  final bool isLoading;
  final bool isBusy;
  final ValueChanged<LostFoundItem> onInspectItem;
  final ValueChanged<LostFoundItem> onMarkResolved;
  final ValueChanged<LostFoundItem> onDeleteItem;
  final VoidCallback onArchiveStale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (hasError) {
      return const EmptyStateView(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load campus items',
        message: 'Please try again in a moment.',
      );
    }
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (items.isEmpty) {
      return const EmptyStateView(
        icon: Icons.inventory_2_outlined,
        title: 'No campus items posted',
        message: 'Lost and found reports from students will appear here.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: isBusy ? null : onArchiveStale,
              icon: const Icon(Icons.archive_outlined, size: 17),
              label: const Text('Archive Old (90d+)'),
            ),
          );
        }
        final item = items[index - 1];

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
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
                Text(
                  item.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.category} • ${item.campusLocation} • Posted by ${item.postedByName.isNotEmpty ? item.postedByName : item.postedByEmail}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: () => onInspectItem(item),
                      icon: const Icon(Icons.visibility_outlined, size: 17),
                      label: const Text('Inspect'),
                    ),
                    if (!item.isResolved)
                      FilledButton.tonalIcon(
                        onPressed: isBusy ? null : () => onMarkResolved(item),
                        icon: const Icon(Icons.check_circle_outline, size: 17),
                        label: const Text('Mark Resolved'),
                      ),
                    OutlinedButton.icon(
                      onPressed: isBusy ? null : () => onDeleteItem(item),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        side: BorderSide(color: colorScheme.error),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 17),
                      label: const Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AbuseReportsTab extends StatelessWidget {
  const _AbuseReportsTab({
    required this.reports,
    required this.hasError,
    required this.isLoading,
    required this.isBusy,
    required this.onUpdateStatus,
  });

  final List<AbuseReport> reports;
  final bool hasError;
  final bool isLoading;
  final bool isBusy;
  final void Function(AbuseReport report, String status) onUpdateStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (hasError) {
      return const EmptyStateView(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load abuse reports',
        message: 'Check your connection or staff permissions.',
      );
    }
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (reports.isEmpty) {
      return const EmptyStateView(
        icon: Icons.shield_outlined,
        title: 'No abuse reports',
        message: 'Submitted reports for fake listings or suspicious claims will appear here.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: reports.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final report = reports[index];
        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Chip(
                      label: Text(
                        report.targetType.toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AbuseReport.labelForReason(report.reason),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      report.status.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: report.isActionable
                            ? CampusThemeTokens.of(context).pendingFg
                            : CampusThemeTokens.of(context).resolvedFg,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Target: ${report.targetTitle} (${report.targetId})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(report.details, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 6),
                Text(
                  'Reported by ${report.reporterEmail} • ${formatRelativeTimestamp(report.createdAt)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                if (report.isActionable) ...<Widget>[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.tonalIcon(
                        onPressed: isBusy
                            ? null
                            : () => onUpdateStatus(
                                report,
                                AbuseReport.statusResolved,
                              ),
                        icon: const Icon(Icons.check_circle_outline, size: 17),
                        label: const Text('Mark Resolved'),
                      ),
                      OutlinedButton.icon(
                        onPressed: isBusy
                            ? null
                            : () => onUpdateStatus(
                                report,
                                AbuseReport.statusDismissed,
                              ),
                        icon: const Icon(Icons.close_rounded, size: 17),
                        label: const Text('Dismiss'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UsersAndRolesTab extends StatelessWidget {
  const _UsersAndRolesTab({
    required this.currentUid,
    required this.usersStream,
    required this.isBusy,
    required this.onRoleChanged,
  });

  final String currentUid;
  final Stream<List<AppUser>> usersStream;
  final bool isBusy;
  final void Function(AppUser targetUser, UserRole newRole) onRoleChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<AppUser>>(
      stream: usersStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const EmptyStateView(
            icon: Icons.cloud_off_rounded,
            title: 'Could not load campus users',
            message: 'Admin privileges are required to view all user roles.',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final users = snapshot.data ?? const <AppUser>[];
        if (users.isEmpty) {
          return const EmptyStateView(
            icon: Icons.people_outline_rounded,
            title: 'No campus users found',
            message: 'Verified @students.au.edu.pk profiles will appear here.',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: users.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final target = users[index];
            final isSelf = target.uid == currentUid;

            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      backgroundColor: colorScheme.primaryContainer,
                      child: Text(
                        target.displayName.isNotEmpty
                            ? target.displayName[0].toUpperCase()
                            : 'A',
                        style: TextStyle(
                          color: colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  target.displayName.isNotEmpty
                                      ? target.displayName
                                      : 'Air University User',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isSelf) ...<Widget>[
                                const SizedBox(width: 6),
                                Text(
                                  '(You)',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            target.email,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isSelf)
                      RoleBadge(role: target.role)
                    else
                      DropdownButton<UserRole>(
                        key: Key('role_dropdown_${target.uid}'),
                        value: target.role,
                        underline: const SizedBox.shrink(),
                        borderRadius: BorderRadius.circular(12),
                        onChanged: isBusy
                            ? null
                            : (newRole) {
                                if (newRole != null &&
                                    newRole != target.role) {
                                  onRoleChanged(target, newRole);
                                }
                              },
                        items: UserRole.values
                            .map(
                              (role) => DropdownMenuItem<UserRole>(
                                value: role,
                                child: Text(role.label),
                              ),
                            )
                            .toList(),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
