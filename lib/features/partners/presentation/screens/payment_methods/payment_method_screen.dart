import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/payment_method_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PaymentMethodScreen extends ConsumerStatefulWidget {
  const PaymentMethodScreen({super.key});

  @override
  ConsumerState<PaymentMethodScreen> createState() =>
      _PaymentMethodScreenState();
}

class _PaymentMethodScreenState extends ConsumerState<PaymentMethodScreen> {
  int? _deletingId;

  Future<void> _confirmDelete(PaymentMethodDto method) async {
    if (_deletingId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Payment Method'),
        content: Text(
          'Are you sure you want to delete "${method.methodName}"? '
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = method.id);
    final ok = await ref
        .read(paymentMethodFormControllerProvider.notifier)
        .delete(method.id);

    if (ok && mounted) {
      try {
        final _ = await ref.refresh(paymentMethodsListProvider.future);
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() => _deletingId = null);

    final errState = ref.read(paymentMethodFormControllerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Payment method "${method.methodName}" deleted successfully'
              : 'Failed to delete payment method: ${errState.error ?? "Unknown error"}',
        ),
        backgroundColor: ok ? SemanticColors.success : SemanticColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final methodsAsync = ref.watch(paymentMethodsListProvider);
    ref.watch(paymentMethodFormControllerProvider);

    return Scaffold(
      appBar: AppTopBar(
        title: 'Payment Methods Master',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Add Payment Method',
            onPressed: () => context.push('/partners/payment-methods/new'),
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
              onRefresh: () async => ref.invalidate(paymentMethodsListProvider),
              child: methodsAsync.when(
                data: (methods) {
                  if (methods.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.55,
                          child: const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: Spacing.lg,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.payments_outlined,
                                    size: 56,
                                    color: SemanticColors.textMuted,
                                  ),
                                  SizedBox(height: Spacing.md),
                                  Text(
                                    'No payment methods configured',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: FontSizes.body,
                                      color: SemanticColors.text,
                                    ),
                                  ),
                                  SizedBox(height: Spacing.xs),
                                  Text(
                                    'Tap + in the top bar to add Cash, UPI, Bank Transfer, or Cheque',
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
                    itemCount: methods.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: Spacing.sm),
                    itemBuilder: (context, index) {
                      final method = methods[index];
                      final isDeleting = _deletingId == method.id;
                      return _PaymentMethodCard(
                        method: method,
                        isDeleting: isDeleting,
                        onTap: isDeleting
                            ? null
                            : () => context.push(
                                  '/partners/payment-methods/${method.id}',
                                ),
                        onEditSwipe: () => context.push(
                          '/partners/payment-methods/${method.id}/edit',
                          extra: method,
                        ),
                        onDeleteHold: () => _confirmDelete(method),
                      );
                    },
                  );
                },
                loading: () => const ShimmerList(itemCount: 8, cardHeight: 76),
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
                                'Failed to load payment methods',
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
                                    ref.invalidate(paymentMethodsListProvider),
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

class _PaymentMethodCard extends StatelessWidget {
  const _PaymentMethodCard({
    required this.method,
    required this.isDeleting,
    required this.onTap,
    required this.onEditSwipe,
    required this.onDeleteHold,
  });

  final PaymentMethodDto method;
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
          key: ValueKey('payment_method_${method.id}'),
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
                  'Edit Payment Method',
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
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                  vertical: 14,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: BrandColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.payments_outlined,
                        color: BrandColors.primary,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            method.methodName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: SemanticColors.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isDeleting
                                ? 'Deleting...'
                                : method.isActive
                                    ? 'Enabled for receipts & payouts'
                                    : 'Disabled for new entries',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.caption,
                              color: isDeleting
                                  ? SemanticColors.danger
                                  : SemanticColors.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    _StatusBadge(isActive: method.isActive),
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? SemanticColors.success : SemanticColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isActive ? 'Active' : 'Inactive',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
