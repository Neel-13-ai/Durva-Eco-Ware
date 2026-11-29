import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/sales/application/sales_form_controller.dart';
import 'package:durvaeco/features/sales/application/sales_providers.dart';
import 'package:durvaeco/features/sales/data/models/sale_dto.dart';
import 'package:durvaeco/features/sales/presentation/screens/customer_payment_form_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class SalesListScreen extends ConsumerStatefulWidget {
  const SalesListScreen({super.key});

  @override
  ConsumerState<SalesListScreen> createState() => _SalesListScreenState();
}

class _SalesListScreenState extends ConsumerState<SalesListScreen> {
  String _filter = 'ALL'; // ALL, PENDING, PAID, OVERDUE
  String _search = '';
  int? _deletingId;

  Future<void> _confirmVoid(SaleDto sale) async {
    if (_deletingId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Invoice?'),
        content: Text(
          'Are you sure you want to delete invoice "${sale.invoiceNumber}"? '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SemanticColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete Invoice'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = sale.id);
    final ok =
        await ref.read(salesFormControllerProvider.notifier).deleteSale(sale.id);

    if (ok && mounted) {
      try {
        final _ = await ref.refresh(salesListProvider.future);
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() => _deletingId = null);

    final failure = ref.read(salesFormControllerProvider).failure;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Invoice "${sale.invoiceNumber}" deleted successfully'
              : 'Failed to delete invoice: ${failure?.message ?? "Unknown error"}',
        ),
        backgroundColor: ok ? SemanticColors.success : SemanticColors.danger,
      ),
    );
  }

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  @override
  Widget build(BuildContext context) {
    final salesAsync = ref.watch(salesListProvider);
    final customers = ref.watch(activeCustomersProvider).valueOrNull;
    ref.watch(salesFormControllerProvider);

    String getCustomerName(SaleDto sale) {
      if (sale.customerName != null &&
          sale.customerName!.trim().isNotEmpty &&
          !sale.customerName!.startsWith('Customer #')) {
        return sale.customerName!.trim();
      }
      final matched = customers?.where((c) => c.id == sale.customerId).firstOrNull;
      if (matched != null && matched.customerName.isNotEmpty) {
        return matched.customerName;
      }
      return sale.customerId > 0 ? 'Customer #${sale.customerId}' : 'Retail Customer';
    }

    return Scaffold(
      appBar: AppTopBar(
        title: 'Sales & Invoicing',
        actions: [
          AppTopBarAddAction(
            tooltip: 'New Invoice',
            onPressed: () => context.push('/sales/new'),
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
                ref.invalidate(salesListProvider);
                ref.invalidate(activeCustomersProvider);
              },
              child: salesAsync.when(
                data: (allSales) {
                  final filtered = allSales.where((s) {
                    final custName = getCustomerName(s);
                    final matchesSearch = _search.isEmpty ||
                        s.invoiceNumber
                            .toLowerCase()
                            .contains(_search.toLowerCase()) ||
                        custName.toLowerCase().contains(_search.toLowerCase());
                    if (!matchesSearch) return false;

                    if (_filter == 'PENDING') {
                      return s.paymentStatus == 'PENDING' ||
                          s.paymentStatus == 'PARTIALLY_PAID';
                    }
                    if (_filter == 'PAID') return s.paymentStatus == 'PAID';
                    if (_filter == 'OVERDUE') return s.isOverdue;
                    return true;
                  }).toList();

                  final totalInvoiced =
                      allSales.fold(0.0, (sum, s) => sum + s.totalAmount);
                  final totalCollected =
                      allSales.fold(0.0, (sum, s) => sum + s.paidAmount);
                  final totalReceivable =
                      allSales.fold(0.0, (sum, s) => sum + s.outstandingBalance);

                  return Column(
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          color: SemanticColors.surface,
                          border: Border(
                            bottom: BorderSide(color: SemanticColors.border),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.md,
                          vertical: Spacing.sm,
                        ),
                        child: Row(
                          children: [
                            _MetricTile(
                              label: 'Invoiced',
                              value: '₹${totalInvoiced.toStringAsFixed(0)}',
                              color: SemanticColors.info,
                            ),
                            const SizedBox(width: Spacing.sm),
                            _MetricTile(
                              label: 'Collected',
                              value: '₹${totalCollected.toStringAsFixed(0)}',
                              color: SemanticColors.success,
                            ),
                            const SizedBox(width: Spacing.sm),
                            _MetricTile(
                              label: 'Receivable',
                              value: '₹${totalReceivable.toStringAsFixed(0)}',
                              color: SemanticColors.warning,
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Spacing.md,
                          Spacing.sm,
                          Spacing.md,
                          Spacing.xs,
                        ),
                        child: Column(
                          children: [
                            TextField(
                              decoration: InputDecoration(
                                hintText: 'Search invoice # or customer...',
                                prefixIcon: const Icon(Icons.search, size: 20),
                                filled: true,
                                fillColor: SemanticColors.surface,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(Radii.md),
                                  borderSide: const BorderSide(
                                    color: SemanticColors.border,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(Radii.md),
                                  borderSide: const BorderSide(
                                    color: SemanticColors.border,
                                  ),
                                ),
                              ),
                              onChanged: (v) =>
                                  setState(() => _search = v.trim()),
                            ),
                            const SizedBox(height: Spacing.xs),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _buildFilterChip('ALL', 'All'),
                                  _buildFilterChip('PENDING', 'Pending'),
                                  _buildFilterChip('PAID', 'Paid'),
                                  _buildFilterChip('OVERDUE', 'Overdue'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: filtered.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: [
                                  SizedBox(
                                    height:
                                        MediaQuery.of(context).size.height *
                                            0.42,
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: Spacing.lg,
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.receipt_long_outlined,
                                              size: 52,
                                              color: SemanticColors.textMuted,
                                            ),
                                            const SizedBox(height: Spacing.md),
                                            Text(
                                              allSales.isEmpty
                                                  ? 'No sales invoices yet'
                                                  : 'No invoices match your filter',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: FontSizes.body,
                                                color: SemanticColors.text,
                                              ),
                                            ),
                                            const SizedBox(height: Spacing.xs),
                                            Text(
                                              allSales.isEmpty
                                                  ? 'Tap + in the top bar to create your first sales invoice'
                                                  : 'Try clearing the search or switching filter tabs',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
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
                              )
                            : ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  Spacing.md,
                                  Spacing.xs,
                                  Spacing.md,
                                  Spacing.lg,
                                ),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: Spacing.sm),
                                itemBuilder: (ctx, index) {
                                  final sale = filtered[index];
                                  final isDeleting = _deletingId == sale.id;
                                  return _SaleCard(
                                    sale: sale,
                                    customerName: getCustomerName(sale),
                                    formattedDate: _formatDate(sale.saleDate),
                                    isDeleting: isDeleting,
                                    onTap: isDeleting
                                        ? null
                                        : () => context.push(
                                              '/sales/${sale.id}',
                                              extra: sale,
                                            ),
                                    onEditSwipe: () => context.push(
                                      '/sales/${sale.id}/edit',
                                      extra: sale,
                                    ),
                                    onDeleteHold: () => _confirmVoid(sale),
                                    onCollect: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              CustomerPaymentFormScreen(
                                            prefilledSale: sale,
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
                loading: () => const ShimmerList(itemCount: 8, cardHeight: 100),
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
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 48,
                                color: SemanticColors.danger,
                              ),
                              const SizedBox(height: Spacing.sm),
                              const Text(
                                'Failed to load sales invoices',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: FontSizes.body,
                                  color: SemanticColors.text,
                                ),
                              ),
                              const SizedBox(height: Spacing.xs),
                              Text(
                                '$err',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: SemanticColors.textMuted,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              FilledButton.icon(
                                onPressed: () =>
                                    ref.invalidate(salesListProvider),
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

  Widget _buildFilterChip(String code, String label) {
    final selected = _filter == code;
    return Padding(
      padding: const EdgeInsets.only(right: Spacing.xs),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: BrandColors.primary,
        backgroundColor: SemanticColors.surface,
        side: BorderSide(
          color: selected ? BrandColors.primary : SemanticColors.border,
        ),
        labelStyle: TextStyle(
          color: selected ? Colors.white : SemanticColors.text,
          fontSize: FontSizes.caption,
          fontWeight: FontWeight.w600,
        ),
        onSelected: (_) => setState(() => _filter = code),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: SemanticColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaleCard extends StatelessWidget {
  const _SaleCard({
    required this.sale,
    required this.customerName,
    required this.formattedDate,
    required this.isDeleting,
    required this.onTap,
    required this.onEditSwipe,
    required this.onDeleteHold,
    required this.onCollect,
  });

  final SaleDto sale;
  final String customerName;
  final String formattedDate;
  final bool isDeleting;
  final VoidCallback? onTap;
  final VoidCallback onEditSwipe;
  final VoidCallback onDeleteHold;
  final VoidCallback onCollect;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: isDeleting ? 0.55 : 1.0,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.md),
        child: Dismissible(
          key: ValueKey('sale_${sale.id}'),
          direction: isDeleting
              ? DismissDirection.none
              : DismissDirection.startToEnd,
          confirmDismiss: (_) async {
            onEditSwipe();
            return false;
          },
          background: Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
            color: BrandColors.primary,
            child: const Row(
              children: [
                Icon(Icons.edit_outlined, color: Colors.white, size: 20),
                SizedBox(width: Spacing.sm),
                Text(
                  'Edit Invoice',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          child: Material(
            color: SemanticColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.md),
              side: BorderSide(
                color: isDeleting
                    ? SemanticColors.danger.withValues(alpha: 0.4)
                    : SemanticColors.border,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              onLongPress: isDeleting ? null : onDeleteHold,
              child: Padding(
                padding: const EdgeInsets.all(Spacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: BrandColors.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(Radii.sm),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.receipt_long_outlined,
                            color: BrandColors.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: Spacing.md),
                        Expanded(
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
                                  _PaymentBadge(status: sale.paymentStatus),
                                  if (sale.isOverdue) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: SemanticColors.danger
                                            .withValues(alpha: 0.12),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: const Text(
                                        'OVERDUE',
                                        style: TextStyle(
                                          color: SemanticColors.danger,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                customerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: SemanticColors.textMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: Spacing.xs),
                        if (isDeleting)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: SemanticColors.danger,
                            ),
                          )
                        else
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: SemanticColors.textMuted,
                            size: 20,
                          ),
                      ],
                    ),
                    const SizedBox(height: Spacing.sm),
                    const Divider(height: 1, color: SemanticColors.border),
                    const SizedBox(height: Spacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 13,
                              color: SemanticColors.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              formattedDate,
                              style: const TextStyle(
                                fontSize: FontSizes.caption,
                                color: SemanticColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '₹${sale.totalAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: SemanticColors.text,
                          ),
                        ),
                      ],
                    ),
                    if (sale.outstandingBalance > 0) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Balance: ₹${sale.outstandingBalance.toStringAsFixed(2)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: FontSizes.caption,
                                color: SemanticColors.danger,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (!isDeleting) ...[
                            const SizedBox(width: Spacing.xs),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(
                                Icons.payments_outlined,
                                size: 14,
                                color: BrandColors.primary,
                              ),
                              label: const Text(
                                'Collect',
                                style: TextStyle(
                                  fontSize: FontSizes.caption,
                                  color: BrandColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: onCollect,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentBadge extends StatelessWidget {
  const _PaymentBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (status == 'PAID') {
      color = SemanticColors.success;
    } else if (status == 'PARTIALLY_PAID') {
      color = SemanticColors.warning;
    } else {
      color = SemanticColors.danger;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
