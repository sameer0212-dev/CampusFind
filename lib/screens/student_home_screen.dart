import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/lost_found_item.dart';
import '../services/auth_service.dart';
import '../services/claim_service.dart';
import '../services/item_service.dart';
import '../widgets/item_badges.dart';
import '../widgets/item_image_view.dart';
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= 600;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.travel_explore_rounded,
                size: 20,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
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
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (MediaQuery.sizeOf(context).width >= 860)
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
            TextButton.icon(
              onPressed: _openMyActivity,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
              maxNameWidth: MediaQuery.sizeOf(context).width >= 960 ? 120 : 88,
            ),
            const SizedBox(width: 4),
            SignOutButton(authService: widget.authService),
            const SizedBox(width: 8),
          ] else ...<Widget>[
            IconButton(
              onPressed: _openMyActivity,
              tooltip: 'My Activity',
              icon: const Icon(Icons.assignment_ind_outlined),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openReportItem,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Report Item'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (!isWide)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                    child: _CompactUserStrip(
                      user: widget.user,
                      authService: widget.authService,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SegmentedButton<String>(
                        showSelectedIcon: isWide,
                        segments: <ButtonSegment<String>>[
                          ButtonSegment<String>(
                            value: 'all',
                            label: const Text('All'),
                            icon: isWide
                                ? const Icon(Icons.dynamic_feed_rounded)
                                : null,
                          ),
                          ButtonSegment<String>(
                            value: LostFoundItem.typeLost,
                            label: const Text('Lost'),
                            icon: isWide
                                ? const Icon(Icons.search_off_rounded)
                                : null,
                          ),
                          ButtonSegment<String>(
                            value: LostFoundItem.typeFound,
                            label: const Text('Found'),
                            icon: isWide
                                ? const Icon(Icons.where_to_vote_rounded)
                                : null,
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
                          filled: true,
                          fillColor: colorScheme.surfaceContainerLowest,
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
                                avatar: const Icon(
                                  Icons.clear_all_rounded,
                                  size: 18,
                                ),
                                label: const Text('Reset'),
                                onPressed: _resetFilters,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: Builder(
                    builder: (context) {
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
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      }

                      final allItems = _loadedItems;
                      final openLostCount = allItems
                          .where((item) => item.isLost && item.isOpen)
                          .length;
                      final openFoundCount = allItems
                          .where((item) => item.isFound && item.isOpen)
                          .length;
                      final resolvedCount = allItems
                          .where((item) => item.isResolved)
                          .length;

                      final filtered = StudentHomeScreen.filterItems(
                        allItems,
                        typeFilter: _selectedType,
                        categoryFilter: _selectedCategory,
                        locationFilter: _selectedLocation,
                        openOnly: _openOnly,
                        searchQuery: _searchQuery,
                      );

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
                          actionLabel: _hasMore
                              ? 'Load More Items'
                              : 'Reset Filters',
                          onAction: _hasMore ? _loadMore : _resetFilters,
                        );
                      }

                      return RefreshIndicator(
                        onRefresh: _reloadFeed,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final crossAxisCount = constraints.maxWidth >= 760
                                ? 3
                                : (constraints.maxWidth >= 540 ? 2 : 1);

                            return CustomScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: <Widget>[
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    10,
                                    16,
                                    10,
                                  ),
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
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      16,
                                    ),
                                    sliver: SliverList.separated(
                                      itemCount: filtered.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 12),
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
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      16,
                                    ),
                                    sliver: SliverGrid.builder(
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: crossAxisCount,
                                            mainAxisSpacing: 12,
                                            crossAxisSpacing: 12,
                                            mainAxisExtent: 304,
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
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    4,
                                    16,
                                    96,
                                  ),
                                  sliver: SliverToBoxAdapter(
                                    child: Center(
                                      child: _hasMore
                                          ? OutlinedButton.icon(
                                              onPressed: _isLoadingMore
                                                  ? null
                                                  : _loadMore,
                                              icon: _isLoadingMore
                                                  ? const SizedBox(
                                                      width: 16,
                                                      height: 16,
                                                      child:
                                                          CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                          ),
                                                    )
                                                  : const Icon(
                                                      Icons
                                                          .expand_more_rounded,
                                                    ),
                                              label: Text(
                                                _isLoadingMore
                                                    ? 'Loading more...'
                                                    : 'Load More Items',
                                              ),
                                            )
                                          : Text(
                                              'All ${_loadedItems.length} loaded reports shown',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                    color: colorScheme
                                                        .onSurfaceVariant,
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
                    },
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
    final theme = Theme.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < 520;

    return Container(
      padding: EdgeInsets.all(isCompact ? 14 : 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF0B2545),
            Color(0xFF1E3A8A),
            Color(0xFF0284C7),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF0B2545).withValues(alpha: 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: Colors.white.withValues(alpha: 0.9),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$campus • Live Lost & Found Pulse',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _SummaryStatPill(
                  label: 'Open Lost',
                  count: openLostCount,
                  accent: const Color(0xFFFCA5A5),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryStatPill(
                  label: 'Open Found',
                  count: openFoundCount,
                  accent: const Color(0xFF5EEAD4),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryStatPill(
                  label: 'Resolved',
                  count: resolvedCount,
                  accent: const Color(0xFF93C5FD),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryStatPill extends StatelessWidget {
  const _SummaryStatPill({
    required this.label,
    required this.count,
    required this.accent,
  });

  final String label;
  final int count;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '$count',
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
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
    final item = widget.item;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _isHovered
                ? colorScheme.secondary.withValues(alpha: 0.6)
                : colorScheme.outlineVariant,
          ),
          boxShadow: _isHovered
              ? <BoxShadow>[
                  BoxShadow(
                    color: colorScheme.primary.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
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
                Stack(
                  children: <Widget>[
                    ItemImageView(
                      imageUrl: item.imageUrl,
                      category: item.category,
                      height: 116,
                      width: double.infinity,
                      borderRadius: BorderRadius.zero,
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: ItemTypeBadge(type: item.type),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: ItemStatusBadge(status: item.status),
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
                                alpha: 0.45,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 13,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  item.campusLocation,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.primary,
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
                              color: colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: colorScheme.outlineVariant,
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
