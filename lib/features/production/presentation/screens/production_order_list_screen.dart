import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/masters/application/providers/master_providers.dart';
import 'package:durvaeco/features/production/application/providers/production_providers.dart';
import 'package:durvaeco/features/production/data/models/production_order_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ProductionOrderListScreen extends ConsumerStatefulWidget {
  const ProductionOrderListScreen({super.key});

  @override
  ConsumerState<ProductionOrderListScreen> createState() =>
      _ProductionOrderListScreenState();
}

class _ProductionOrderListScreenState
    extends ConsumerState<ProductionOrderListScreen> {
  int? _deletingId;

  Future<void> _confirmDelete(
    ProductionOrderDto order,
    String productLabel,
  ) async {
    if (_deletingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Production Order?'),
        content: Text(
          'Order ${order.productionNumber} ($productLabel) will be permanently deleted. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SemanticColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = order.id);
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref
        .read(productionRepositoryProvider)
        .deleteProductionOrder(order.id);
    if (!mounted) return;
    setState(() => _deletingId = null);

    result.when(
      success: (_) {
        ref.invalidate(productionOrdersListProvider);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Production order deleted'),
            backgroundColor: SemanticColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
      failure: (err) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(err.message),
            backgroundColor: SemanticColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(productionOrdersListProvider);
    final statusFilter = ref.watch(productionStatusFilterProvider);
    final products = ref.watch(productsListProvider).valueOrNull;

    const filters = <(String, ProductionStatus?)>[
      ('All Runs', null),
      ('Planned', ProductionStatus.planned),
      ('In Progress', ProductionStatus.inProgress),
      ('Completed', ProductionStatus.completed),
    ];

    return Scaffold(
      appBar: AppTopBar(
        title: 'Production & Manufacturing',
        actions: [
          AppTopBarAddAction(
            tooltip: 'New Production Run',
            onPressed: () => context.push('/production/new'),
          ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: Column(
        children: [
          if (_deletingId != null)
            const LinearProgressIndicator(
              minHeight: 2,
              color: BrandColors.primary,
            ),
          Expanded(
            child: RefreshIndicator(
              color: BrandColors.primary,
              onRefresh: () async {
                ref.invalidate(productionOrdersListProvider);
                try {
                  await ref.read(productionOrdersListProvider.future);
                } catch (_) {}
              },
              child: ordersAsync.when(
                data: (orders) {
                  final inProgressCount = orders
                      .where((o) => o.status == ProductionStatus.inProgress)
                      .length;
                  final completedCount = orders
                      .where((o) => o.status == ProductionStatus.completed)
                      .length;

                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: Spacing.xl),
                    children: [
                      // Unified Summary Strip
                      Container(
                        decoration: const BoxDecoration(
                          color: SemanticColors.surface,
                          border: Border(
                            bottom: BorderSide(color: SemanticColors.border),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _SummaryCell(
                                label: 'Total Runs',
                                value: '${orders.length}',
                                color: SemanticColors.info,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 48,
                              color: SemanticColors.border,
                            ),
                            Expanded(
                              child: _SummaryCell(
                                label: 'In Progress',
                                value: '$inProgressCount',
                                color: SemanticColors.warning,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 48,
                              color: SemanticColors.border,
                            ),
                            Expanded(
                              child: _SummaryCell(
                                label: 'Completed',
                                value: '$completedCount',
                                color: SemanticColors.success,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: Spacing.md),

                      // Edge-to-edge Filter Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.md,
                        ),
                        child: Row(
                          children: [
                            for (var i = 0; i < filters.length; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              ChoiceChip(
                                label: Text(filters[i].$1),
                                selected: statusFilter == filters[i].$2,
                                showCheckmark: false,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                selectedColor: BrandColors.primary,
                                backgroundColor: SemanticColors.surface,
                                side: BorderSide(
                                  color: statusFilter == filters[i].$2
                                      ? BrandColors.primary
                                      : SemanticColors.border,
                                ),
                                labelStyle: TextStyle(
                                  color: statusFilter == filters[i].$2
                                      ? Colors.white
                                      : SemanticColors.text,
                                  fontWeight: statusFilter == filters[i].$2
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  fontSize: 12.5,
                                ),
                                onSelected: (_) => ref
                                    .read(
                                      productionStatusFilterProvider.notifier,
                                    )
                                    .state = filters[i].$2,
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: Spacing.md),

                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.md,
                        ),
                        child: orders.isEmpty
                            ? Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Spacing.lg,
                                  vertical: Spacing.xl,
                                ),
                                decoration: BoxDecoration(
                                  color: SemanticColors.surface,
                                  borderRadius:
                                      BorderRadius.circular(Radii.md),
                                  border: Border.all(
                                    color: SemanticColors.border,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    const Icon(
                                      Icons.precision_manufacturing_outlined,
                                      size: 42,
                                      color: SemanticColors.textMuted,
                                    ),
                                    const SizedBox(height: Spacing.sm),
                                    Text(
                                      statusFilter == null
                                          ? 'No production orders yet'
                                          : 'No orders for this status',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: SemanticColors.text,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      statusFilter == null
                                          ? 'Schedule a manufacturing batch using a BOM.'
                                          : 'Switch back to All Runs to view all orders.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: SemanticColors.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: Spacing.md),
                                    if (statusFilter == null)
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: BrandColors.primary,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () =>
                                            context.push('/production/new'),
                                        icon: const Icon(Icons.add, size: 18),
                                        label: const Text('New Production Run'),
                                      )
                                    else
                                      OutlinedButton(
                                        onPressed: () => ref
                                            .read(
                                              productionStatusFilterProvider
                                                  .notifier,
                                            )
                                            .state = null,
                                        child: const Text('Show All Runs'),
                                      ),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: orders.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: Spacing.sm),
                                itemBuilder: (ctx, index) {
                                  final order = orders[index];
                                  final resolvedName =
                                      (order.finishedProductName != null &&
                                              order.finishedProductName!
                                                  .isNotEmpty &&
                                              !order.finishedProductName!
                                                  .startsWith('Product #'))
                                          ? order.finishedProductName!
                                          : (products
                                                  ?.where(
                                                    (p) =>
                                                        p.id ==
                                                        order.finishedProductId,
                                                  )
                                                  .firstOrNull
                                                  ?.name ??
                                              (order.finishedProductId > 0
                                                  ? 'Product #${order.finishedProductId}'
                                                  : 'Finished Good'));
                                  final isDeleting = _deletingId == order.id;

                                  return Dismissible(
                                    key: ValueKey('prod_${order.id}_$index'),
                                    direction: isDeleting
                                        ? DismissDirection.none
                                        : DismissDirection.horizontal,
                                    background: Container(
                                      decoration: BoxDecoration(
                                        color: BrandColors.primary,
                                        borderRadius:
                                            BorderRadius.circular(Radii.md),
                                      ),
                                      alignment: Alignment.centerLeft,
                                      padding: const EdgeInsets.only(left: 20),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.timeline,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            'Track',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    secondaryBackground: Container(
                                      decoration: BoxDecoration(
                                        color: SemanticColors.danger,
                                        borderRadius:
                                            BorderRadius.circular(Radii.md),
                                      ),
                                      alignment: Alignment.centerRight,
                                      padding: const EdgeInsets.only(right: 20),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Delete',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          SizedBox(width: 6),
                                          Icon(
                                            Icons.delete_outline,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    ),
                                    confirmDismiss: (direction) async {
                                      if (direction ==
                                          DismissDirection.startToEnd) {
                                        await context.push(
                                          '/production/${order.id}/track',
                                          extra: order,
                                        );
                                        return false;
                                      }
                                      if (direction ==
                                          DismissDirection.endToStart) {
                                        await _confirmDelete(
                                          order,
                                          resolvedName,
                                        );
                                        return false;
                                      }
                                      return false;
                                    },
                                    child: _ProductionOrderCard(
                                      order: order,
                                      resolvedName: resolvedName,
                                      isDeleting: isDeleting,
                                      onTap: () => context.push(
                                        '/production/${order.id}/track',
                                        extra: order,
                                      ),
                                      onLongPress: () =>
                                          _confirmDelete(order, resolvedName),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
                loading: () =>
                    const ShimmerList(itemCount: 6, cardHeight: 112),
                error: (err, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.55,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Spacing.lg,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.cloud_off_outlined,
                                size: 42,
                                color: SemanticColors.textMuted,
                              ),
                              const SizedBox(height: Spacing.sm),
                              const Text(
                                'Unable to load production orders',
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
                                onPressed: () => ref
                                    .invalidate(productionOrdersListProvider),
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
            ),
          ),
        ],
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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

class _ProductionOrderCard extends StatelessWidget {
  const _ProductionOrderCard({
    required this.order,
    required this.resolvedName,
    required this.isDeleting,
    required this.onTap,
    required this.onLongPress,
  });

  final ProductionOrderDto order;
  final String resolvedName;
  final bool isDeleting;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    Color statusColor;
    String statusLabel;

    switch (order.status) {
      case ProductionStatus.completed:
        statusColor = SemanticColors.success;
        statusLabel = 'Completed';
      case ProductionStatus.inProgress:
        statusColor = SemanticColors.info;
        statusLabel = 'In Progress';
      case ProductionStatus.planned:
        statusColor = SemanticColors.warning;
        statusLabel = 'Planned';
      case ProductionStatus.cancelled:
        statusColor = SemanticColors.danger;
        statusLabel = 'Cancelled';
      case ProductionStatus.draft:
        statusColor = SemanticColors.textMuted;
        statusLabel = 'Draft';
    }

    return Container(
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: SemanticColors.border),
      ),
      child: InkWell(
        onTap: isDeleting ? null : onTap,
        onLongPress: isDeleting ? null : onLongPress,
        borderRadius: BorderRadius.circular(Radii.md),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      resolvedName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: SemanticColors.text,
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
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${order.productionNumber} • ${order.shiftName}',
                style: const TextStyle(
                  fontSize: 12,
                  color: SemanticColors.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Planned: ${order.plannedQty.toStringAsFixed(0)} ${order.finishedProductUnit ?? "Units"}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: SemanticColors.textMuted,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Good: ${order.totalGoodOutput.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                      color: BrandColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: order.stageProgress,
                  backgroundColor: SemanticColors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    order.status == ProductionStatus.completed
                        ? SemanticColors.success
                        : BrandColors.primary,
                  ),
                  minHeight: 5,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Stages: ${(order.stageProgress * 100).toInt()}%',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: SemanticColors.textMuted,
                    ),
                  ),
                  const Text(
                    'Track Stages →',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: BrandColors.primary,
                    ),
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
