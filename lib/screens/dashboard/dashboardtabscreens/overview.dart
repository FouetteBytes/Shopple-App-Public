import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/dashboard/overview_task_container.dart';
import 'package:shopple/widgets/dashboard/task_progress_card.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:shopple/services/shopping_lists/shopping_list_cache.dart';
import 'package:shopple/models/shopping_lists/shopping_list_model.dart';
import 'package:shopple/models/shopping_lists/shopping_list_item_model.dart';
import 'package:shopple/models/product_model.dart';
import 'package:shopple/services/shopping_lists/shopping_list_service.dart';
import 'package:shopple/services/product/enhanced_product_service.dart';
import 'package:shopple/services/budget/realtime_budget_service.dart';
import 'package:shopple/widgets/common/liquid_glass.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:shopple/widgets/budget/budget_settings_sheet.dart';
import 'package:shopple/screens/dashboard/timeline.dart';

class DashboardOverview extends StatefulWidget {
  const DashboardOverview({super.key});

  @override
  State<DashboardOverview> createState() => _DashboardOverviewState();
}

class _DashboardOverviewState extends State<DashboardOverview> {
  /// Cache of prefetched list items so cards render instantly on swipe.
  final Map<String, List<ShoppingListItem>> _prefetchedItems = {};
  /// Cache of resolved products so avatars don't re-fetch on every rebuild.
  final Map<String, Product> _productCache = {};
  Set<String> _prefetchedListIds = {};
  /// Track item counts to avoid re-fetching when nothing changed.
  final Map<String, int> _lastKnownItemCounts = {};

