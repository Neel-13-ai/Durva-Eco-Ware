import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/customer_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({super.key, required this.customerId});

  final int customerId;

  void _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CustomerDto customer,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Customer'),
        content: Text(
          'Are you sure you want to delete "${customer.customerName}" (${customer.customerCode})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SemanticColors.danger),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final ok = await ref
                  .read(customerFormControllerProvider.notifier)
                  .delete(customer.id);
              if (!context.mounted) return;
              if (ok) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Customer "${customer.customerName}" deleted successfully.',
                    ),
                    backgroundColor: SemanticColors.success,
                  ),
                );
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/partners/customers');
                }
              } else {
                final err = ref.read(customerFormControllerProvider).error;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Failed to delete customer: $err'),
                    backgroundColor: SemanticColors.danger,
                  ),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(customerDetailProvider(customerId));
    final formState = ref.watch(customerFormControllerProvider);
    final loaded = detailAsync.valueOrNull;

    return Scaffold(
      appBar: AppTopBar(
        title: 'Customer Details',
        actions: [
          if (loaded != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Customer',
              onPressed: formState.isLoading
                  ? null
                  : () => context.push('/partners/customers/${loaded.id}/edit'),
            ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      bottomNavigationBar: loaded == null
          ? null
          : Container(
              padding: const EdgeInsets.all(Spacing.md),
              decoration: const BoxDecoration(
                color: SemanticColors.surface,
                border: Border(top: BorderSide(color: SemanticColors.border)),
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: formState.isLoading
                        ? null
                        : () => _confirmDelete(context, ref, loaded),
                    icon: const Icon(
                      Icons.delete_outline,
                      color: SemanticColors.danger,
                    ),
                    label: const Text(
                      'Delete Customer',
                      style: TextStyle(
                        color: SemanticColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                      ),
                    ),
                  ),
                ),
              ),
            ),
      body: SafeArea(
        child: RefreshIndicator(
          color: BrandColors.primary,
          onRefresh: () async => ref.invalidate(customerDetailProvider(customerId)),
          child: detailAsync.when(
            data: (customer) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(Spacing.md),
              children: [
                _HeaderCard(customer: customer),
                const SizedBox(height: Spacing.md),
                _DetailSection(
                  title: 'Contact Information',
                  rows: [
                    _DetailRow(
                      icon: Icons.business_outlined,
                      label: 'Company Name',
                      value: customer.companyName,
                    ),
                    _DetailRow(
                      icon: Icons.person_outline,
                      label: 'Contact Person',
                      value: customer.contactPerson,
                    ),
                    _DetailRow(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: customer.phone,
                    ),
                    _DetailRow(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: customer.email,
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.md),
                _DetailSection(
                  title: 'Address & Tax',
                  rows: [
                    _DetailRow(
                      icon: Icons.location_on_outlined,
                      label: 'Address',
                      value: customer.address,
                    ),
                    _DetailRow(
                      icon: Icons.location_city_outlined,
                      label: 'City / State',
                      value: [
                        if (customer.city != null && customer.city!.isNotEmpty)
                          customer.city!,
                        if (customer.state != null && customer.state!.isNotEmpty)
                          customer.state!,
                        if (customer.zipCode != null &&
                            customer.zipCode!.isNotEmpty)
                          customer.zipCode!,
                      ].join(', '),
                    ),
                    _DetailRow(
                      icon: Icons.receipt_long_outlined,
                      label: 'GSTIN / Tax ID',
                      value: customer.taxNumber,
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.md),
                _DetailSection(
                  title: 'Commercial Terms',
                  rows: [
                    _DetailRow(
                      icon: Icons.credit_score_outlined,
                      label: 'Credit Limit',
                      value: '₹${customer.creditLimit.toStringAsFixed(2)}',
                    ),
                    _DetailRow(
                      icon: Icons.account_balance_wallet_outlined,
                      label: 'Opening Balance',
                      value: '₹${customer.openingBalance.toStringAsFixed(2)}',
                    ),
                  ],
                ),
              ],
            ),
            loading: () => const _CustomerDetailShimmer(),
            error: (err, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.5,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(Spacing.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline,
                              size: 48, color: SemanticColors.danger),
                          const SizedBox(height: Spacing.sm),
                          Text(
                            err.toString().replaceFirst('Exception: ', ''),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: SemanticColors.danger),
                          ),
                          const SizedBox(height: Spacing.md),
                          FilledButton.icon(
                            onPressed: () => ref
                                .invalidate(customerDetailProvider(customerId)),
                            icon: const Icon(Icons.refresh),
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
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.customer});

  final CustomerDto customer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SemanticColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: BrandColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.people_outline,
              color: BrandColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customer.customerName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: SemanticColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: BrandColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      child: Text(
                        customer.customerCode,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: BrandColors.primary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: customer.isActive
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      child: Text(
                        customer.isActive ? 'Active' : 'Inactive',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: customer.isActive
                              ? SemanticColors.success
                              : SemanticColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.rows});

  final String title;
  final List<_DetailRow> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SemanticColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: SemanticColors.textMuted,
            ),
          ),
          const SizedBox(height: Spacing.sm),
          ...rows,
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
  final String? value;

  @override
  Widget build(BuildContext context) {
    final display = (value != null && value!.trim().isNotEmpty)
        ? value!.trim()
        : 'Not provided';
    final isEmpty = value == null || value!.trim().isEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: SemanticColors.textMuted),
          const SizedBox(width: 10),
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: SemanticColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              display,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isEmpty ? FontWeight.w400 : FontWeight.w500,
                color: isEmpty
                    ? const Color(0xFF94A3B8)
                    : SemanticColors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerDetailShimmer extends StatelessWidget {
  const _CustomerDetailShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(Spacing.md),
          decoration: BoxDecoration(
            color: SemanticColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SemanticColors.border),
          ),
          child: AppShimmer(
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 180,
                        height: 18,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            width: 72,
                            height: 20,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(Radii.sm),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 56,
                            height: 20,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(Radii.sm),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Spacing.md),
        const _SectionShimmer(rowCount: 4),
        const SizedBox(height: Spacing.md),
        const _SectionShimmer(rowCount: 3),
        const SizedBox(height: Spacing.md),
        const _SectionShimmer(rowCount: 2),
      ],
    );
  }
}

class _SectionShimmer extends StatelessWidget {
  const _SectionShimmer({required this.rowCount});

  final int rowCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SemanticColors.border),
      ),
      child: AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 130,
              height: 14,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: Spacing.sm),
            ...List.generate(
              rowCount,
              (_) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 90,
                      height: 13,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
