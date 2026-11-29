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

class CustomerPaymentListScreen extends ConsumerStatefulWidget {
  const CustomerPaymentListScreen({super.key});

  @override
  ConsumerState<CustomerPaymentListScreen> createState() =>
      _CustomerPaymentListScreenState();
}

class _CustomerPaymentListScreenState
    extends ConsumerState<CustomerPaymentListScreen> {
  String _search = '';
  int? _deletingId;

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  Future<void> _showEditDialog(CustomerPaymentDto payment) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CustomerPaymentFormScreen(existingPayment: payment),
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(allCustomerPaymentsProvider);
    }
  }

  Future<void> _confirmVoid(CustomerPaymentDto payment) async {
    if (_deletingId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Payment Receipt?'),
        content: Text(
          'Delete receipt "${payment.receiptNumber}" '
          '(₹${payment.amount.toStringAsFixed(2)})? '
          'The linked invoice balance will be updated.',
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
            child: const Text('Delete Receipt'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = payment.id);
    final res = await ref
        .read(customerPaymentRepositoryProvider)
        .deleteCustomerPayment(payment.id);

    var ok = false;
    String? errorMsg;
    res.when(
      success: (_) => ok = true,
      failure: (f) => errorMsg = f.message,
    );

    if (ok && mounted) {
      ref.invalidate(salePaymentsProvider(payment.saleId));
      ref.invalidate(saleDetailProvider(payment.saleId));
      try {
        final _ = await ref.refresh(allCustomerPaymentsProvider.future);
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() => _deletingId = null);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Payment voided successfully'
              : 'Failed to void payment: ${errorMsg ?? "Unknown error"}',
        ),
        backgroundColor: ok ? SemanticColors.success : SemanticColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paymentsAsync = ref.watch(allCustomerPaymentsProvider);
    final customers = ref.watch(activeCustomersProvider).valueOrNull;

    String getCustomerName(CustomerPaymentDto payment) {
      if (payment.customerName != null &&
          payment.customerName!.trim().isNotEmpty &&
          !payment.customerName!.startsWith('Customer #')) {
        return payment.customerName!.trim();
      }
      final matched =
          customers?.where((c) => c.id == payment.customerId).firstOrNull;
      if (matched != null && matched.customerName.isNotEmpty) {
        return matched.customerName;
      }
      return 'Customer #${payment.customerId}';
    }

    return Scaffold(
      appBar: AppTopBar(
        title: 'Customer Payments',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Record Payment',
            onPressed: () => context.push('/sales/payments/new'),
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
          Container(
            color: SemanticColors.surface,
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.sm,
              Spacing.md,
              Spacing.sm,
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search receipt #, customer, or invoice...',
                prefixIcon: const Icon(Icons.search, size: 20),
                filled: true,
                fillColor: SemanticColors.background,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(Radii.md),
                  borderSide: const BorderSide(color: SemanticColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(Radii.md),
                  borderSide: const BorderSide(color: SemanticColors.border),
                ),
              ),
              onChanged: (v) =>
                  setState(() => _search = v.trim().toLowerCase()),
            ),
          ),
          const Divider(height: 1, color: SemanticColors.border),
          Expanded(
            child: RefreshIndicator(
              color: BrandColors.primary,
              onRefresh: () async => ref.invalidate(allCustomerPaymentsProvider),
              child: paymentsAsync.when(
                data: (payments) {
                  final filtered = payments.where((p) {
                    if (_search.isEmpty) return true;
                    final matchReceipt =
                        p.receiptNumber.toLowerCase().contains(_search);
                    final matchCustomer =
                        getCustomerName(p).toLowerCase().contains(_search);
                    final matchInvoice =
                        p.invoiceNumber?.toLowerCase().contains(_search) ??
                            false;
                    return matchReceipt || matchCustomer || matchInvoice;
                  }).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.5,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Spacing.lg,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.payments_outlined,
                                    size: 52,
                                    color: SemanticColors.textMuted,
                                  ),
                                  const SizedBox(height: Spacing.md),
                                  Text(
                                    payments.isEmpty
                                        ? 'No customer payments yet'
                                        : 'No payments match your search',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: FontSizes.body,
                                      color: SemanticColors.text,
                                    ),
                                  ),
                                  const SizedBox(height: Spacing.xs),
                                  Text(
                                    payments.isEmpty
                                        ? 'Tap + in the top bar to record a customer receipt'
                                        : 'Try clearing or changing your search query',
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
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: Spacing.sm),
                    itemBuilder: (ctx, index) {
                      final payment = filtered[index];
                      final isDeleting = _deletingId == payment.id;
                      return _PaymentCard(
                        payment: payment,
                        customerName: getCustomerName(payment),
                        formattedDate: _formatDate(payment.paymentDate),
                        isDeleting: isDeleting,
                        onTap: isDeleting
                            ? null
                            : () => context.push('/sales/payments/${payment.id}'),
                        onEditSwipe: () => _showEditDialog(payment),
                        onDeleteHold: () => _confirmVoid(payment),
                      );
                    },
                  );
                },
                loading: () => const ShimmerList(itemCount: 8, cardHeight: 84),
                error: (err, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.5,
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
                                'Failed to load payments',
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
                                    ref.invalidate(allCustomerPaymentsProvider),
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

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.payment,
    required this.customerName,
    required this.formattedDate,
    required this.isDeleting,
    required this.onTap,
    required this.onEditSwipe,
    required this.onDeleteHold,
  });

  final CustomerPaymentDto payment;
  final String customerName;
  final String formattedDate;
  final bool isDeleting;
  final VoidCallback? onTap;
  final VoidCallback onEditSwipe;
  final VoidCallback onDeleteHold;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: isDeleting ? 0.55 : 1.0,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.md),
        child: Dismissible(
          key: ValueKey('cust_payment_${payment.id}'),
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
                  'Edit Receipt',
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
                            color: SemanticColors.success.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(Radii.sm),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.receipt_long_outlined,
                            color: SemanticColors.success,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: Spacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                payment.receiptNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: SemanticColors.text,
                                ),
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
                        const SizedBox(width: Spacing.sm),
                        Text(
                          '₹${payment.amount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: SemanticColors.success,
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
                        Expanded(
                          child: Text(
                            isDeleting
                                ? 'Deleting receipt...'
                                : '${payment.invoiceNumber ?? "Invoice #${payment.saleId}"} · ${payment.paymentMethodName ?? "Payment"}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.caption,
                              color: isDeleting
                                  ? SemanticColors.danger
                                  : SemanticColors.textMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: Spacing.sm),
                        Text(
                          formattedDate,
                          style: const TextStyle(
                            fontSize: FontSizes.caption,
                            color: SemanticColors.textMuted,
                          ),
                        ),
                      ],
                    ),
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
