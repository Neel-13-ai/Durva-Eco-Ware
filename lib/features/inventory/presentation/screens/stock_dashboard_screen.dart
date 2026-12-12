import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/inventory/application/providers/inventory_providers.dart';
import 'package:durvaeco/features/inventory/data/models/stock_balance_dto.dart';
import 'package:durvaeco/features/inventory/presentation/widgets/stock_adjustment_dialog.dart';
import 'package:durvaeco/features/masters/application/providers/master_providers.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class StockDashboardScreen extends ConsumerStatefulWidget {
  const StockDashboardScreen({super.key});

  @override
  ConsumerState<StockDashboardScreen> createState() =>
      _StockDashboardScreenState();
}

class _StockDashboardScreenState extends ConsumerState<StockDashboardScreen> {
  final _searchCtrl = TextEditingController();
  int? _selectedWarehouseId;
  String? _selectedProductType;

  static const _inputTextStyle = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w400,
    color: SemanticColors.text,
  );

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _applyFilters() {
    ref.read(stockFilterProvider.notifier).state = StockFilter(
      warehouseId: _selectedWarehouseId,
      productType: _selectedProductType,
      searchQuery:
          _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
    );
  }

  void _clearFilters() {
    _searchCtrl.clear();
    setState(() {
      _selectedWarehouseId = null;
      _selectedProductType = null;
    });
    _applyFilters();
  }

  InputDecoration _filterDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: SemanticColors.textMuted,
      ),
      filled: true,
      fillColor: SemanticColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: const BorderSide(color: SemanticColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: const BorderSide(color: SemanticColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: const BorderSide(color: BrandColors.primary, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = ref.watch(stockMetricsProvider);
    final balancesAsync = ref.watch(stockBalancesListProvider);
    final warehousesAsync = ref.watch(activeWarehousesProvider);

    final hasFilters = _searchCtrl.text.trim().isNotEmpty ||
        _selectedWarehouseId != null ||
        _selectedProductType != null;

    return Scaffold(
      appBar: AppTopBar(
        title: 'Inventory & Stock',
        actions: [
          IconButton(
            icon: const Icon(Icons.history_outlined),
            tooltip: 'Stock Movement Ledger',
            onPressed: () => context.push('/inventory/movements'),
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Stock Adjustment',
            onPressed: () => context.push('/inventory/adjust'),
          ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async {
          ref.invalidate(stockBalancesListProvider);
          ref.invalidate(activeWarehousesProvider);
          try {
            await ref.read(stockBalancesListProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: Spacing.xl),
          children: [
            // Unified 2x2 Summary Strip
            Container(
              decoration: const BoxDecoration(
                color: SemanticColors.surface,
                border: Border(
                  bottom: BorderSide(color: SemanticColors.border),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCell(
                          label: 'Total Stock Value',
                          value:
                              '₹${metrics.totalStockValue.toStringAsFixed(0)}',
                          color: SemanticColors.success,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 48,
                        color: SemanticColors.border,
                      ),
                      Expanded(
                        child: _SummaryCell(
                          label: 'Raw Material',
                          value:
                              '₹${metrics.totalRawMaterialValue.toStringAsFixed(0)}',
                          color: SemanticColors.info,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 1, color: SemanticColors.border),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCell(
                          label: 'Finished Goods',
                          value:
                              '${metrics.totalFinishedGoodsUnits.toStringAsFixed(0)} Units',
                          color: BrandColors.primary,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 48,
                        color: SemanticColors.border,
                      ),
                      Expanded(
                        child: _SummaryCell(
                          label: 'Low / Out Stock',
                          value:
                              '${metrics.lowStockCount} Low • ${metrics.outOfStockCount} Out',
                          color:
                              metrics.lowStockCount + metrics.outOfStockCount >
                                      0
                                  ? SemanticColors.danger
                                  : SemanticColors.success,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: Spacing.md),

            // Search & Filter Controls
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    style: _inputTextStyle,
                    decoration: InputDecoration(
                      hintText: 'Search material, product code...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: SemanticColors.textMuted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 20,
                        color: SemanticColors.textMuted,
                      ),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                _applyFilters();
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: SemanticColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                        borderSide:
                            const BorderSide(color: SemanticColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                        borderSide:
                            const BorderSide(color: SemanticColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                        borderSide: const BorderSide(
                          color: BrandColors.primary,
                          width: 1.5,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (_) => _applyFilters(),
                  ),
                  const SizedBox(height: Spacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: warehousesAsync.when(
                          data: (warehouses) {
                            final selected = warehouses.any(
                              (w) => w.id == _selectedWarehouseId,
                            )
                                ? _selectedWarehouseId
                                : null;
                            return DropdownButtonFormField<int?>(
                              isExpanded: true,
                              initialValue: selected,
                              style: _inputTextStyle,
                              decoration: _filterDecoration('Warehouse'),
                              items: [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text(
                                    'All Warehouses',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                ...warehouses.map(
                                  (w) => DropdownMenuItem(
                                    value: w.id,
                                    child: Text(
                                      w.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (val) {
                                setState(() => _selectedWarehouseId = val);
                                _applyFilters();
                              },
                            );
                          },
                          loading: () =>
                              const ShimmerDropdown(labelText: 'Warehouse'),
                          error: (_, __) => DropdownButtonFormField<int?>(
                            isExpanded: true,
                            decoration: _filterDecoration('Warehouse'),
                            items: const [
                              DropdownMenuItem(
                                value: null,
                                child: Text('All Warehouses'),
                              ),
                            ],
                            onChanged: null,
                          ),
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          isExpanded: true,
                          initialValue: _selectedProductType,
                          style: _inputTextStyle,
                          decoration: _filterDecoration('Product Type'),
                          items: const [
                            DropdownMenuItem(
                              value: null,
                              child: Text(
                                'All Types',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'RAW_MATERIAL',
                              child: Text(
                                'Raw Material',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'FINISHED_GOOD',
                              child: Text(
                                'Finished Good',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'PACKAGING',
                              child: Text(
                                'Packaging',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            setState(() => _selectedProductType = val);
                            _applyFilters();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: Spacing.md),

            // Balances List Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Stock Balances',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: SemanticColors.text,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => context.push('/inventory/movements'),
                    icon: const Icon(Icons.history_outlined, size: 16),
                    label: const Text('Ledger', style: TextStyle(fontSize: 13)),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Spacing.sm),

            // Balances List
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: balancesAsync.when(
                data: (balances) {
                  if (balances.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.lg,
                        vertical: Spacing.xl,
                      ),
                      decoration: BoxDecoration(
                        color: SemanticColors.surface,
                        borderRadius: BorderRadius.circular(Radii.md),
                        border: Border.all(color: SemanticColors.border),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 42,
                            color: SemanticColors.textMuted,
                          ),
                          const SizedBox(height: Spacing.sm),
                          Text(
                            hasFilters
                                ? 'No matching stock records'
                                : 'No stock balances yet',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: SemanticColors.text,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            hasFilters
                                ? 'Try clearing your search or warehouse filter.'
                                : 'Stock levels update automatically on purchases, production, or manual adjustments.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: SemanticColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: Spacing.md),
                          if (hasFilters)
                            OutlinedButton(
                              onPressed: _clearFilters,
                              child: const Text('Clear Filters'),
                            )
                          else
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: BrandColors.primary,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => context.push('/inventory/adjust'),
                              icon: const Icon(Icons.tune, size: 18),
                              label: const Text('Adjust Stock'),
                            ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: balances.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: Spacing.sm),
                    itemBuilder: (ctx, index) {
                      final balance = balances[index];
                      return _StockBalanceCard(
                        balance: balance,
                        onAdjust: () => StockAdjustmentBottomSheet.show(
                          context,
                          balance: balance,
                        ),
                      );
                    },
                  );
                },
                loading: () => const ShimmerList(itemCount: 6, cardHeight: 88),
                error: (err, _) => Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(Spacing.lg),
                  decoration: BoxDecoration(
                    color: SemanticColors.surface,
                    borderRadius: BorderRadius.circular(Radii.md),
                    border: Border.all(color: SemanticColors.border),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        size: 38,
                        color: SemanticColors.textMuted,
                      ),
                      const SizedBox(height: Spacing.sm),
                      const Text(
                        'Unable to load stock balances',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: SemanticColors.text,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        err.toString(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: SemanticColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: Spacing.md),
                      OutlinedButton.icon(
                        onPressed: () =>
                            ref.invalidate(stockBalancesListProvider),
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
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
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StockBalanceCard extends StatelessWidget {
  const _StockBalanceCard({
    required this.balance,
    required this.onAdjust,
  });

  final StockBalanceDto balance;
  final VoidCallback onAdjust;

  @override
  Widget build(BuildContext context) {
    final isLow = balance.isLowStock;
    final isOut = balance.isOutOfStock;

    return Container(
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(
          color: isOut
              ? SemanticColors.danger.withValues(alpha: 0.5)
              : (isLow
                  ? SemanticColors.warning.withValues(alpha: 0.6)
                  : SemanticColors.border),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: onAdjust,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          balance.productName ?? 'Product #${balance.productId}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                            color: SemanticColors.text,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Code: ${balance.productCode ?? "N/A"} • ${balance.warehouseName ?? "Warehouse"}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: SemanticColors.textMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isOut)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: SemanticColors.danger.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      child: const Text(
                        'Out of Stock',
                        style: TextStyle(
                          color: SemanticColors.danger,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    )
                  else if (isLow)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: SemanticColors.warning.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      child: const Text(
                        'Low Stock',
                        style: TextStyle(
                          color: SemanticColors.warning,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
              const Divider(height: 16, color: SemanticColors.border),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Available',
                        style: TextStyle(
                          fontSize: 11,
                          color: SemanticColors.textMuted,
                        ),
                      ),
                      Text(
                        '${balance.quantity.toStringAsFixed(1)} ${balance.unitName ?? "Units"}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: SemanticColors.text,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Avg Cost',
                        style: TextStyle(
                          fontSize: 11,
                          color: SemanticColors.textMuted,
                        ),
                      ),
                      Text(
                        '₹${balance.averageCost.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                          color: SemanticColors.text,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Valuation',
                        style: TextStyle(
                          fontSize: 11,
                          color: SemanticColors.textMuted,
                        ),
                      ),
                      Text(
                        '₹${balance.totalValue.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: BrandColors.primary,
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: onAdjust,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 32),
                      foregroundColor: BrandColors.primary,
                    ),
                    child: const Text('Adjust', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
