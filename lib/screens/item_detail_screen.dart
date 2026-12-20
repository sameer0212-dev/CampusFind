import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/abuse_report.dart';
import '../models/app_user.dart';
import '../models/item_claim.dart';
import '../models/lost_found_item.dart';
import '../services/ai_matching_service.dart';
import '../services/claim_service.dart';
import '../services/item_service.dart';
import '../services/location_service.dart';
import '../theme/campus_theme_tokens.dart';
import '../theme/theme_decorations.dart';
import '../widgets/claim_review_widgets.dart';
import '../widgets/item_badges.dart';
import '../widgets/item_image_view.dart';
import '../widgets/item_location_widgets.dart';
import '../widgets/report_abuse_dialog.dart';
import 'report_item_screen.dart';

/// Displays full details, ownership claims, and review actions for a [LostFoundItem].
class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({
    super.key,
    required this.item,
    required this.currentUser,
    this.itemService,
    this.claimService,
    this.aiMatchingService,
    this.locationService,
  });

  final LostFoundItem item;
  final AppUser currentUser;
  final ItemService? itemService;
  final ClaimService? claimService;
  final AiMatchingService? aiMatchingService;
  final LocationService? locationService;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late LostFoundItem _item;
  bool _didModifyItem = false;

  bool get _isPoster => _item.postedByUid == widget.currentUser.uid;

  Future<void> _reportItemAbuse() async {
    final submitted = await showReportAbuseDialog(
      context,
      currentUser: widget.currentUser,
      targetType: AbuseReport.targetItem,
      targetId: _item.id,
      targetTitle: _item.title,
    );
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report submitted. Campus moderators will review it.'),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _item = widget.item;
  }

  @override
  void didUpdateWidget(covariant ItemDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id || oldWidget.item != widget.item) {
      _item = widget.item;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_didModifyItem);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: Navigator.of(context).canPop()
              ? IconButton(
                  onPressed: () =>
                      Navigator.of(context).pop(_didModifyItem),
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_rounded),
                )
              : null,
          title: Text(
            _item.isLost ? 'Lost Item' : 'Found Item',
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
          actions: <Widget>[
            if (!_isPoster)
              PopupMenuButton<String>(
                tooltip: 'Item options',
                onSelected: (value) {
                  if (value == 'report') {
                    _reportItemAbuse();
                  }
                },
                itemBuilder: (context) => const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'report',
                    child: ListTile(
                      leading: Icon(Icons.flag_outlined),
                      title: Text('Report Abuse'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: ThemedBackdrop(
          intensity: 0.75,
          child: SafeArea(
            child: ItemDetailPanel(
              item: _item,
              currentUser: widget.currentUser,
              itemService: widget.itemService,
              claimService: widget.claimService,
              aiMatchingService: widget.aiMatchingService,
              locationService: widget.locationService,
              embedded: false,
              onItemModified: (updated) {
                setState(() {
                  _item = updated;
                  _didModifyItem = true;
                });
              },
              onItemClosedAfterChange: () {
                Navigator.of(context).pop(true);
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable item detail panel used both inside [ItemDetailScreen] and as the
/// desktop right-hand master-detail panel in `StudentHomeScreen`.
class ItemDetailPanel extends StatefulWidget {
  const ItemDetailPanel({
    super.key,
    required this.item,
    required this.currentUser,
    this.itemService,
    this.claimService,
    this.aiMatchingService,
    this.locationService,
    this.embedded = false,
    this.onItemModified,
    this.onItemClosedAfterChange,
  });

  final LostFoundItem item;
  final AppUser currentUser;
  final ItemService? itemService;
  final ClaimService? claimService;
  final AiMatchingService? aiMatchingService;
  final LocationService? locationService;
  final bool embedded;
  final ValueChanged<LostFoundItem>? onItemModified;
  final VoidCallback? onItemClosedAfterChange;

  @override
  State<ItemDetailPanel> createState() => _ItemDetailPanelState();
}

class _ItemDetailPanelState extends State<ItemDetailPanel> {
  late LostFoundItem _item;
  bool _isMutating = false;
  bool _isFindingMatches = false;
  bool _hasSearchedMatches = false;
  String? _matchesError;
  List<AiItemMatch> _aiMatches = const <AiItemMatch>[];
  String? _privateQuestion;
  String? _privateAnswer;

  ClaimService? _resolvedClaimService;
  ItemService? _resolvedItemService;
  AiMatchingService? _resolvedAiService;
  late Stream<List<ItemClaim>> _claimsStream;

  ItemService get _itemService =>
      _resolvedItemService ??= widget.itemService ?? ItemService();
  AiMatchingService get _aiService =>
      _resolvedAiService ??= widget.aiMatchingService ?? AiMatchingService();

  bool get _isPoster => _item.postedByUid == widget.currentUser.uid;
  bool get _isStaff => widget.currentUser.role.isStaff;
  bool get _canManage => _isPoster || _isStaff;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _initClaimStream();
    _loadPrivateVerificationForManager();
  }

  Future<void> _loadPrivateVerificationForManager() async {
    if (!_canManage || !_item.hasVerificationQuestion) return;
    if (widget.itemService == null && Firebase.apps.isEmpty) return;

    final itemId = _item.id;
    try {
      final q = await _itemService.getVerificationQuestion(itemId);
      final a = await _itemService.getVerificationAnswer(itemId);
      if (!mounted || _item.id != itemId) return;
      setState(() {
        _privateQuestion = q;
        _privateAnswer = a;
      });
    } catch (_) {
      // Non-fatal: private metadata stays hidden on error.
    }
  }

  @override
  void didUpdateWidget(covariant ItemDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final switchedItem = oldWidget.item.id != widget.item.id;
    if (switchedItem || oldWidget.item != widget.item) {
      _item = widget.item;
    }
    if (switchedItem) {
      _isMutating = false;
      _isFindingMatches = false;
      _hasSearchedMatches = false;
      _matchesError = null;
      _aiMatches = const <AiItemMatch>[];
      _privateQuestion = null;
      _privateAnswer = null;
    }
    if (oldWidget.itemService != widget.itemService) {
      _resolvedItemService = widget.itemService;
    }
    if (oldWidget.aiMatchingService != widget.aiMatchingService) {
      _resolvedAiService = widget.aiMatchingService;
    }
    if (oldWidget.claimService != widget.claimService ||
        switchedItem ||
        oldWidget.currentUser.uid != widget.currentUser.uid ||
        oldWidget.currentUser.role != widget.currentUser.role) {
      _initClaimStream();
      if (switchedItem) {
        _loadPrivateVerificationForManager();
      }
    }
  }

  void _initClaimStream() {
    if (widget.claimService != null) {
      _resolvedClaimService = widget.claimService;
    } else if (Firebase.apps.isNotEmpty) {
      _resolvedClaimService = ClaimService();
    } else {
      _resolvedClaimService = null;
    }

    final service = _resolvedClaimService;
    if (service == null) {
      _claimsStream = Stream<List<ItemClaim>>.value(const <ItemClaim>[]);
      return;
    }

    if (_canManage) {
      _claimsStream = _isStaff
          ? service.streamClaimsForItem(_item.id)
          : service.streamClaimsForItem(
              _item.id,
              posterUid: widget.currentUser.uid,
            );
    } else {
      _claimsStream = service
          .streamMyClaims(widget.currentUser.uid)
          .map(
            (claims) =>
                claims.where((claim) => claim.itemId == _item.id).toList(),
          );
    }
  }

  Future<void> _copyEmail() async {
    final email = _item.postedByEmail.trim();
    if (email.isEmpty) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: email));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied $email')),
    );
  }

  Future<void> _findAiMatches() async {
    if (_isFindingMatches) {
      return;
    }

    debugPrint('AI_TRACE: _findMatches started for item=${_item.id}');
    setState(() {
      _isFindingMatches = true;
      _matchesError = null;
    });

    try {
      final candidates = await _itemService
          .fetchMatchCandidates(targetItem: _item)
          .timeout(const Duration(seconds: 12));
      debugPrint('AI_TRACE: fetchMatchCandidates returned ${candidates.length}');

      final matches = await _aiService.findPotentialMatches(
        targetItem: _item,
        candidates: candidates,
      );
      debugPrint('AI_TRACE: findPotentialMatches returned ${matches.length}');

      if (!mounted) {
        return;
      }

      setState(() {
        _aiMatches = matches;
        _hasSearchedMatches = true;
        _isFindingMatches = false;
      });
    } catch (e, st) {
      debugPrint('AI_TRACE: _findMatches caught error=$e\n$st');
      if (!mounted) {
        return;
      }
      final message = e is AiServiceException
          ? e.message
          : 'AI service unavailable right now. Please try again.';
      setState(() {
        _isFindingMatches = false;
        _matchesError = message;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  void _openMatchedItem(LostFoundItem matchedItem) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ItemDetailScreen(
          item: matchedItem,
          currentUser: widget.currentUser,
          itemService: widget.itemService,
          claimService: widget.claimService,
          aiMatchingService: widget.aiMatchingService,
        ),
      ),
    );
  }

  Future<void> _markAsResolved() async {
    if (_isMutating || _item.isResolved) {
      return;
    }

    setState(() => _isMutating = true);
    try {
      await _itemService.updateItemStatus(
        _item.id,
        LostFoundItem.statusResolved,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _item = _item.copyWith(status: LostFoundItem.statusResolved);
        _isMutating = false;
      });
      widget.onItemModified?.call(_item);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item marked as resolved.')),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to update status. Please try again.'),
        ),
      );
    }
  }

  Future<void> _openEditItem() async {
    if (_isMutating || !_canManage || _item.isArchived) return;

    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ReportItemScreen(
          currentUser: widget.currentUser,
          itemService: _resolvedItemService,
          existingItem: _item,
          initialVerificationQuestion: _privateQuestion,
          initialVerificationAnswer: _privateAnswer,
        ),
      ),
    );
    if (updated == true && mounted) {
      widget.onItemModified?.call(_item);
      widget.onItemClosedAfterChange?.call();
    }
  }

  Future<void> _reportItemAbuse() async {
    final submitted = await showReportAbuseDialog(
      context,
      currentUser: widget.currentUser,
      targetType: AbuseReport.targetItem,
      targetId: _item.id,
      targetTitle: _item.title,
    );
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report submitted. Campus moderators will review it.'),
        ),
      );
    }
  }

  Future<void> _reportClaimAbuse(ItemClaim claim) async {
    final submitted = await showReportAbuseDialog(
      context,
      currentUser: widget.currentUser,
      targetType: AbuseReport.targetClaim,
      targetId: claim.id,
      targetTitle: 'Claim on ${_item.title}',
    );
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Claim report submitted for moderator review.'),
        ),
      );
    }
  }

  Future<void> _withdrawClaim(ItemClaim claim) async {
    final service = _resolvedClaimService;
    if (service == null || _isMutating || !claim.isPending) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Withdraw Claim?'),
        content: const Text(
          'Withdraw your pending claim? You will not be able to submit another claim for this same item.',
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

    setState(() => _isMutating = true);
    try {
      await service.withdrawClaim(
        claimId: claim.id,
        claimantUid: widget.currentUser.uid,
      );
      if (!mounted) return;
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Claim withdrawn.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMutating = false);
      final message = e is ClaimOperationException
          ? e.message
          : 'Could not withdraw your claim. Please try again.';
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
        const SnackBar(content: Text('Physical handover confirmed!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMutating = false);
      final message = e is ClaimOperationException
          ? e.message
          : 'Could not confirm handover. Please check the code and try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _confirmAndDelete() async {
    if (_isMutating) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Post?'),
        content: const Text(
          'This will permanently remove the report from CampusFind. This action cannot be undone.',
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
      await _itemService.deleteItem(_item.id);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post deleted.')),
      );
      widget.onItemClosedAfterChange?.call();
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to delete post. Please try again.'),
        ),
      );
    }
  }

  Future<void> _handleClaimReview(
    ItemClaim claim, {
    required bool isApprove,
    required int pendingCount,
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
      final decision = isApprove
          ? ItemClaim.statusApproved
          : ItemClaim.statusRejected;
      await service.reviewClaim(
        claimId: claim.id,
        itemId: _item.id,
        decision: decision,
        reviewerNote: result.reviewerNote,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        if (isApprove) {
          _item = _item.copyWith(status: LostFoundItem.statusResolved);
        } else if (pendingCount <= 1 && !_item.isResolved) {
          _item = _item.copyWith(status: LostFoundItem.statusOpen);
        }
        _isMutating = false;
      });
      if (isApprove || (pendingCount <= 1 && !_item.isResolved)) {
        widget.onItemModified?.call(_item);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isApprove
                ? 'Handoff approved and item marked as resolved.'
                : 'Claim rejected.',
          ),
        ),
      );
    } catch (e, st) {
      debugPrint('AI_TRACE: _findMatches caught error=$e\n$st');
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

  Future<void> _showClaimRequestSheet() async {
    final service = _resolvedClaimService ?? ClaimService();
    String? question;
    if (_item.hasVerificationQuestion &&
        (widget.itemService != null || Firebase.apps.isNotEmpty)) {
      try {
        question = await _itemService.getVerificationQuestion(_item.id);
      } catch (_) {
        question = null;
      }
    }
    if (!mounted) return;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _ClaimSubmissionSheet(
        item: _item,
        currentUser: widget.currentUser,
        claimService: service,
        onCopyEmail: _copyEmail,
        verificationQuestion: question,
      ),
    );

    if (submitted == true && mounted) {
      if (_item.isOpen) {
        setState(() {
          _item = _item.copyWith(status: LostFoundItem.statusClaimed);
        });
        widget.onItemModified?.call(_item);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Claim request submitted for review.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = CampusThemeTokens.of(context);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Image centerpiece with subtle overlay badges
        Stack(
          children: <Widget>[
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(tokens.cardRadius + 4),
                border: Border.all(color: tokens.subtleBorder),
                boxShadow: tokens.elevatedShadow,
              ),
              child: (_item.isFound || _item.isPhotoSensitive) && !_canManage
                  ? StreamBuilder<List<ItemClaim>>(
                      stream: _claimsStream,
                      builder: (context, snapshot) {
                        final hasApproved =
                            (snapshot.data ?? const <ItemClaim>[])
                                .any((c) => c.isApproved);
                        return ItemImageView(
                          imageUrl: _item.imageUrl,
                          category: _item.category,
                          height: widget.embedded ? 240 : 290,
                          width: double.infinity,
                          borderRadius:
                              BorderRadius.circular(tokens.cardRadius + 3),
                          blurSensitive: !hasApproved,
                          blurLabel: _item.isPhotoSensitive
                              ? 'Sensitive Info Hidden'
                              : 'Hidden Until Verified',
                        );
                      },
                    )
                  : ItemImageView(
                      imageUrl: _item.imageUrl,
                      category: _item.category,
                      height: widget.embedded ? 240 : 290,
                      width: double.infinity,
                      borderRadius:
                          BorderRadius.circular(tokens.cardRadius + 3),
                      blurSensitive: false,
                    ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  ItemTypeBadge(type: _item.type),
                  ItemStatusBadge(status: _item.status),
                  if (_item.isPriority) const PriorityBadge(),
                  if (_item.posterPoints >= 50) const HelperBadge(),
                ],
              ),
            ),
            if (widget.embedded && !_isPoster)
              Positioned(
                top: 10,
                right: 10,
                child: Material(
                  color: colorScheme.surface.withValues(alpha: 0.88),
                  shape: const CircleBorder(),
                  child: IconButton(
                    onPressed: _reportItemAbuse,
                    tooltip: 'Report Abuse',
                    icon: const Icon(Icons.flag_outlined, size: 19),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Chip(
              avatar: Icon(
                iconForItemCategory(_item.category),
                size: 16,
                color: colorScheme.primary,
              ),
              label: Text(_item.category),
              visualDensity: VisualDensity.compact,
            ),
            if (widget.embedded)
              Text(
                'Posted ${formatRelativeTimestamp(_item.createdAt)}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          _item.title,
          style: (widget.embedded
                  ? theme.textTheme.titleLarge
                  : theme.textTheme.headlineSmall)
              ?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(tokens.cardRadius),
            border: Border.all(color: tokens.subtleBorder),
          ),
          child: Column(
            children: <Widget>[
              _DetailRow(
                icon: Icons.location_on_outlined,
                label: 'Campus Location',
                value: _item.campusLocation,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, color: tokens.subtleBorder),
              ),
              _DetailRow(
                icon: Icons.event_rounded,
                label: _item.isLost ? 'Date Lost' : 'Date Found',
                value: formatDateTime(_item.incidentDate),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, color: tokens.subtleBorder),
              ),
              _DetailRow(
                icon: Icons.schedule_rounded,
                label: 'Posted',
                value: formatRelativeTimestamp(_item.createdAt),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_item.location != null && _item.location!.isValid) ...<Widget>[
          ItemLocationPreviewCard(
            location: _item.location!,
            itemTitle: _item.title,
            locationService: widget.locationService,
          ),
          const SizedBox(height: 16),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(tokens.cardRadius),
            border: Border.all(color: tokens.subtleBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Description',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _item.description,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(tokens.cardRadius),
            border: Border.all(color: tokens.subtleBorder),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: tokens.brandGradient,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  _item.postedByName.isNotEmpty
                      ? _item.postedByName[0].toUpperCase()
                      : 'A',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _item.postedByName.isNotEmpty
                          ? _item.postedByName
                          : 'Air University Student',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _item.postedByEmail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _copyEmail,
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Copy Contact'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _AiMatchesSection(
          targetItem: _item,
          isSearching: _isFindingMatches,
          hasSearched: _hasSearchedMatches,
          errorMessage: _matchesError,
          matches: _aiMatches,
          onFindMatches: _findAiMatches,
          onOpenItem: _openMatchedItem,
        ),
        const SizedBox(height: 20),
        if (_canManage) ...<Widget>[
          if (_privateQuestion != null) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(tokens.cardRadius),
                border: Border.all(color: tokens.subtleBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Private Verification Question',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _privateQuestion!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_privateAnswer != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Expected answer (private): $_privateAnswer',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              if (_canManage && !_item.isArchived)
                OutlinedButton.icon(
                  onPressed: _isMutating ? null : _openEditItem,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit Post'),
                ),
              if (!_item.isResolved &&
                  !_item.isArchived &&
                  _item.activeClaimCount == 0)
                FilledButton.icon(
                  onPressed: _isMutating ? null : _markAsResolved,
                  icon: _isMutating
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: const Text('Mark as Resolved'),
                ),
              if (_isStaff || _item.canOwnerDelete)
                OutlinedButton.icon(
                  onPressed: _isMutating ? null : _confirmAndDelete,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colorScheme.error,
                    side: BorderSide(color: colorScheme.error),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete Post'),
                ),
            ],
          ),
          const SizedBox(height: 22),
          _IncomingClaimsSection(
            claimsStream: _claimsStream,
            isBusy: _isMutating,
            expectedVerificationAnswer: _privateAnswer,
            onApprove: (claim, pendingCount) => _handleClaimReview(
              claim,
              isApprove: true,
              pendingCount: pendingCount,
            ),
            onReject: (claim, pendingCount) => _handleClaimReview(
              claim,
              isApprove: false,
              pendingCount: pendingCount,
            ),
            onConfirmHandover: _confirmHandover,
            onReportAbuse: _reportClaimAbuse,
          ),
        ] else
          _StudentClaimSection(
            item: _item,
            claimsStream: _claimsStream,
            claimService: _resolvedClaimService,
            onOpenClaimSheet: _showClaimRequestSheet,
            onWithdrawClaim: _withdrawClaim,
          ),
      ],
    );

    if (widget.embedded) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        child: content,
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: content,
        ),
      ),
    );
  }
}

