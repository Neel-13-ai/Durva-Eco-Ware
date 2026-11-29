import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/masters/application/providers/master_providers.dart';
import 'package:durvaeco/features/masters/data/models/warehouse_dto.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/customer_dto.dart';
import 'package:durvaeco/features/sales/application/sales_form_controller.dart';
import 'package:durvaeco/features/sales/application/sales_providers.dart';
import 'package:durvaeco/features/sales/data/models/customer_payment_dto.dart';
import 'package:durvaeco/features/sales/data/models/sale_dto.dart';
import 'package:durvaeco/features/sales/presentation/screens/customer_payment_form_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class SalesDetailScreen extends ConsumerWidget {
  const SalesDetailScreen({
    super.key,
    required this.saleId,
    this.initialSale,
  });

  final int saleId;
  final SaleDto? initialSale;

  Future<void> _confirmVoid(
    BuildContext context,
    WidgetRef ref,
    SaleDto sale,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Invoice?'),
        content: Text(
          'Invoice "${sale.invoiceNumber}" will be permanently deleted and '
          'inventory allocations will be released. This action cannot be undone.',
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

    if (confirmed != true || !context.mounted) return;

    final ok =
        await ref.read(salesFormControllerProvider.notifier).deleteSale(saleId);
    if (!context.mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invoice deleted successfully'),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/sales');
      }
    } else {
      final failure = ref.read(salesFormControllerProvider).failure;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to delete invoice: ${failure?.message ?? "Unknown error"}',
          ),
          backgroundColor: SemanticColors.danger,
        ),
      );
    }
  }

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saleAsync = ref.watch(saleDetailProvider(saleId));
    final paymentsAsync = ref.watch(salePaymentsProvider(saleId));
    final customers = ref.watch(activeCustomersProvider).valueOrNull;
    final warehouses = ref.watch(activeWarehousesProvider).valueOrNull;
    final formState = ref.watch(salesFormControllerProvider);
    final sale = saleAsync.valueOrNull ?? initialSale;
    final isSubmitting = formState.formStatus == SalesFormStatus.submitting;

    return Scaffold(
      appBar: AppTopBar(
        title: sale?.invoiceNumber.isNotEmpty == true
            ? sale!.invoiceNumber
            : 'Invoice #$saleId',
        actions: [
          if (sale != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Invoice',
              onPressed: () =>
                  context.push('/sales/$saleId/edit', extra: sale),
            ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async {
          ref.invalidate(saleDetailProvider(saleId));
          ref.invalidate(salePaymentsProvider(saleId));
          ref.invalidate(activeCustomersProvider);
          ref.invalidate(activeWarehousesProvider);
        },
        child: sale != null
            ? _buildContent(
                context,
                ref,
                sale,
                paymentsAsync,
                customers,
                warehouses,
              )
            : saleAsync.when(
                loading: () => const _SalesDetailShimmer(),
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
                                'Failed to load invoice',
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
                                    ref.invalidate(saleDetailProvider(saleId)),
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
                data: (loadedSale) => _buildContent(
                  context,
                  ref,
                  loadedSale,
                  paymentsAsync,
                  customers,
                  warehouses,
                ),
              ),
      ),
      bottomNavigationBar: sale == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.md,
                  Spacing.sm,
                  Spacing.md,
                  Spacing.md,
                ),
                decoration: const BoxDecoration(
                  color: SemanticColors.surface,
                  border: Border(top: BorderSide(color: SemanticColors.border)),
                ),
                child: SizedBox(
                  height: 48,
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: isSubmitting
                        ? null
                        : () => _confirmVoid(context, ref, sale),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: SemanticColors.danger,
                      side: const BorderSide(color: SemanticColors.danger),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                      ),
                    ),
                    icon: isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: SemanticColors.danger,
                            ),
                          )
                        : const Icon(Icons.delete_outline, size: 20),
                    label: const Text(
                      'Delete Invoice',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    SaleDto sale,
    AsyncValue<List<CustomerPaymentDto>> paymentsAsync,
    List<CustomerDto>? customers,
    List<WarehouseDto>? warehouses,
  ) {
    final customerDisplay = (sale.customerName != null &&
            sale.customerName!.isNotEmpty &&
            !sale.customerName!.startsWith('Customer #'))
        ? sale.customerName!
        : (customers?.where((c) => c.id == sale.customerId).firstOrNull?.customerName ??
            (sale.customerId > 0
                ? 'Customer #${sale.customerId}'
                : 'Retail Customer'));

    final warehouseDisplay = (sale.warehouseName != null &&
            sale.warehouseName!.isNotEmpty &&
            !sale.warehouseName!.startsWith('Warehouse #'))
        ? sale.warehouseName!
        : (warehouses?.where((w) => w.id == sale.warehouseId).firstOrNull?.name ??
            (sale.warehouseId > 0
                ? 'Warehouse #${sale.warehouseId}'
                : 'Main Warehouse'));

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.md,
        Spacing.md,
        Spacing.lg,
      ),
      children: [
        Container(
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
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: FontSizes.subtitle,
                        color: SemanticColors.text,
                      ),
                    ),
                  ),
                  _StatusBadge(status: sale.status),
                  const SizedBox(width: Spacing.xs),
                  _PaymentBadge(status: sale.paymentStatus),
                ],
              ),
              const SizedBox(height: Spacing.md),
              const Divider(height: 1, color: SemanticColors.border),
              const SizedBox(height: Spacing.md),
              _DetailRow(
                icon: Icons.person_outline,
                label: 'Customer',
                value: customerDisplay,
              ),
              const SizedBox(height: Spacing.sm),
              _DetailRow(
                icon: Icons.warehouse_outlined,
                label: 'Dispatch Warehouse',
                value: warehouseDisplay,
              ),
              const SizedBox(height: Spacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _DetailRow(
                      icon: Icons.calendar_today_outlined,
                      label: 'Sale Date',
                      value: _formatDate(sale.saleDate),
                    ),
                  ),
                  if (sale.dueDate != null) ...[
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: _DetailRow(
                        icon: Icons.event_outlined,
                        label: 'Due Date',
                        value: _formatDate(sale.dueDate!),
                        valueColor: sale.isOverdue
                            ? SemanticColors.danger
                            : SemanticColors.text,
                      ),
                    ),
                  ],
                ],
              ),
              if (sale.notes != null && sale.notes!.trim().isNotEmpty) ...[
                const SizedBox(height: Spacing.sm),
                _DetailRow(
                  icon: Icons.notes_outlined,
                  label: 'Notes',
                  value: sale.notes!.trim(),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        _SectionCard(
          title: 'Invoice Items',
          icon: Icons.inventory_2_outlined,
          child: sale.items.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: Spacing.sm),
                  child: Text(
                    'No line items found.',
                    style: TextStyle(color: SemanticColors.textMuted),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < sale.items.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 20, color: SemanticColors.border),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sale.items[i].productName ??
                                      'Product #${sale.items[i].productId}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: SemanticColors.text,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Qty: ${sale.items[i].quantity} · Rate: ₹${sale.items[i].unitPrice.toStringAsFixed(2)} · Tax: ₹${sale.items[i].tax.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: FontSizes.caption,
                                    color: SemanticColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: Spacing.sm),
                          Text(
                            '₹${sale.items[i].lineTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: SemanticColors.text,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: Spacing.md),
        _SectionCard(
          title: 'Valuation Summary',
          icon: Icons.calculate_outlined,
          child: Column(
            children: [
              _SummaryRow('Subtotal', '₹${sale.subtotal.toStringAsFixed(2)}'),
              const SizedBox(height: 6),
              _SummaryRow('Discount', '- ₹${sale.discount.toStringAsFixed(2)}'),
              const SizedBox(height: 6),
              _SummaryRow('Tax', '+ ₹${sale.tax.toStringAsFixed(2)}'),
              const SizedBox(height: 6),
              _SummaryRow(
                'Transport Charge',
                '+ ₹${sale.transportCharge.toStringAsFixed(2)}',
              ),
              const Divider(height: 20, color: SemanticColors.border),
              _SummaryRow(
                'Total Invoice Value',
                '₹${sale.totalAmount.toStringAsFixed(2)}',
                isBold: true,
              ),
              const SizedBox(height: 6),
              _SummaryRow(
                'Paid Amount',
                '₹${sale.paidAmount.toStringAsFixed(2)}',
                color: SemanticColors.success,
              ),
              const SizedBox(height: 6),
              _SummaryRow(
                'Outstanding Balance',
                '₹${sale.outstandingBalance.toStringAsFixed(2)}',
                color: sale.outstandingBalance > 0
                    ? SemanticColors.danger
                    : SemanticColors.success,
                isBold: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        _SectionCard(
          title: 'Payment History',
          icon: Icons.payments_outlined,
          trailing: sale.outstandingBalance > 0
              ? FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            CustomerPaymentFormScreen(prefilledSale: sale),
                      ),
                    );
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
                  icon: const Icon(Icons.payment, size: 16),
                  label: const Text('Record Payment', style: TextStyle(fontSize: 12)),
                )
              : null,
          child: paymentsAsync.when(
            data: (payments) {
              if (payments.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: Spacing.sm),
                  child: Text(
                    'No payments recorded yet for this invoice.',
                    style: TextStyle(color: SemanticColors.textMuted),
                  ),
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < payments.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 16, color: SemanticColors.border),
                    InkWell(
                      onTap: () =>
                          context.push('/sales/payments/${payments[i].id}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: SemanticColors.success
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(Radii.sm),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.check,
                                size: 18,
                                color: SemanticColors.success,
                              ),
                            ),
                            const SizedBox(width: Spacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    payments[i].receiptNumber,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: SemanticColors.text,
                                    ),
                                  ),
                                  Text(
                                    '${_formatDate(payments[i].paymentDate)} · ${payments[i].paymentMethodName ?? "Payment"}',
                                    style: const TextStyle(
                                      fontSize: FontSizes.caption,
                                      color: SemanticColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '₹${payments[i].amount.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: SemanticColors.success,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: SemanticColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
            loading: () => const ShimmerCard(height: 56),
            error: (err, _) => Text('Error loading payments: $err'),
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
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
              Icon(icon, size: 18, color: BrandColors.primary),
              const SizedBox(width: Spacing.xs),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: SemanticColors.text,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: Spacing.sm),
          const Divider(height: 1, color: SemanticColors.border),
          const SizedBox(height: Spacing.sm),
          child,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: SemanticColors.textMuted),
        ),
        const SizedBox(width: Spacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: FontSizes.caption,
                  color: SemanticColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  color: valueColor ?? SemanticColors.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(
    this.label,
    this.value, {
    this.isBold = false,
    this.color,
  });

  final String label;
  final String value;
  final bool isBold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            color: color ?? SemanticColors.textMuted,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 16 : 14,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            color: color ?? SemanticColors.text,
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (status == 'CANCELLED') {
      color = SemanticColors.danger;
    } else if (status == 'DRAFT') {
      color = SemanticColors.warning;
    } else {
      color = SemanticColors.success;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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

class _SalesDetailShimmer extends StatelessWidget {
  const _SalesDetailShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(Spacing.md),
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(height: Spacing.md),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(Spacing.md),
        decoration: BoxDecoration(
          color: SemanticColors.surface,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: SemanticColors.border),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerBox(width: 150, height: 18),
            SizedBox(height: Spacing.md),
            ShimmerBox(width: double.infinity, height: 14),
            SizedBox(height: Spacing.sm),
            ShimmerBox(width: 220, height: 14),
          ],
        ),
      ),
    );
  }
}
