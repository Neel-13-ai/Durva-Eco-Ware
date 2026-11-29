import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/payment_method_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PaymentMethodDetailScreen extends ConsumerWidget {
  const PaymentMethodDetailScreen({super.key, required this.methodId});

  final int methodId;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    PaymentMethodDto method,
  ) async {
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

    if (confirmed != true || !context.mounted) return;

    final ok = await ref
        .read(paymentMethodFormControllerProvider.notifier)
        .delete(method.id);
    if (!context.mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment method deleted successfully'),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/partners/payment-methods');
      }
    } else {
      final err = ref.read(paymentMethodFormControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to delete payment method: ${err ?? "Unknown error"}',
          ),
          backgroundColor: SemanticColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final methodAsync = ref.watch(paymentMethodDetailProvider(methodId));
    final formState = ref.watch(paymentMethodFormControllerProvider);
    final method = methodAsync.valueOrNull;

    return Scaffold(
      appBar: AppTopBar(
        title: 'Payment Method Details',
        actions: [
          if (method != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Payment Method',
              onPressed: () => context.push(
                '/partners/payment-methods/$methodId/edit',
                extra: method,
              ),
            ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: methodAsync.when(
        loading: () => const _PaymentMethodDetailShimmer(),
        error: (err, _) => Center(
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
                  'Failed to load payment method',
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
                      ref.invalidate(paymentMethodDetailProvider(methodId)),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (m) {
          return ListView(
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
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: BrandColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(Radii.md),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.payments_outlined,
                        color: BrandColors.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.methodName,
                            style: const TextStyle(
                              fontSize: FontSizes.subtitle,
                              fontWeight: FontWeight.w700,
                              color: SemanticColors.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            m.isActive
                                ? 'Available in payment & receipt forms'
                                : 'Hidden from new payment entries',
                            style: const TextStyle(
                              fontSize: 13,
                              color: SemanticColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _StatusBadge(isActive: m.isActive),
                  ],
                ),
              ),
              const SizedBox(height: Spacing.md),
              _DetailSectionCard(
                title: 'Method Configuration',
                icon: Icons.tune_outlined,
                rows: [
                  _DetailRow(
                    icon: Icons.label_outline,
                    label: 'Method Name',
                    value: m.methodName,
                  ),
                  _DetailRow(
                    icon: Icons.verified_outlined,
                    label: 'Status',
                    value: m.isActive ? 'Active' : 'Inactive',
                  ),
                ],
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: method == null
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
                    onPressed: formState.isLoading
                        ? null
                        : () => _confirmDelete(context, ref, method),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: SemanticColors.danger,
                      side: const BorderSide(color: SemanticColors.danger),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                      ),
                    ),
                    icon: formState.isLoading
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
                      'Delete Payment Method',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _DetailSectionCard extends StatelessWidget {
  const _DetailSectionCard({
    required this.title,
    required this.icon,
    required this.rows,
  });

  final String title;
  final IconData icon;
  final List<_DetailRow> rows;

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
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: SemanticColors.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          const Divider(height: 1, color: SemanticColors.border),
          const SizedBox(height: Spacing.sm),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: Spacing.sm),
            rows[i],
          ],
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? SemanticColors.success : SemanticColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isActive ? 'Active' : 'Inactive',
        style: TextStyle(
          fontSize: FontSizes.caption,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _PaymentMethodDetailShimmer extends StatelessWidget {
  const _PaymentMethodDetailShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(Spacing.md),
          decoration: BoxDecoration(
            color: SemanticColors.surface,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: SemanticColors.border),
          ),
          child: const Row(
            children: [
              ShimmerBox(width: 52, height: 52),
              SizedBox(width: Spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 150, height: 18),
                    SizedBox(height: Spacing.xs),
                    ShimmerBox(width: 190, height: 14),
                  ],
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