class _StudentClaimSection extends StatelessWidget {
  const _StudentClaimSection({
    required this.item,
    required this.claimsStream,
    required this.claimService,
    required this.onOpenClaimSheet,
    required this.onWithdrawClaim,
  });

  final LostFoundItem item;
  final Stream<List<ItemClaim>> claimsStream;
  final ClaimService? claimService;
  final VoidCallback onOpenClaimSheet;
  final ValueChanged<ItemClaim> onWithdrawClaim;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<ItemClaim>>(
      stream: claimsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            elevation: 0,
            color: colorScheme.errorContainer.withValues(alpha: 0.3),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text('Could not load your claim status.'),
            ),
          );
        }

        final myClaims = snapshot.data ?? const <ItemClaim>[];
        final ItemClaim? latestClaim = myClaims.isNotEmpty
            ? myClaims.first
            : null;
        // One claim per student per item: rejected/withdrawn claims cannot be
        // resubmitted using a different document ID.
        final bool canSubmitClaim =
            latestClaim == null && (item.isOpen || item.isClaimed);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (latestClaim != null) ...<Widget>[
              _ExistingClaimStatusCard(
                claim: latestClaim,
                claimService: claimService,
                onWithdraw: latestClaim.isPending
                    ? () => onWithdrawClaim(latestClaim)
                    : null,
              ),
              if (canSubmitClaim) const SizedBox(height: 14),
            ],
            if (canSubmitClaim)
              FilledButton.icon(
                onPressed: onOpenClaimSheet,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                icon: Icon(
                  item.isFound
                      ? Icons.handshake_outlined
                      : Icons.volunteer_activism_outlined,
                ),
                label: Text(
                  item.isFound ? 'Claim / Contact Finder' : 'I Found This',
                ),
              )
            else if (latestClaim == null &&
                (item.isResolved || item.isArchived))
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.verified_outlined,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.isArchived
                            ? 'This item report has been archived.'
                            : 'This item has already been resolved and returned.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ExistingClaimStatusCard extends StatefulWidget {
  const _ExistingClaimStatusCard({
    required this.claim,
    this.claimService,
    this.onWithdraw,
  });

  final ItemClaim claim;
  final ClaimService? claimService;
  final VoidCallback? onWithdraw;

  @override
  State<_ExistingClaimStatusCard> createState() =>
      _ExistingClaimStatusCardState();
}

