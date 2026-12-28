import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/lost_found_item.dart';
import '../services/auth_service.dart';
import '../services/claim_service.dart';
import '../services/item_service.dart';
import '../theme/campus_theme_tokens.dart';
import '../theme/theme_decorations.dart';
import '../widgets/item_badges.dart';
import '../widgets/item_image_view.dart';
import '../widgets/theme_switcher_button.dart';
import 'item_detail_screen.dart';
import 'my_activity_screen.dart';
import 'report_item_screen.dart';
import 'role_home_widgets.dart';

/// Home portal for verified Air University students with a live Lost & Found feed.
class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({
    super.key,
    required this.user,
    required this.authService,
    this.itemService,
    this.claimService,
  });

  final AppUser user;
  final AuthService authService;
  final ItemService? itemService;
  final ClaimService? claimService;

  /// Filters [items] client-side by tab type, category, location, status, and search text.
  static List<LostFoundItem> filterItems(
    List<LostFoundItem> items, {
    String typeFilter = 'all',
    String? categoryFilter,
    String? locationFilter,
    bool openOnly = false,
    String searchQuery = '',
    bool includeArchived = false,
  }) {
    final normalizedQuery = searchQuery.trim().toLowerCase();

    return items.where((item) {
      if (!includeArchived && item.isArchived) {
        return false;
      }
      if (typeFilter != 'all' && item.type != typeFilter) {
        return false;
      }
      if (categoryFilter != null &&
          categoryFilter.isNotEmpty &&
          item.category != categoryFilter) {
        return false;
      }
      if (locationFilter != null &&
          locationFilter.isNotEmpty &&
          item.campusLocation != locationFilter) {
        return false;
      }
      if (openOnly && item.status != LostFoundItem.statusOpen) {
        return false;
      }
      if (normalizedQuery.isNotEmpty) {
        final inTitle = item.title.toLowerCase().contains(normalizedQuery);
        final inDesc = item.description.toLowerCase().contains(normalizedQuery);
        final inLocation = item.campusLocation.toLowerCase().contains(
          normalizedQuery,
        );
        if (!inTitle && !inDesc && !inLocation) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _feedScrollController = ScrollController();

  ItemService? _resolvedItemService;
  ClaimService? _resolvedClaimService;

  final List<LostFoundItem> _loadedItems = <LostFoundItem>[];
  DocumentSnapshot<Map<String, dynamic>>? _lastDocument;
  bool _hasMore = false;
  bool _isInitialLoading = false;
  bool _isLoadingMore = false;
  String? _loadError;
  int _loadGeneration = 0;

  String _selectedType = 'all';
  String? _selectedCategory;
  String? _selectedLocation;
  bool _openOnly = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _initServices();
  }

  @override
  void didUpdateWidget(covariant StudentHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemService != widget.itemService ||
        oldWidget.claimService != widget.claimService) {
      _initServices();
    }
  }

  void _initServices() {
    if (widget.claimService != null) {
      _resolvedClaimService = widget.claimService;
    } else if (Firebase.apps.isNotEmpty) {
      _resolvedClaimService = ClaimService();
    } else {
      _resolvedClaimService = null;
    }

    if (widget.itemService != null) {
      _resolvedItemService = widget.itemService;
    } else if (Firebase.apps.isNotEmpty) {
      _resolvedItemService = ItemService();
    } else {
      // Allows widget tests without Firebase.initializeApp() to render cleanly.
      _resolvedItemService = null;
    }

    _reloadFeed();
  }

  Future<void> _reloadFeed() async {
    final service = _resolvedItemService;
    if (service == null) {
      setState(() {
        _loadedItems.clear();
        _lastDocument = null;
        _hasMore = false;
        _isInitialLoading = false;
        _isLoadingMore = false;
        _loadError = null;
      });
      return;
    }

    final gen = ++_loadGeneration;
    setState(() {
      _isInitialLoading = true;
      _isLoadingMore = false;
      _loadError = null;
      _lastDocument = null;
      _hasMore = false;
    });

    try {
      final page = await service.fetchItemsPage(
        type: _selectedType == 'all' ? null : _selectedType,
        category: _selectedCategory,
        location: _selectedLocation,
        status: _openOnly ? LostFoundItem.statusOpen : null,
        limit: ItemService.defaultPageSize,
      );
      if (!mounted || gen != _loadGeneration) return;
      setState(() {
        _loadedItems
          ..clear()
          ..addAll(_deduplicateItems(page.items));
        _lastDocument = page.lastDocument;
        _hasMore = page.hasMore;
        _isInitialLoading = false;
      });
    } catch (e) {
      _logFeedError('reload', e);
      if (!mounted || gen != _loadGeneration) return;
      setState(() {
        _isInitialLoading = false;
        _loadError = _friendlyFeedErrorMessage(e);
      });
    }
  }

  Future<void> _loadMore() async {
    final service = _resolvedItemService;
    if (service == null || _isInitialLoading || _isLoadingMore || !_hasMore) {
      return;
    }

    final gen = _loadGeneration;
    setState(() => _isLoadingMore = true);

    try {
      final page = await service.fetchItemsPage(
        type: _selectedType == 'all' ? null : _selectedType,
        category: _selectedCategory,
        location: _selectedLocation,
        status: _openOnly ? LostFoundItem.statusOpen : null,
        limit: ItemService.defaultPageSize,
        startAfter: _lastDocument,
      );
      if (!mounted || gen != _loadGeneration) return;
      final existingIds = _loadedItems.map((item) => item.id).toSet();
      final newUniqueItems = page.items
          .where((item) => !existingIds.contains(item.id))
          .toList();
      setState(() {
        _loadedItems.addAll(newUniqueItems);
        _lastDocument = page.lastDocument;
        _hasMore = page.hasMore;
        _isLoadingMore = false;
      });
    } catch (e) {
      _logFeedError('loadMore', e, hasCursor: _lastDocument != null);
      if (!mounted || gen != _loadGeneration) return;
      setState(() => _isLoadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_friendlyFeedErrorMessage(e)),
        ),
      );
    }
  }

  void _logFeedError(
    String operation,
    Object error, {
    bool hasCursor = false,
  }) {
    final filterSummary =
        'type=$_selectedType, hasCategory=${_selectedCategory != null}, '
        'hasLocation=${_selectedLocation != null}, openOnly=$_openOnly, '
        'hasCursor=$hasCursor';
    if (error is FirebaseException) {
      debugPrint(
        '[StudentHomeScreen.$operation] FirebaseException '
        'code=${error.code} message=${error.message} ($filterSummary)',
      );
    } else {
      debugPrint(
        '[StudentHomeScreen.$operation] ${error.runtimeType} ($filterSummary)',
      );
    }
  }

  String _friendlyFeedErrorMessage(Object error) {
    if (error is FirebaseException) {
      return switch (error.code) {
        'failed-precondition' =>
          'This filtered view requires a Firestore index that is not deployed yet. '
              'Try the All tab, or deploy firestore.indexes.json.',
        'permission-denied' =>
          'You do not have permission to load these campus reports.',
        'unavailable' =>
          'Network unavailable. Please check your connection and try again.',
        _ =>
          'Could not load campus reports (${error.code}). Please try again shortly.',
      };
    }
    return 'Please check your internet connection or try again shortly.';
  }

  static List<LostFoundItem> _deduplicateItems(List<LostFoundItem> source) {
    final seen = <String>{};
    final result = <LostFoundItem>[];
    for (final item in source) {
      if (seen.add(item.id)) {
        result.add(item);
      }
    }
    return result;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _feedScrollController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _selectedType != 'all' ||
      _selectedCategory != null ||
      _selectedLocation != null ||
      _openOnly ||
      _searchQuery.trim().isNotEmpty;

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedType = 'all';
      _selectedCategory = null;
      _selectedLocation = null;
      _openOnly = false;
      _searchQuery = '';
    });
    _reloadFeed();
  }

  Future<void> _openReportItem() async {
    final initialType = _selectedType == LostFoundItem.typeFound
        ? LostFoundItem.typeFound
        : LostFoundItem.typeLost;

    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ReportItemScreen(
          currentUser: widget.user,
          itemService: _resolvedItemService,
          initialType: initialType,
        ),
      ),
    );
    if (created == true && mounted) {
      _reloadFeed();
    }
  }

  Future<void> _openMyActivity() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MyActivityScreen(
          currentUser: widget.user,
          itemService: _resolvedItemService,
          claimService: _resolvedClaimService,
        ),
      ),
    );
  }

  Future<void> _openItemDetail(LostFoundItem item) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ItemDetailScreen(
          item: item,
          currentUser: widget.user,
          itemService: _resolvedItemService,
          claimService: _resolvedClaimService,
        ),
      ),
    );
    if (changed == true && mounted) {
      _reloadFeed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = CampusThemeTokens.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 600;

    final allItems = _loadedItems;
    final openLostCount = allItems
        .where((item) => item.isLost && item.isOpen)
        .length;
    final openFoundCount = allItems
        .where((item) => item.isFound && item.isOpen)
        .length;
    final resolvedCount = allItems.where((item) => item.isResolved).length;

    final filtered = StudentHomeScreen.filterItems(
      allItems,
      typeFilter: _selectedType,
      categoryFilter: _selectedCategory,
      locationFilter: _selectedLocation,
      openOnly: _openOnly,
      searchQuery: _searchQuery,
    );

    Widget buildHeaderControls({required bool compact}) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16, compact ? 10 : 16, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ThemeHeroSurface(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 14 : 20,
                vertical: compact ? 14 : 18,
              ),
              borderRadius: BorderRadius.circular(tokens.cardRadius + 2),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
              ),
              boxShadow: tokens.elevatedShadow,
              child: Row(
                children: <Widget>[
                  CampusFindLogo(size: compact ? 42 : 52),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Find what matters.',
                          style: (compact
                                  ? theme.textTheme.titleLarge
                                  : theme.textTheme.headlineSmall)
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.4,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Your campus community\'s lost and found hub.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isWide) ...<Widget>[
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _openReportItem,
                      style: FilledButton.styleFrom(
                        backgroundColor: colorScheme.primary,
                        foregroundColor: colorScheme.onPrimary,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Report Item'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              showSelectedIcon: isWide,
              segments: <ButtonSegment<String>>[
                ButtonSegment<String>(
                  value: 'all',
                  label: const Text('All'),
                  icon: isWide ? const Icon(Icons.dynamic_feed_rounded) : null,
                ),
                ButtonSegment<String>(
                  value: LostFoundItem.typeLost,
                  label: const Text('Lost'),
                  icon: isWide ? const Icon(Icons.search_off_rounded) : null,
                ),
                ButtonSegment<String>(
                  value: LostFoundItem.typeFound,
                  label: const Text('Found'),
                  icon: isWide ? const Icon(Icons.where_to_vote_rounded) : null,
                ),
              ],
              selected: <String>{_selectedType},
              onSelectionChanged: (selection) {
                setState(() {
                  _selectedType = selection.first;
                });
                _reloadFeed();
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() => _searchQuery = value);
              },
              decoration: InputDecoration(
                hintText: 'Search title, description, or location...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  FilterChip(
                    label: const Text('Open only'),
                    selected: _openOnly,
                    onSelected: (selected) {
                      setState(() => _openOnly = selected);
                      _reloadFeed();
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterDropdownChip(
                    label: _selectedCategory ?? 'All Categories',
                    isSelected: _selectedCategory != null,
                    icon: Icons.category_outlined,
                    options: LostFoundItem.categories,
                    allOptionLabel: 'All Categories',
                    onSelected: (value) {
                      setState(() => _selectedCategory = value);
                      _reloadFeed();
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterDropdownChip(
                    label: _selectedLocation ?? 'All Locations',
                    isSelected: _selectedLocation != null,
                    icon: Icons.location_on_outlined,
                    options: LostFoundItem.campusLocations,
                    allOptionLabel: 'All Locations',
                    onSelected: (value) {
                      setState(() => _selectedLocation = value);
                      _reloadFeed();
                    },
                  ),
                  if (_hasActiveFilters) ...<Widget>[
                    const SizedBox(width: 8),
                    ActionChip(
                      avatar: const Icon(Icons.clear_all_rounded, size: 18),
                      label: const Text('Reset'),
                      onPressed: _resetFilters,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget buildFeedArea() {
      if (_loadError != null) {
        return EmptyStateView(
          icon: Icons.cloud_off_rounded,
          title: 'Could not load campus feed',
          message: _loadError!,
          actionLabel: 'Retry',
          onAction: _reloadFeed,
        );
      }

      if (_isInitialLoading && _loadedItems.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }

      if (allItems.isEmpty && !_hasActiveFilters) {
        return EmptyStateView(
          icon: Icons.inventory_2_outlined,
          title: 'No campus reports yet',
          message:
              'Lost something on campus or found someone else\'s belongings? Tap Report Item to post to the feed.',
          actionLabel: 'Report Item',
          onAction: _openReportItem,
        );
      }

      if (filtered.isEmpty) {
        return EmptyStateView(
          icon: Icons.filter_list_off_rounded,
          title: 'No matching items',
          message: _hasMore
              ? 'No matches in the loaded reports yet. Load more older items or adjust your filters.'
              : 'Try adjusting your search keywords or clearing active filters.',
          actionLabel: _hasMore ? 'Load More Items' : 'Reset Filters',
          onAction: _hasMore ? _loadMore : _resetFilters,
        );
      }

      return RefreshIndicator(
        onRefresh: _reloadFeed,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth >= 1160
                ? 4
                : (constraints.maxWidth >= 760
                      ? 3
                      : (constraints.maxWidth >= 520 ? 2 : 1));

            return CustomScrollView(
              key: const PageStorageKey<String>('student_feed_scroll'),
              controller: _feedScrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: <Widget>[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: _FeedSummaryBanner(
                      openLostCount: openLostCount,
                      openFoundCount: openFoundCount,
                      resolvedCount: resolvedCount,
                      campus: widget.user.campus,
                    ),
                  ),
                ),
                if (crossAxisCount == 1)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverList.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return _LostFoundItemCard(
                          item: item,
                          onTap: () => _openItemDetail(item),
                        );
                      },
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: 322,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return _LostFoundItemCard(
                          item: item,
                          onTap: () => _openItemDetail(item),
                        );
                      },
                    ),
                  ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    isWide ? 36 : 96,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: _hasMore
                          ? OutlinedButton.icon(
                              onPressed: _isLoadingMore ? null : _loadMore,
                              icon: _isLoadingMore
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.expand_more_rounded),
                              label: Text(
                                _isLoadingMore
                                    ? 'Loading more...'
                                    : 'Load More Items',
                              ),
                            )
                          : Text(
                              'All ${_loadedItems.length} loaded reports shown',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CampusFindLogo(size: 36),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'CampusFind',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (screenWidth >= 860)
                    Text(
                      widget.user.campus,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          if (isWide) ...<Widget>[
            const ThemeSwitcherButton(),
            TextButton.icon(
              onPressed: _openMyActivity,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.assignment_ind_outlined, size: 17),
              label: const Text('My Activity'),
            ),
            const SizedBox(width: 4),
            _AppBarUserChip(
              user: widget.user,
              showName: true,
              maxNameWidth: screenWidth >= 980 ? 128 : 88,
            ),
            const SizedBox(width: 6),
            SignOutButton(authService: widget.authService),
            const SizedBox(width: 10),
          ] else ...<Widget>[
            const ThemeSwitcherButton(compact: true),
            IconButton(
              onPressed: _openMyActivity,
              tooltip: 'My Activity',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.assignment_ind_outlined, size: 20),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: RoleBadge(role: widget.user.role),
            ),
            SignOutButton(authService: widget.authService, compact: true),
            const SizedBox(width: 2),
          ],
        ],
      ),
      floatingActionButton: isWide
          ? null
          : FloatingActionButton.extended(
              onPressed: _openReportItem,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Report Item'),
            ),
      body: ThemedBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1320),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (!isWide)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: _CompactUserStrip(
                        user: widget.user,
                        authService: widget.authService,
                      ),
                    ),
                  buildHeaderControls(compact: !isWide),
                  const Divider(height: 1),
                  Expanded(child: buildFeedArea()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppBarUserChip extends StatelessWidget {
  const _AppBarUserChip({
    required this.user,
    this.showName = true,
    this.maxNameWidth = 115,
  });

  final AppUser user;
  final bool showName;
  final double maxNameWidth;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final initial = user.displayName.trim().isNotEmpty
        ? user.displayName.trim()[0].toUpperCase()
        : 'A';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CircleAvatar(
            radius: 12,
            backgroundColor: colorScheme.primaryContainer,
            backgroundImage: user.photoUrl != null && user.photoUrl!.isNotEmpty
                ? NetworkImage(user.photoUrl!)
                : null,
            child: user.photoUrl == null || user.photoUrl!.isEmpty
                ? Text(
                    initial,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  )
                : null,
          ),
          if (showName) ...<Widget>[
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxNameWidth),
              child: Text(
                user.displayName.isNotEmpty
                    ? user.displayName
                    : 'Air University Student',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          const SizedBox(width: 6),
          KarmaBadge(points: user.points, compact: true),
          const SizedBox(width: 6),
          RoleBadge(role: user.role),
        ],
      ),
    );
  }
}