  void _prefetchAllCardImages(List<ShoppingList> activeLists) {
    final listIds = activeLists.take(5).map((l) => l.id).toSet();

    // Determine which lists are new OR have changed item counts.
    final toFetch = <String>{};
    for (final list in activeLists.take(5)) {
      final prevCount = _lastKnownItemCounts[list.id];
      final curCount = list.totalItems;
      if (!_prefetchedListIds.contains(list.id) || prevCount != curCount) {
        toFetch.add(list.id);
      }
      _lastKnownItemCounts[list.id] = curCount;
    }
    if (toFetch.isEmpty) return;
    _prefetchedListIds = _prefetchedListIds.union(listIds);

    for (final list in activeLists.take(5)) {
      if (!toFetch.contains(list.id)) continue;
      ShoppingListService.getListItems(list.id).then((items) {
        if (!mounted) return;
        _prefetchedItems[list.id] = items;
        // Prefetch product images for these items
        final productIds = items
            .where((i) => i.productId != null)
            .map((i) => i.productId!)
            .toSet()
            // Skip IDs we already have cached
            .where((id) => !_productCache.containsKey(id))
            .toList();
        if (productIds.isEmpty) {
          // Still trigger a rebuild so cards see the cached items
          if (mounted) setState(() {});
          return;
        }
        EnhancedProductService.getProductsByIds(productIds).then((products) {
          if (!mounted) return;
          _productCache.addAll(products);
          for (final p in products.values) {
            if (p.imageUrl.isNotEmpty) {
              precacheImage(CachedNetworkImageProvider(p.imageUrl), context);
            }
          }
          setState(() {});
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<ShoppingList>>(
      valueListenable: ShoppingListCache.instance.listenable,
      builder: (context, lists, _) {
        // Filter to active lists for progress cards
        final activeLists =
            lists.where((l) => l.status == ListStatus.active).toList();

        // Eagerly prefetch product images for all cards (not just the front one)
        _prefetchAllCardImages(activeLists);

        // Build swipeable cards from real shopping lists
        final List<Widget> cards;
        if (activeLists.isEmpty) {
          cards = [
            TaskProgressCard(
              cardTitle: 'No Active Lists',
              rating: '0/0',
              progressFigure: '0',
              percentageGap: 0,
            ),
          ];
        } else {
          cards =
              activeLists.take(5).map((list) {
                final total = list.totalItems;
                final completed = list.completedItems;
                final progress =
                    total > 0 ? ((completed / total) * 100).round() : 0;
                return _ListProgressCard(
                  key: ValueKey(list.id),
                  list: list,
                  total: total,
                  completed: completed,
                  progress: progress,
                  cachedItems: _prefetchedItems[list.id],
                  productCache: _productCache,
                );
              }).toList();
        }

        // Compute aggregate stats
        final totalLists = activeLists.length;
        final totalCompleted = lists.fold<int>(
          0,
          (sum, l) => sum + l.completedItems,
        );


        // Remaining budget across all active lists (fallback when realtime not ready)
        // NOTE: Use budgetLimit sum only; for spent, prefer realtime data.
        // estimatedTotal is pre-purchase estimates and can diverge from actual
        // completed-item spending tracked by the Budget page.
        final totalBudgetLimit = activeLists.fold<double>(
          0, (sum, l) => sum + l.budgetLimit,
        );

        return Column(
          children: [
            // adjust content hight
            const SizedBox(height: 30),
            
            SizedBox(
              height: 160,
              child: CardSwiper(
                cardsCount: cards.length,
                numberOfCardsDisplayed: cards.length.clamp(1, 3),
                backCardOffset: const Offset(0, -25),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                cardBuilder: (
                  context,
                  index,
                  horizontalThresholdPercentage,
                  verticalThresholdPercentage,
                ) {
                  return cards[index];
                },
              ),
            ),
            AppSpaces.verticalSpace20,
            Column(
              children: [
                OverviewTaskContainer(
                  cardTitle: "Shopping Lists",
                  numberOfItems: "$totalLists",
                  imageUrl: "assets/orange_pencil.png",
                  backgroundColor: HexColor.fromHex("EFA17D"),
                  onTap: () {
                    // Navigate to Shopping Lists tab (index 1)
                    Get.offAll(() => const Timeline(initialTab: 1));
                  },
                ),
                OverviewTaskContainer(
                  cardTitle: "Items Purchased",
                  numberOfItems: "$totalCompleted",
                  imageUrl: "assets/green_pencil.png",
                  backgroundColor: HexColor.fromHex("7FBC69"),
                  onTap: () {
                    // Navigate to Shopping Lists tab to view completed items
                    Get.offAll(() => const Timeline(initialTab: 1));
                  },
                ),
                ValueListenableBuilder<RealtimeBudgetState>(
                  valueListenable:
                      RealtimeBudgetService.instance.stateNotifier,
                  builder: (context, state, _) {
                    final realtime = state.data;
                    final hasRealtime =
                        state.isReady && realtime != null &&
                        realtime.totalBudget > 0;
                    // Always use realtime data for consistency with the Budget
                    // page. Only fall back to 'N/A' when realtime is not ready.
                    final display = hasRealtime
                        ? 'Rs.${realtime.remaining.toStringAsFixed(0)}'
                        : (totalBudgetLimit > 0 ? 'Loading...' : 'N/A');
                    final overBudget = hasRealtime
                        ? realtime.remaining < 0
                        : false;
                    return OverviewTaskContainer(
                      cardTitle: "Budget Remaining",
                      numberOfItems: display,
                      imageUrl: "assets/cone.png",
                      backgroundColor: overBudget
                          ? HexColor.fromHex("FF6B6B")
                          : HexColor.fromHex("64B5F6"),
                      onTap: () {
                        BudgetSettingsSheet.show(context);
                      },
                    );
                  },
                ),
                AppSpaces.verticalSpace20,
                // Budget Summary Card
                _buildBudgetSummaryCard(),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildBudgetSummaryCard() {
    return StreamBuilder<RealtimeSpendingData>(
      stream: RealtimeBudgetService.instance.budgetStream,
      builder: (context, snapshot) {
        final data = snapshot.data ?? RealtimeSpendingData.empty;
        if (data.totalBudget <= 0) return const SizedBox.shrink();
        final pct = (data.utilization * 100).clamp(0, 200).toInt();
        final color = pct > 100
            ? Colors.red
            : pct > 80
                ? Colors.orange
                : AppColors.primaryGreen;
        return LiquidGlass(
          borderRadius: 16,
          padding: const EdgeInsets.all(20),
          gradientColors: [
            color.withValues(alpha: 0.1),
            color.withValues(alpha: 0.03),
          ],
          borderColor: color.withValues(alpha: 0.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.account_balance_wallet, color: color, size: 20),
                  const SizedBox(width: 8),
                  Text('Budget Overview',
                      style: GoogleFonts.lato(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: data.utilization.clamp(0.0, 1.0),
                  backgroundColor: Colors.grey[800],
                  valueColor: AlwaysStoppedAnimation(color),
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Spent',
                          style: GoogleFonts.lato(
                              color: Colors.grey[400], fontSize: 12)),
                      Text('Rs ${data.totalSpent.toStringAsFixed(0)}',
                          style: GoogleFonts.lato(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Budget',
                          style: GoogleFonts.lato(
                              color: Colors.grey[400], fontSize: 12)),
                      Text('Rs ${data.totalBudget.toStringAsFixed(0)}',
                          style: GoogleFonts.lato(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text('$pct% used · Rs ${data.remaining.toStringAsFixed(0)} remaining',
                  style: GoogleFonts.lato(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
        );
      },
    );
  }
}

/// Wraps TaskProgressCard with pre-resolved item data from parent cache.
class _ListProgressCard extends StatelessWidget {
  final ShoppingList list;
  final int total;
  final int completed;
  final int progress;
  /// Pre-fetched items from the parent state's cache (null = still loading).
  final List<ShoppingListItem>? cachedItems;
  /// Shared product cache from the parent state.
  final Map<String, Product> productCache;

  const _ListProgressCard({
    super.key,
    required this.list,
    required this.total,
    required this.completed,
    required this.progress,
    this.cachedItems,
    required this.productCache,
  });

  @override
  Widget build(BuildContext context) {
    return TaskProgressCard(
      cardTitle: list.name,
      rating: '$completed/$total',
      progressFigure: '$progress',
      percentageGap: progress,
      items: cachedItems,
      productCache: productCache,
    );
  }
}