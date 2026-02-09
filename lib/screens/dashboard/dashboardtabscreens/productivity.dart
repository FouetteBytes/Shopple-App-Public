import 'package:flutter/material.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/controllers/budget_analytics_controller.dart';
import 'package:shopple/models/budget/budget_analytics_model.dart';
import 'package:shopple/services/budget/realtime_budget_service.dart';
import 'package:shopple/services/budget/spending_insights_service.dart';
import 'package:shopple/widgets/budget/budget_overview_card.dart';
import 'package:shopple/widgets/budget/budget_settings_sheet.dart';
import 'package:shopple/widgets/budget/category_spend_pills.dart';
import 'package:shopple/widgets/budget/frequent_purchases_card.dart';
import 'package:shopple/widgets/budget/list_budget_health_card.dart';
import 'package:shopple/widgets/budget/spending_insights_card.dart';
import 'package:shopple/widgets/budget/weekly_spend_chart.dart';
import 'package:shopple/widgets/skeleton_loader.dart';

class DashboardBudget extends StatefulWidget {
  const DashboardBudget({super.key, this.controller});

  final BudgetAnalyticsController? controller;

  @override
  State<DashboardBudget> createState() => _DashboardBudgetState();
}

class _DashboardBudgetState extends State<DashboardBudget> {
  late final BudgetAnalyticsController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? BudgetAnalyticsController();
    // ignore: discarded_futures
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final state = _controller.state;
        switch (state.status) {
          case BudgetAnalyticsStatus.loading:
          case BudgetAnalyticsStatus.idle:
            return const _LoadingState();
          case BudgetAnalyticsStatus.error:
            return _ErrorState(
              message: state.errorMessage ?? 'Could not load budget analytics.',
              onRetry: _controller.refresh,
            );
          case BudgetAnalyticsStatus.ready:
            final snapshot = state.snapshot ?? BudgetAnalyticsSnapshot.empty;
            return _BudgetAnalyticsContent(
              snapshot: snapshot,
              controller: _controller,
            );
        }
      },
    );
  }
}

class _BudgetAnalyticsContent extends StatelessWidget {
  const _BudgetAnalyticsContent({
    required this.snapshot,
    required this.controller,
  });

  final BudgetAnalyticsSnapshot snapshot;
  final BudgetAnalyticsController controller;

  @override
  Widget build(BuildContext context) {
    final realtimeData = controller.realtimeData;
    final insights = controller.insights;
    final realtimeState = RealtimeBudgetService.instance.stateNotifier.value;

    // Only use realtime data when the service is fully ready (all lists
    // have loaded their item data).  Otherwise fall back to the snapshot
    // from BudgetAnalyticsService which queries Firestore directly and
    // always returns complete data.
    final useRealtime = realtimeData != null && realtimeState.isReady;
    final effectiveOverview = useRealtime
        ? BudgetOverview(
            totalBudget: realtimeData.totalBudget,
            totalSpent: realtimeData.totalSpent,
            remaining: realtimeData.remaining,
            weekToDateSpend: realtimeData.weekSpent,
            monthToDateSpend: realtimeData.monthSpent,
            averageWeeklySpend: snapshot.overview.averageWeeklySpend,
            isOverBudget: realtimeData.isOverBudget,
            activeBudgets: realtimeData.activeBudgets,
          )
        : snapshot.overview;

    // Enrich list budget health with realtime per-list spending data
    final realtimeService = RealtimeBudgetService.instance;
    final effectiveHealth = snapshot.listBudgetHealth.map((entry) {
      final listState = realtimeService.getListSpendingNotifier(entry.listId).value;
      if (listState.status == ListSpendingStatus.ready && listState.totalSpent != entry.spent) {
        return ListBudgetHealth(
          listId: entry.listId,
          listName: entry.listName,
          budget: entry.budget,
          spent: listState.totalSpent,
          completedItems: listState.completedCount,
          totalItems: listState.totalCount,
          cadence: entry.cadence,
          periodStart: entry.periodStart,
          periodEnd: entry.periodEnd,
        );
      }
      return entry;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Always show the Budget Overview Card with live-enriched data
        BudgetOverviewCard(
          overview: effectiveOverview,
          weeklyTrend: snapshot.weeklyTrend,
          activeGoal: controller.activeGlobalGoal,
          onBudgetChanged: () => controller.refresh(),
        ),
        AppSpaces.verticalSpace20,

        // AI-powered spending insights
        if (insights != null) ...[
          SpendingInsightsCard(
            insights: insights,
            onRecommendationTap: (rec) => _handleRecommendation(context, rec),
          ),
          AppSpaces.verticalSpace20,
        ],

        // Weekly spend chart
        WeeklySpendChart(trend: snapshot.weeklyTrend),
        AppSpaces.verticalSpace20,

        // Category breakdown
        if (snapshot.topCategories.isNotEmpty) ...[
          CategorySpendPills(categories: snapshot.topCategories),
          AppSpaces.verticalSpace20,
        ],

        // Frequent purchases
        FrequentPurchasesCard(purchases: snapshot.frequentPurchases),
        AppSpaces.verticalSpace20,

        // List budget health
        ListBudgetHealthCard(health: effectiveHealth),
      ],
    );
  }

