import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/dispatch/application/dispatch_providers.dart';
import 'package:durvaeco/features/dispatch/presentation/screens/delivery_form_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PendingDispatchScreen extends ConsumerWidget {
  const PendingDispatchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingAsync = ref.watch(pendingDispatchQueueProvider);

    return Scaffold(
      appBar: const AppTopBar(
        title: 'Pending Dispatch Queue',
        subtitle: 'Confirmed orders awaiting outward delivery',
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async => ref.invalidate(pendingDispatchQueueProvider),
        child: pendingAsync.when(
          data: (sales) {
            if (sales.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.55,
                    child: const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: Spacing.lg),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              size: 56,
                              color: SemanticColors.success,
                            ),
                            SizedBox(height: Spacing.md),
                            Text(
                              'All Confirmed Orders Dispatched',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: FontSizes.body,
                                color: SemanticColors.text,
                              ),
                            ),
                            SizedBox(height: Spacing.xs),
                            Text(
                              'No pending sales orders require outward delivery right now.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: SemanticColors.textMuted,
                                fontSize: 13,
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

            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.md,
                Spacing.md,
                Spacing.lg,
              ),
              itemCount: sales.length,
              separatorBuilder: (_, __) => const SizedBox(height: Spacing.sm),
              itemBuilder: (ctx, index) {
                final sale = sales[index];
                final totalUnits =
                    sale.items.fold(0.0, (sum, i) => sum + i.quantity);

                return Container(
                  padding: const EdgeInsets.all(Spacing.md),
                  decoration: BoxDecoration(
                    color: SemanticColors.surface,
                    borderRadius: BorderRadius.circular(Radii.md),
                    border: Border.all(color: SemanticColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              sale.invoiceNumber,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: SemanticColors.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: Spacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: SemanticColors.warning
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'AWAITING DISPATCH',
                              style: TextStyle(
                                color: SemanticColors.warning,
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sale.customerName ?? 'Customer #${sale.customerId}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: SemanticColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sale.warehouseName ?? 'Warehouse #${sale.warehouseId}',
                        style: const TextStyle(
                          color: SemanticColors.textMuted,
                          fontSize: FontSizes.caption,
                        ),
                      ),
                      const SizedBox(height: Spacing.sm),
                      const Divider(height: 1, color: SemanticColors.border),
                      const SizedBox(height: Spacing.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              totalUnits > 0
                                  ? '${totalUnits.toStringAsFixed(0)} pcs · ₹${sale.totalAmount.toStringAsFixed(2)}'
                                  : 'Invoice Total: ₹${sale.totalAmount.toStringAsFixed(2)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: SemanticColors.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: Spacing.sm),
                          Flexible(
                            child: FilledButton.icon(
                              onPressed: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        DeliveryFormScreen(prefilledSale: sale),
                                  ),
                                );
                                ref.invalidate(pendingDispatchQueueProvider);
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: BrandColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                minimumSize: Size.zero,
                              ),
                              icon: const Icon(
                                Icons.local_shipping_outlined,
                                size: 16,
                              ),
                              label: const Text(
                                'Dispatch',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
          loading: () => const ShimmerList(itemCount: 8, cardHeight: 96),
          error: (err, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.55,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.lg),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 48,
                          color: SemanticColors.danger,
                        ),
                        const SizedBox(height: Spacing.sm),
                        const Text(
                          'Failed to load pending queue',
                          style: TextStyle(
                            fontSize: FontSizes.body,
                            fontWeight: FontWeight.w600,
                            color: SemanticColors.text,
                          ),
                        ),
                        const SizedBox(height: Spacing.xs),
                        Text(
                          '$err',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: SemanticColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: Spacing.md),
                        FilledButton.icon(
                          onPressed: () =>
                              ref.invalidate(pendingDispatchQueueProvider),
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
    );
  }
}