class _CompactUserStrip extends StatelessWidget {
  const _CompactUserStrip({required this.user, required this.authService});

  final AppUser user;
  final AuthService authService;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: <Widget>[
        Flexible(
          child: Text(
            user.displayName.isNotEmpty
                ? user.displayName
                : 'Air University Student',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            user.email,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        KarmaBadge(
          points: user.points,
          returnedCount: user.returnedCount,
          compact: true,
        ),
      ],
    );
  }
}

class _FilterDropdownChip extends StatelessWidget {
  const _FilterDropdownChip({
    required this.label,
    required this.isSelected,
    required this.icon,
    required this.options,
    required this.allOptionLabel,
    required this.onSelected,
  });

  final String label;
  final bool isSelected;
  final IconData icon;
  final List<String> options;
  final String allOptionLabel;
  final ValueChanged<String?> onSelected;

  static const String _allToken = '__all__';

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return PopupMenuButton<String>(
      onSelected: (value) {
        onSelected(value == _allToken ? null : value);
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: _allToken,
          child: Text(allOptionLabel),
        ),
        const PopupMenuDivider(),
        ...options.map(
          (option) => PopupMenuItem<String>(
            value: option,
            child: Text(option),
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? colorScheme.secondaryContainer
              : colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? colorScheme.secondary
                : colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 16,
              color: isSelected
                  ? colorScheme.onSecondaryContainer
                  : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: isSelected
                    ? colorScheme.onSecondaryContainer
                    : colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 18,
              color: isSelected
                  ? colorScheme.onSecondaryContainer
                  : colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedSummaryBanner extends StatelessWidget {
  const _FeedSummaryBanner({
    required this.openLostCount,
    required this.openFoundCount,
    required this.resolvedCount,
    required this.campus,
  });

  final int openLostCount;
  final int openFoundCount;
  final int resolvedCount;
  final String campus;

  @override
  Widget build(BuildContext context) {
    final tokens = CampusThemeTokens.of(context);

    return Row(
      children: <Widget>[
        Expanded(
          child: _SummaryStatPill(
            label: 'Open Lost',
            count: openLostCount,
            accent: tokens.statLostAccent,
            icon: Icons.search_off_rounded,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryStatPill(
            label: 'Open Found',
            count: openFoundCount,
            accent: tokens.statFoundAccent,
            icon: Icons.where_to_vote_rounded,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryStatPill(
            label: 'Resolved',
            count: resolvedCount,
            accent: tokens.statResolvedAccent,
            icon: Icons.verified_rounded,
          ),
        ),
      ],
    );
  }
}

class _SummaryStatPill extends StatelessWidget {
  const _SummaryStatPill({
    required this.label,
    required this.count,
    required this.accent,
    required this.icon,
  });

  final String label;
  final int count;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = CampusThemeTokens.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < 480;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 12,
        vertical: isCompact ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(color: tokens.subtleBorder),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: accent.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Icon(icon, size: 14, color: accent),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '$count',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          height: 1.05,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            )
          : Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent.withValues(alpha: 0.28)),
                  ),
                  child: Icon(icon, size: 18, color: accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '$count',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          height: 1.05,
                        ),
                      ),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _LostFoundItemCard extends StatefulWidget {
  const _LostFoundItemCard({
    required this.item,
    required this.onTap,
  });

  final LostFoundItem item;
  final VoidCallback onTap;

  @override
  State<_LostFoundItemCard> createState() => _LostFoundItemCardState();
}

class _LostFoundItemCardState extends State<_LostFoundItemCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = CampusThemeTokens.of(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final item = widget.item;

    final borderColor =
        _isHovered ? tokens.cardHoverBorder : tokens.subtleBorder;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(tokens.cardRadius),
          border: Border.all(
            color: borderColor,
            width: 1.0,
          ),
          boxShadow: _isHovered
              ? tokens.elevatedShadow
              : const <BoxShadow>[],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  height: 3.5,
                  decoration: BoxDecoration(gradient: tokens.brandGradient),
                ),
                Stack(
                  children: <Widget>[
                    ItemImageView(
                      imageUrl: item.imageUrl,
                      category: item.category,
                      height: 132,
                      width: double.infinity,
                      borderRadius: BorderRadius.zero,
                      blurSensitive: item.isFound || item.isPhotoSensitive,
                      blurLabel: item.isPhotoSensitive
                          ? 'Sensitive Info Hidden'
                          : 'Hidden Until Verified',
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      right: 92,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          ItemTypeBadge(type: item.type),
                          if (item.isPriority)
                            const PriorityBadge(compact: true),
                          if (item.posterPoints >= 50)
                            const HelperBadge(compact: true),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: ItemStatusBadge(status: item.status),
                    ),
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Opacity(
                        opacity: 0.92,
                        child: CampusFindLogo(
                          size: 22,
                          tokensOverride: tokens,
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatRelativeTimestamp(item.createdAt),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      if (item.description.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 5),
                        Text(
                          item.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer.withValues(
                                alpha: 0.65,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 13,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  item.campusLocation,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerLowest,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: tokens.subtleBorder,
                              ),
                            ),
                            child: Text(
                              item.category,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
