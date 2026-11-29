import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/reports/application/reports_providers.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ReportsHubScreen extends ConsumerStatefulWidget {
  const ReportsHubScreen({super.key});

  @override
  ConsumerState<ReportsHubScreen> createState() => _ReportsHubScreenState();
}

class _ReportsHubScreenState extends ConsumerState<ReportsHubScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Widget _buildSummaryStrip(List<(String, String, Color)> metrics) {
    return Container(
      decoration: const BoxDecoration(
        color: SemanticColors.surface,
        border: Border(bottom: BorderSide(color: SemanticColors.border)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < metrics.length; i++) ...[
            if (i > 0)
              Container(width: 1, height: 48, color: SemanticColors.border),
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      metrics[i].$1,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: SemanticColors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        metrics[i].$2,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: metrics[i].$3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.55,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 44, color: SemanticColors.textMuted),
                  const SizedBox(height: Spacing.sm),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: SemanticColors.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: SemanticColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState({
    required String title,
    required Object error,
    required VoidCallback onRetry,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.55,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    size: 42,
                    color: SemanticColors.textMuted,
                  ),
                  const SizedBox(height: Spacing.sm),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: SemanticColors.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    error.toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: SemanticColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & Analytics'),
        backgroundColor: BrandColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelPadding: const EdgeInsets.symmetric(horizontal: Spacing.md),
          tabs: const [
            Tab(text: 'Stock Valuation'),
            Tab(text: 'Production Yield'),
            Tab(text: 'Sales Revenue'),
          ],
        ),
      ),
      backgroundColor: SemanticColors.background,
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildStockTab(),
          _buildProductionTab(),
          _buildSalesTab(),
        ],
      ),
    );
  }

  Widget _buildStockTab() {
    final stockAsync = ref.watch(stockSummaryReportProvider);
    return RefreshIndicator(
      color: BrandColors.primary,
      onRefresh: () async => ref.invalidate(stockSummaryReportProvider),
      child: stockAsync.when(
        data: (rows) {
          if (rows.isEmpty) {
            return _buildEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'No stock balances yet',
              subtitle:
                  'Stock valuation will appear here once inventory balances are recorded.',
            );
          }
          final totalVal = rows.fold(0.0, (s, r) => s + r.totalValuation);
          final totalQty = rows.fold(0.0, (s, r) => s + r.totalQuantity);
          final lowCount = rows.fold(0, (s, r) => s + r.lowStockCount);

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: Spacing.xl),
            children: [
              _buildSummaryStrip([
                (
                  'Total Value',
                  '₹${totalVal.toStringAsFixed(0)}',
                  BrandColors.primary,
                ),
                ('Total Units', totalQty.toStringAsFixed(0), SemanticColors.info),
                (
                  'Low Stock',
                  '$lowCount',
                  lowCount > 0 ? SemanticColors.danger : SemanticColors.success,
                ),
              ]),
              const SizedBox(height: Spacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: Spacing.sm),
                  itemBuilder: (ctx, index) {
                    final r = rows[index];
                    return Container(
                      decoration: BoxDecoration(
                        color: SemanticColors.surface,
                        borderRadius: BorderRadius.circular(Radii.md),
                        border: Border.all(color: SemanticColors.border),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.categoryName,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: SemanticColors.text,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Items: ${r.itemCount} • Low Stock: ${r.lowStockCount}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: SemanticColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '₹${r.totalValuation.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: BrandColors.primary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${r.totalQuantity.toStringAsFixed(0)} units',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: SemanticColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
        loading: () => const ShimmerList(itemCount: 6, cardHeight: 74),
        error: (err, _) => _buildErrorState(
          title: 'Unable to load stock report',
          error: err,
          onRetry: () => ref.invalidate(stockSummaryReportProvider),
        ),
      ),
    );
  }

  Widget _buildProductionTab() {
    final prodAsync = ref.watch(productionSummaryReportProvider);
    return RefreshIndicator(
      color: BrandColors.primary,
      onRefresh: () async => ref.invalidate(productionSummaryReportProvider),
      child: prodAsync.when(
        data: (rows) {
          if (rows.isEmpty) {
            return _buildEmptyState(
              icon: Icons.precision_manufacturing_outlined,
              title: 'No production orders yet',
              subtitle:
                  'Production yield and output metrics will appear once orders are logged.',
            );
          }
          final planned = rows.fold(0.0, (s, r) => s + r.plannedQty);
          final good = rows.fold(0.0, (s, r) => s + r.goodQty);

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: Spacing.xl),
            children: [
              _buildSummaryStrip([
                ('Orders', '${rows.length}', SemanticColors.info),
                ('Planned', planned.toStringAsFixed(0), SemanticColors.text),
                ('Good Output', good.toStringAsFixed(0), SemanticColors.success),
              ]),
              const SizedBox(height: Spacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: Spacing.sm),
                  itemBuilder: (ctx, index) {
                    final r = rows[index];
                    return Container(
                      decoration: BoxDecoration(
                        color: SemanticColors.surface,
                        borderRadius: BorderRadius.circular(Radii.md),
                        border: Border.all(color: SemanticColors.border),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  r.orderNumber.isNotEmpty
                                      ? r.orderNumber
                                      : 'Production Order',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                    color: BrandColors.primary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: SemanticColors.success
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(Radii.sm),
                                ),
                                child: Text(
                                  '${r.yieldPercentage.toStringAsFixed(1)}% Yield',
                                  style: const TextStyle(
                                    color: SemanticColors.success,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            r.productName,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: SemanticColors.text,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Planned: ${r.plannedQty.toStringAsFixed(0)} • Good: ${r.goodQty.toStringAsFixed(0)} • Rejects: ${r.rejectQty.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: SemanticColors.textMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
        loading: () => const ShimmerList(itemCount: 6, cardHeight: 88),
        error: (err, _) => _buildErrorState(
          title: 'Unable to load production report',
          error: err,
          onRetry: () => ref.invalidate(productionSummaryReportProvider),
        ),
      ),
    );
  }

  Widget _buildSalesTab() {
    final salesAsync = ref.watch(salesSummaryReportProvider);
    return RefreshIndicator(
      color: BrandColors.primary,
      onRefresh: () async => ref.invalidate(salesSummaryReportProvider),
      child: salesAsync.when(
        data: (rows) {
          if (rows.isEmpty) {
            return _buildEmptyState(
              icon: Icons.point_of_sale_outlined,
              title: 'No sales invoices yet',
              subtitle:
                  'Sales revenue and outstanding balances will appear once invoices are created.',
            );
          }
          final totalRevenue = rows.fold(0.0, (s, r) => s + r.grandTotal);
          final totalBalance =
              rows.fold(0.0, (s, r) => s + r.outstandingBalance);

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: Spacing.xl),
            children: [
              _buildSummaryStrip([
                ('Invoices', '${rows.length}', SemanticColors.info),
                (
                  'Revenue',
                  '₹${totalRevenue.toStringAsFixed(0)}',
                  BrandColors.primary,
                ),
                (
                  'Balance',
                  '₹${totalBalance.toStringAsFixed(0)}',
                  totalBalance > 0
                      ? SemanticColors.warning
                      : SemanticColors.success,
                ),
              ]),
              const SizedBox(height: Spacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: Spacing.sm),
                  itemBuilder: (ctx, index) {
                    final r = rows[index];
                    return Container(
                      decoration: BoxDecoration(
                        color: SemanticColors.surface,
                        borderRadius: BorderRadius.circular(Radii.md),
                        border: Border.all(color: SemanticColors.border),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.periodOrCustomer,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: SemanticColors.text,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Invoices: ${r.invoiceCount} • Balance: ₹${r.outstandingBalance.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: SemanticColors.textMuted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '₹${r.grandTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: BrandColors.primary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
        loading: () => const ShimmerList(itemCount: 6, cardHeight: 74),
        error: (err, _) => _buildErrorState(
          title: 'Unable to load sales report',
          error: err,
          onRetry: () => ref.invalidate(salesSummaryReportProvider),
        ),
      ),
    );
  }
}
