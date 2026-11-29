import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/sales/application/sales_providers.dart';
import 'package:durvaeco/features/sales/data/models/customer_payment_dto.dart';
import 'package:durvaeco/features/sales/presentation/screens/customer_payment_form_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CustomerPaymentReceiptScreen extends ConsumerWidget {
  const CustomerPaymentReceiptScreen({super.key, required this.paymentId});

  final int paymentId;

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  Future<void> _openEditForm(
    BuildContext context,
    WidgetRef ref,
    CustomerPaymentDto payment,
  ) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CustomerPaymentFormScreen(existingPayment: payment),
      ),
    );
    if (saved == true) {
      ref.invalidate(customerPaymentDetailProvider(paymentId));
      ref.invalidate(allCustomerPaymentsProvider);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CustomerPaymentDto payment,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Payment Receipt?'),
        content: Text(
          'Receipt "${payment.receiptNumber}" (₹${payment.amount.toStringAsFixed(2)}) '
          'will be permanently deleted and the linked invoice balance will be updated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SemanticColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Delete Receipt'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final result = await ref
        .read(customerPaymentRepositoryProvider)
        .deleteCustomerPayment(payment.id);
    if (!context.mounted) return;

    result.when(
      success: (_) {
        ref.invalidate(allCustomerPaymentsProvider);
        ref.invalidate(salesListProvider);
        ref.invalidate(salePaymentsProvider(payment.saleId));
        ref.invalidate(saleDetailProvider(payment.saleId));
        ref.invalidate(customerPaymentDetailProvider(payment.id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment receipt deleted'),
            backgroundColor: SemanticColors.success,
          ),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/sales/payments');
        }
      },
      failure: (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete receipt: ${err.message}'),
            backgroundColor: SemanticColors.danger,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentAsync = ref.watch(customerPaymentDetailProvider(paymentId));
    final customers = ref.watch(activeCustomersProvider).valueOrNull;
    final paymentMethods = ref.watch(activePaymentMethodsProvider).valueOrNull;
    final sales = ref.watch(salesListProvider).valueOrNull;
    final payment = paymentAsync.valueOrNull;

    return Scaffold(
      appBar: AppTopBar(
        title: payment?.receiptNumber.isNotEmpty == true
            ? payment!.receiptNumber
            : 'Receipt #$paymentId',
        actions: [
          if (payment != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Receipt',
              onPressed: () => _openEditForm(context, ref, payment),
            ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async =>
            ref.invalidate(customerPaymentDetailProvider(paymentId)),
        child: paymentAsync.when(
          loading: () => const _ReceiptShimmer(),
          error: (err, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.5,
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
                          'Failed to load payment receipt',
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
                          onPressed: () => ref.invalidate(
                              customerPaymentDetailProvider(paymentId)),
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
          data: (p) {
            final customerDisplay = (p.customerName != null &&
                    p.customerName!.isNotEmpty &&
                    !p.customerName!.startsWith('Customer #'))
                ? p.customerName!
                : (customers
                        ?.where((c) => c.id == p.customerId)
                        .firstOrNull
                        ?.customerName ??
                    'Customer #${p.customerId}');
            final invoiceDisplay = (p.invoiceNumber != null &&
                    p.invoiceNumber!.isNotEmpty)
                ? p.invoiceNumber!
                : (sales
                        ?.where((s) => s.id == p.saleId)
                        .firstOrNull
                        ?.invoiceNumber ??
                    'Invoice #${p.saleId}');
            final methodDisplay = (p.paymentMethodName != null &&
                    p.paymentMethodName!.isNotEmpty)
                ? p.paymentMethodName!
                : (paymentMethods
                        ?.where((m) => m.id == p.paymentMethodId)
                        .firstOrNull
                        ?.methodName ??
                    'Payment Method #${p.paymentMethodId}');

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
                  padding: const EdgeInsets.all(Spacing.lg),
                  decoration: BoxDecoration(
                    color: SemanticColors.surface,
                    borderRadius: BorderRadius.circular(Radii.md),
                    border: Border.all(color: SemanticColors.border),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: SemanticColors.success.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Icon(
                          Icons.check_circle_outline,
                          color: SemanticColors.success,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: Spacing.sm),
                      const Text(
                        'Payment Received',
                        style: TextStyle(
                          fontSize: 13,
                          color: SemanticColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '₹${p.amount.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: SemanticColors.text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Receipt: ${p.receiptNumber}',
                        style: const TextStyle(
                          fontSize: FontSizes.caption,
                          color: SemanticColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Spacing.md),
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
                      const Row(
                        children: [
                          Icon(
                            Icons.receipt_outlined,
                            size: 18,
                            color: BrandColors.primary,
                          ),
                          SizedBox(width: Spacing.xs),
                          Text(
                            'Transaction Details',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: SemanticColors.text,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Spacing.sm),
                      const Divider(height: 1, color: SemanticColors.border),
                      const SizedBox(height: Spacing.sm),
                      _DetailRow(
                        icon: Icons.person_outline,
                        label: 'Customer',
                        value: customerDisplay,
                      ),
                      const SizedBox(height: Spacing.sm),
                      _DetailRow(
                        icon: Icons.inventory_2_outlined,
                        label: 'Linked Invoice',
                        value: invoiceDisplay,
                      ),
                      const SizedBox(height: Spacing.sm),
                      _DetailRow(
                        icon: Icons.payments_outlined,
                        label: 'Payment Mode',
                        value: methodDisplay,
                      ),
                      const SizedBox(height: Spacing.sm),
                      _DetailRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Payment Date',
                        value: _formatDate(p.paymentDate),
                      ),
                      if (p.referenceNo != null &&
                          p.referenceNo!.trim().isNotEmpty) ...[
                        const SizedBox(height: Spacing.sm),
                        _DetailRow(
                          icon: Icons.confirmation_number_outlined,
                          label: 'Bank Reference #',
                          value: p.referenceNo!.trim(),
                        ),
                      ],
                      if (p.notes != null && p.notes!.trim().isNotEmpty) ...[
                        const SizedBox(height: Spacing.sm),
                        _DetailRow(
                          icon: Icons.notes_outlined,
                          label: 'Notes',
                          value: p.notes!.trim(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: payment == null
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
                    icon: const Icon(Icons.delete_outline, size: 20),
                    label: const Text(
                      'Delete Receipt',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: SemanticColors.danger,
                      side: const BorderSide(color: SemanticColors.danger),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                      ),
                    ),
                    onPressed: () => _confirmDelete(context, ref, payment),
                  ),
                ),
              ),
            ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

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
                style: const TextStyle(
                  fontSize: 14,
                  color: SemanticColors.text,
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

class _ReceiptShimmer extends StatelessWidget {
  const _ReceiptShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(Spacing.lg),
          decoration: BoxDecoration(
            color: SemanticColors.surface,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: SemanticColors.border),
          ),
          child: const Column(
            children: [
              ShimmerBox(width: 54, height: 54),
              SizedBox(height: Spacing.sm),
              ShimmerBox(width: 120, height: 14),
              SizedBox(height: Spacing.xs),
              ShimmerBox(width: 160, height: 28),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        Container(
          padding: const EdgeInsets.all(Spacing.md),
          decoration: BoxDecoration(
            color: SemanticColors.surface,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: SemanticColors.border),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: 140, height: 16),
              SizedBox(height: Spacing.md),
              ShimmerBox(width: double.infinity, height: 14),
              SizedBox(height: Spacing.sm),
              ShimmerBox(width: 220, height: 14),
            ],
          ),
        ),
      ],
    );
  }
}