  void _handleRecommendation(BuildContext context, BudgetRecommendation rec) async {
    // Handle recommendation actions
    if (rec.type == RecommendationType.setGlobalBudget ||
        rec.type == RecommendationType.increaseBudget ||
        rec.type == RecommendationType.decreaseBudget) {
      final result = await BudgetSettingsSheet.show(
        context,
        suggestedAmount: rec.suggestedAmount,
      );
      if (result != null) {
        controller.refresh();
      }
    }
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Budget Overview skeleton
        _SkeletonCard(
          height: 260,
          borderRadius: 28,
          gradient: const [Color(0xFF2563EB), Color(0xFF1D4ED8)],
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SkeletonLoader(width: 140, height: 20, borderRadius: BorderRadius.circular(6)),
                    SkeletonLoader(
                      width: 100,
                      height: 32,
                      borderRadius: BorderRadius.circular(20),
                      baseColor: Colors.white.withValues(alpha: 0.12),
                      highlightColor: Colors.white.withValues(alpha: 0.2),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonLoader(
                            width: 80, height: 13,
                            borderRadius: BorderRadius.circular(4),
                            baseColor: Colors.white.withValues(alpha: 0.15),
                            highlightColor: Colors.white.withValues(alpha: 0.25),
                          ),
                          const SizedBox(height: 8),
                          SkeletonLoader(
                            width: 120, height: 28,
                            borderRadius: BorderRadius.circular(6),
                            baseColor: Colors.white.withValues(alpha: 0.15),
                            highlightColor: Colors.white.withValues(alpha: 0.25),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonLoader(
                            width: 80, height: 13,
                            borderRadius: BorderRadius.circular(4),
                            baseColor: Colors.white.withValues(alpha: 0.15),
                            highlightColor: Colors.white.withValues(alpha: 0.25),
                          ),
                          const SizedBox(height: 8),
                          SkeletonLoader(
                            width: 100, height: 20,
                            borderRadius: BorderRadius.circular(6),
                            baseColor: Colors.white.withValues(alpha: 0.15),
                            highlightColor: Colors.white.withValues(alpha: 0.25),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SkeletonLoader(
                  width: double.infinity, height: 10,
                  borderRadius: BorderRadius.circular(12),
                  baseColor: Colors.black.withValues(alpha: 0.12),
                  highlightColor: Colors.white.withValues(alpha: 0.1),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: SkeletonLoader(
                        width: 100, height: 40,
                        borderRadius: BorderRadius.circular(8),
                        baseColor: Colors.white.withValues(alpha: 0.1),
                        highlightColor: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: SkeletonLoader(
                        width: 100, height: 40,
                        borderRadius: BorderRadius.circular(8),
                        baseColor: Colors.white.withValues(alpha: 0.1),
                        highlightColor: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        AppSpaces.verticalSpace20,

        // Smart Insights skeleton
        _SkeletonCard(
          height: 130,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SkeletonLoader(width: 36, height: 36, borderRadius: BorderRadius.circular(10)),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonLoader(width: 110, height: 16, borderRadius: BorderRadius.circular(4)),
                        const SizedBox(height: 4),
                        SkeletonLoader(width: 90, height: 12, borderRadius: BorderRadius.circular(4)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SkeletonLoader(width: double.infinity, height: 12, borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 8),
                SkeletonLoader(width: 200, height: 12, borderRadius: BorderRadius.circular(4)),
              ],
            ),
          ),
        ),
        AppSpaces.verticalSpace20,

        // Weekly Chart skeleton
        _SkeletonCard(
          height: 200,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLoader(width: 130, height: 16, borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(8, (i) {
                    final h = [50.0, 80.0, 60.0, 100.0, 40.0, 70.0, 90.0, 55.0][i];
                    return SkeletonLoader(
                      width: 24, height: h,
                      borderRadius: BorderRadius.circular(6),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
        AppSpaces.verticalSpace20,

        // Budget Health skeleton
        _SkeletonCard(
          height: 140,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLoader(width: 160, height: 18, borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 6),
                SkeletonLoader(width: 220, height: 13, borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 20),
                SkeletonLoader(width: double.infinity, height: 10, borderRadius: BorderRadius.circular(8)),
                const SizedBox(height: 12),
                SkeletonLoader(width: 180, height: 12, borderRadius: BorderRadius.circular(4)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Reusable skeleton card container
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({
    required this.height,
    this.borderRadius = 24,
    this.gradient,
    this.child,
  });

  final double height;
  final double borderRadius;
  final List<Color>? gradient;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: gradient != null
            ? LinearGradient(colors: gradient!, begin: Alignment.topLeft, end: Alignment.bottomRight)
            : null,
        color: gradient == null ? AppColors.primaryBackgroundColor : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.primaryBackgroundColor,
        borderRadius: const BorderRadius.all(Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