class _ExistingClaimStatusCardState extends State<_ExistingClaimStatusCard> {
  String? _handoverCode;

  @override
  void initState() {
    super.initState();
    _loadHandoverCode();
  }

  @override
  void didUpdateWidget(covariant _ExistingClaimStatusCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.claim.id != widget.claim.id ||
        oldWidget.claim.status != widget.claim.status) {
      _loadHandoverCode();
    }
  }

  Future<void> _loadHandoverCode() async {
    final service = widget.claimService;
    if (service == null ||
        !widget.claim.isApproved ||
        widget.claim.handoverConfirmed) {
      return;
    }
    final code = await service.getHandoverCode(widget.claim.id);
    if (!mounted) return;
    setState(() => _handoverCode = code);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final claim = widget.claim;

    return Card(
      elevation: 0,
      color: colorScheme.primaryContainer.withValues(alpha: 0.24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: colorScheme.secondary.withValues(alpha: 0.22),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Your Claim Status',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ClaimStatusBadge(status: claim.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Submitted Proof',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(claim.verificationDetails, style: theme.textTheme.bodyMedium),
            if (claim.verificationAnswer != null &&
                claim.verificationAnswer!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                'Verification Answer: ${claim.verificationAnswer!}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (claim.contactNote != null &&
                claim.contactNote!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                'Handoff Note: ${claim.contactNote!}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (claim.reviewerNote != null &&
                claim.reviewerNote!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Reviewer Note',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      claim.reviewerNote!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (claim.isPending && widget.onWithdraw != null) ...<Widget>[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: widget.onWithdraw,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colorScheme.error,
                    side: BorderSide(color: colorScheme.error),
                  ),
                  icon: const Icon(Icons.undo_rounded, size: 16),
                  label: const Text('Withdraw Claim'),
                ),
              ),
            ],
            if (claim.isApproved) ...<Widget>[
              const SizedBox(height: 12),
              if (claim.handoverConfirmed)
                Text(
                  'Physical handover confirmed. Thank you for using CampusFind!',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: CampusThemeTokens.of(context).resolvedFg,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else ...<Widget>[
                Text(
                  'Your claim was approved. Coordinate pickup at Air University using the poster email above.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: CampusThemeTokens.of(context).resolvedFg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_handoverCode != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: CampusThemeTokens.of(context)
                            .resolvedFg
                            .withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      children: <Widget>[
                        Text(
                          'Handover Verification Code',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: CampusThemeTokens.of(context).resolvedFg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          _handoverCode!,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                            letterSpacing: 3,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Share this code with the poster ONLY when receiving the item in person.',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
            if (claim.isRejected) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                'This claim was rejected. Duplicate claims cannot be resubmitted for the same item.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                ),
              ),
            ],
            if (claim.isWithdrawn) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                'You withdrew this claim. Contact campus staff if you need assistance.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _IncomingClaimsSection extends StatelessWidget {
  const _IncomingClaimsSection({
    required this.claimsStream,
    required this.isBusy,
    this.expectedVerificationAnswer,
    required this.onApprove,
    required this.onReject,
    required this.onConfirmHandover,
    required this.onReportAbuse,
  });

  final Stream<List<ItemClaim>> claimsStream;
  final bool isBusy;
  final String? expectedVerificationAnswer;
  final void Function(ItemClaim claim, int pendingCount) onApprove;
  final void Function(ItemClaim claim, int pendingCount) onReject;
  final ValueChanged<ItemClaim> onConfirmHandover;
  final ValueChanged<ItemClaim> onReportAbuse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<ItemClaim>>(
      stream: claimsStream,
      builder: (context, snapshot) {
        final claims = snapshot.data ?? const <ItemClaim>[];
        final pendingCount = claims.where((c) => c.isPending).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  'Incoming Claims',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${claims.length}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (snapshot.hasError)
              Card(
                elevation: 0,
                color: colorScheme.errorContainer.withValues(alpha: 0.3),
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('Could not load claims for this item.'),
                ),
              )
            else if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (claims.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Text(
                  'No ownership or handover claims submitted yet.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              ...claims.map(
                (claim) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ClaimReviewCard(
                    claim: claim,
                    isBusy: isBusy,
                    expectedVerificationAnswer: expectedVerificationAnswer,
                    onApprove: claim.isPending
                        ? () => onApprove(claim, pendingCount)
                        : null,
                    onReject: claim.isPending
                        ? () => onReject(claim, pendingCount)
                        : null,
                    onConfirmHandover:
                        claim.isApproved && !claim.handoverConfirmed
                        ? () => onConfirmHandover(claim)
                        : null,
                    onReportAbuse: () => onReportAbuse(claim),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ClaimSubmissionSheet extends StatefulWidget {
  const _ClaimSubmissionSheet({
    required this.item,
    required this.currentUser,
    required this.claimService,
    required this.onCopyEmail,
    this.verificationQuestion,
  });

  final LostFoundItem item;
  final AppUser currentUser;
  final ClaimService claimService;
  final VoidCallback onCopyEmail;
  final String? verificationQuestion;

  @override
  State<_ClaimSubmissionSheet> createState() => _ClaimSubmissionSheetState();
}

class _ClaimSubmissionSheetState extends State<_ClaimSubmissionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _verificationController = TextEditingController();
  final _verificationAnswerController = TextEditingController();
  final _contactNoteController = TextEditingController();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _verificationController.dispose();
    _verificationAnswerController.dispose();
    _contactNoteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final claim = ItemClaim(
      id: '',
      itemId: widget.item.id,
      itemTitle: widget.item.title,
      itemType: widget.item.type,
      posterUid: widget.item.postedByUid,
      claimantUid: widget.currentUser.uid,
      claimantName: widget.currentUser.displayName.isNotEmpty
          ? widget.currentUser.displayName
          : widget.currentUser.email.split('@').first,
      claimantEmail: widget.currentUser.email,
      verificationDetails: _verificationController.text.trim(),
      verificationAnswer: _verificationAnswerController.text.trim().isEmpty
          ? null
          : _verificationAnswerController.text.trim(),
      contactNote: _contactNoteController.text.trim().isEmpty
          ? null
          : _contactNoteController.text.trim(),
      status: ItemClaim.statusPending,
    );

    try {
      await widget.claimService.submitClaim(claim);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (e, st) {
      debugPrint('AI_TRACE: _findMatches caught error=$e\n$st');
      if (!mounted) {
        return;
      }
      final friendly = (e is DuplicateClaimException)
          ? e.message
          : (e is ClaimOperationException)
          ? e.message
          : 'Could not submit your claim right now. Please try again.';
      setState(() {
        _isSubmitting = false;
        _errorMessage = friendly;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bool isFound = widget.item.isFound;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              isFound
                  ? 'Claim / Handover Request'
                  : 'Found Item Handover Request',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isFound
                  ? 'Provide private ownership proof so the finder or campus staff can verify your claim before handoff.'
                  : 'Share where and when you found this item plus identifying details so the owner can confirm handoff.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.item.postedByName.isNotEmpty
                              ? widget.item.postedByName
                              : 'Air University Student',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          widget.item.postedByEmail,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.onCopyEmail,
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copy'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (widget.verificationQuestion != null &&
                widget.verificationQuestion!.isNotEmpty) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 16,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Owner Verification Question',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.verificationQuestion!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _verificationAnswerController,
                      maxLength: 300,
                      decoration: const InputDecoration(
                        labelText: 'Your Answer',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) {
                          return 'Please answer the verification question.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _verificationController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Verification Proof',
                hintText: isFound
                    ? 'Unique marks, contents, serial/student ID details...'
                    : 'Where/when you found it and distinguishing features...',
                border: const OutlineInputBorder(),
              ),
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) {
                  return 'Please provide verification details.';
                }
                if (trimmed.length < 10) {
                  return 'Please provide at least 10 characters of verification details.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _contactNoteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Campus Handoff / Contact Note (Optional)',
                hintText:
                    'e.g. Meet at C-Block Entrance or Central Library, WhatsApp 03xx-xxxxxxx',
                border: OutlineInputBorder(),
              ),
            ),
            if (_errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _isSubmitting
                    ? 'Submitting...'
                    : (isFound
                          ? 'Submit Claim Request'
                          : 'Submit Handover Request'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: <Widget>[
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 10),
        Text(
          '$label:',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}

class _AiMatchesSection extends StatelessWidget {
  const _AiMatchesSection({
    required this.targetItem,
    required this.isSearching,
    required this.hasSearched,
    required this.errorMessage,
    required this.matches,
    required this.onFindMatches,
    required this.onOpenItem,
  });

  final LostFoundItem targetItem;
  final bool isSearching;
  final bool hasSearched;
  final String? errorMessage;
  final List<AiItemMatch> matches;
  final VoidCallback onFindMatches;
  final ValueChanged<LostFoundItem> onOpenItem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = CampusThemeTokens.of(context);
    final oppositeLabel = targetItem.isLost ? 'found' : 'lost';

    final aiArtwork = tokens.assets.effectiveAiPanelArtwork;

    return Container(
      decoration: BoxDecoration(
        gradient: tokens.aiSurfaceGradient,
        borderRadius: BorderRadius.circular(tokens.cardRadius + 2),
        border: Border.all(color: tokens.aiBorderColor, width: 1.3),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: tokens.accentGlow,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          if (aiArtwork != null)
            Positioned.fill(
              child: IgnorePointer(
                child: Image.asset(
                  aiArtwork,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          if (aiArtwork != null)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        colorScheme.surfaceContainerLow.withValues(
                          alpha: (tokens.assets.aiOverlayOpacity + 0.08).clamp(
                            0.0,
                            0.98,
                          ),
                        ),
                        colorScheme.surfaceContainerLow.withValues(
                          alpha: tokens.assets.aiOverlayOpacity.clamp(
                            0.0,
                            0.95,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: tokens.brandGradient,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    size: 19,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'AI Smart Matches',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Powered by Gemini AI',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: tokens.aiAccentColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: isSearching ? null : onFindMatches,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  icon: isSearching
                      ? SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.manage_search_rounded, size: 18),
                  label: Text(
                    isSearching
                        ? 'Matching...'
                        : (hasSearched ? 'Refresh Matches' : 'Find AI Matches'),
                  ),
                ),
              ],
            ),
            if (isSearching) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tokens.subtleBorder),
                ),
                child: Row(
                  children: <Widget>[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Scanning $oppositeLabel reports with Gemini AI...',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (!hasSearched && errorMessage == null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                'Scan $oppositeLabel reports for possible matches using Gemini AI.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
            if (errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ] else if (!isSearching && hasSearched && matches.isEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tokens.subtleBorder),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.search_off_rounded,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No likely $oppositeLabel matches found right now.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (matches.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              ...matches.map((match) {
                final matchedItem = match.item;
                final badgeColor = _confidenceColor(
                  match.confidenceScore,
                  tokens,
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: colorScheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: matchedItem == null
                          ? null
                          : () => onOpenItem(matchedItem),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: tokens.subtleBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: badgeColor.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    '${match.confidenceScore}% match',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: badgeColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (matchedItem != null)
                                  ItemStatusBadge(status: matchedItem.status),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: (match.confidenceScore / 100).clamp(
                                  0.0,
                                  1.0,
                                ),
                                minHeight: 6,
                                backgroundColor:
                                    colorScheme.surfaceContainerHighest,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  badgeColor,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              matchedItem?.title ?? 'Item ${match.itemId}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (matchedItem != null) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(
                                '${matchedItem.category} • ${matchedItem.campusLocation}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              match.reason,
                              style: theme.textTheme.bodySmall,
                            ),
                            if (matchedItem != null) ...<Widget>[
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: <Widget>[
                                  Text(
                                    'View details',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 15,
                                    color: colorScheme.primary,
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
        ],
      ),
    );
  }

  static Color _confidenceColor(int score, CampusThemeTokens tokens) {
    if (score >= 75) {
      return tokens.confidenceHigh;
    }
    if (score >= 45) {
      return tokens.confidenceMedium;
    }
    return tokens.confidenceLow;
  }
}
