import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/purchasing/application/providers/purchase_providers.dart';
import 'package:durvaeco/features/purchasing/data/models/purchase_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PurchaseListScreen extends ConsumerStatefulWidget {
  const PurchaseListScreen({super.key});

  @override
  ConsumerState<PurchaseListScreen> createState() => _PurchaseListScreenState();
}

class _PurchaseListScreenState extends ConsumerState<PurchaseListScreen> {
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(
      text: ref.read(purchaseSearchQueryProvider),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final purchasesAsync = ref.watch(purchasesListProvider);
    final selectedStatus = ref.watch(purchaseFilterStatusProvider);
    final searchQuery = ref.watch(purchaseSearchQueryProvider);
    ref.watch(activeSuppliersProvider);

    const filters = <(String, PurchaseStatus?)>[
      ('All', null),
      ('Draft', PurchaseStatus.draft),
      ('Pending', PurchaseStatus.pending),
      ('Approved', PurchaseStatus.approved),
      ('Received', PurchaseStatus.received),
    ];

    return Scaffold(
      appBar: AppTopBar(
        title: 'Purchase Orders',
        actions: [
          AppTopBarAddAction(
            tooltip: 'New PO',
            onPressed: () => context.push('/purchases/new'),
          ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async {
          ref.invalidate(purchasesListProvider);
          ref.invalidate(activeSuppliersProvider);
          try {
            await ref.read(purchasesListProvider.future);
          } catch (_) {}
        },
        child: purchasesAsync.when(
          data: (purchases) {
            final totalValue =
                purchases.fold<double>(0.0, (s, p) => s + p.totalAmount);
            final receivedCount = purchases
                .where((p) => p.status == PurchaseStatus.received)
                .length;
            final isFiltered =
                selectedStatus != null || searchQuery.isNotEmpty;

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
                          label: 'Total POs',
                          value: '${purchases.length}',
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
                          label: 'Total Value',
                          value: '₹${totalValue.toStringAsFixed(0)}',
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
                          label: 'Received',
                          value: '$receivedCount',
                          color: SemanticColors.success,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: Spacing.md),

                // Search Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                  child: TextField(
                    controller: _searchCtrl,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: SemanticColors.text,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search PO number, supplier...',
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
                                ref
                                    .read(purchaseSearchQueryProvider.notifier)
                                    .state = '';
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
                    onChanged: (val) => ref
                        .read(purchaseSearchQueryProvider.notifier)
                        .state = val,
                  ),
                ),

                const SizedBox(height: Spacing.sm),

                // Edge-to-edge Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                  child: Row(
                    children: [
                      for (var i = 0; i < filters.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(filters[i].$1),
                          selected: selectedStatus == filters[i].$2,
                          showCheckmark: false,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          selectedColor: BrandColors.primary,
                          backgroundColor: SemanticColors.surface,
                          side: BorderSide(
                            color: selectedStatus == filters[i].$2
                                ? BrandColors.primary
                                : SemanticColors.border,
                          ),
                          labelStyle: TextStyle(
                            color: selectedStatus == filters[i].$2
                                ? Colors.white
                                : SemanticColors.text,
                            fontWeight: selectedStatus == filters[i].$2
                                ? FontWeight.w600
                                : FontWeight.w500,
                            fontSize: 12.5,
                          ),
                          onSelected: (_) => ref
                              .read(purchaseFilterStatusProvider.notifier)
                              .state = filters[i].$2,
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: Spacing.md),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                  child: purchases.isEmpty
                      ? Container(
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
                              Icon(
                                isFiltered
                                    ? Icons.search_off_outlined
                                    : Icons.shopping_cart_outlined,
                                size: 42,
                                color: SemanticColors.textMuted,
                              ),
                              const SizedBox(height: Spacing.sm),
                              Text(
                                isFiltered
                                    ? 'No matching purchase orders'
                                    : 'No purchase orders yet',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: SemanticColors.text,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isFiltered
                                    ? 'Try modifying your search or clearing filters.'
                                    : 'Create a purchase order to procure raw materials.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: SemanticColors.textMuted,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              if (isFiltered)
                                OutlinedButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    ref
                                        .read(
                                          purchaseSearchQueryProvider.notifier,
                                        )
                                        .state = '';
                                    ref
                                        .read(
                                          purchaseFilterStatusProvider.notifier,
                                        )
                                        .state = null;
                                  },
                                  child: const Text('Clear Filters'),
                                )
                              else
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: BrandColors.primary,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () =>
                                      context.push('/purchases/new'),
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('New PO'),
                                ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: purchases.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: Spacing.sm),
                          itemBuilder: (context, index) =>
                              _PurchaseCard(purchase: purchases[index]),
                        ),
                ),
              ],
            );
          },
          loading: () => const ShimmerList(itemCount: 6, cardHeight: 96),
          error: (err, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.55,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.lg),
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
                          'Unable to load purchase orders',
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
                              ref.invalidate(purchasesListProvider),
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

class _PurchaseCard extends ConsumerWidget {
  const _PurchaseCard({required this.purchase});

  final PurchaseDto purchase;

  Color _statusColor(PurchaseStatus s) {
    switch (s) {
      case PurchaseStatus.draft:
        return SemanticColors.textMuted;
      case PurchaseStatus.pending:
        return SemanticColors.warning;
      case PurchaseStatus.approved:
        return SemanticColors.info;
      case PurchaseStatus.partiallyReceived:
        return BrandColors.primary;
      case PurchaseStatus.received:
        return SemanticColors.success;
      case PurchaseStatus.cancelled:
        return SemanticColors.danger;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusColor = _statusColor(purchase.status);
    final recordedPayments =
        ref.watch(vendorPaymentsListProvider(purchase.id)).valueOrNull ?? [];
    final effectivePaid = recordedPayments.isNotEmpty
        ? recordedPayments.fold<double>(0.0, (sum, p) => sum + p.amount)
        : purchase.paidAmount;
    final isPaid = (purchase.totalAmount > 0 &&
            (purchase.totalAmount - effectivePaid) <= 0.01) ||
        purchase.isFullyPaid;
    final isPartial = !isPaid && effectivePaid > 0;

    final suppliers = ref.watch(activeSuppliersProvider).valueOrNull;
    final supplierDisplay = (purchase.supplierName != null &&
            !purchase.supplierName!.startsWith('Supplier #'))
        ? purchase.supplierName!
        : (suppliers
                ?.where((s) => s.id == purchase.supplierId)
                .firstOrNull
                ?.supplierName ??
            'Supplier #${purchase.supplierId}');

    final payColor = isPaid
        ? SemanticColors.success
        : (isPartial ? SemanticColors.warning : SemanticColors.danger);

    return Container(
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: SemanticColors.border),
      ),
      child: InkWell(
        onTap: () => context.push('/purchases/${purchase.id}', extra: purchase),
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
                      purchase.purchaseNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: SemanticColors.text,
                      ),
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
                      purchase.status.name.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.business_outlined,
                    size: 14,
                    color: SemanticColors.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      supplierDisplay,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: SemanticColors.text,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 12,
                    color: SemanticColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${purchase.purchaseDate.day.toString().padLeft(2, '0')}/${purchase.purchaseDate.month.toString().padLeft(2, '0')}/${purchase.purchaseDate.year}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: SemanticColors.textMuted,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: payColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Text(
                      isPaid ? 'PAID' : (isPartial ? 'PARTIAL' : 'UNPAID'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: payColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '₹${purchase.totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: SemanticColors.text,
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
