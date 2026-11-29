import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/customer_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CustomerListScreen extends ConsumerWidget {
  const CustomerListScreen({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CustomerDto customer,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Customer'),
        content: Text(
          'Are you sure you want to delete "${customer.customerName}"? '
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
        .read(customerFormControllerProvider.notifier)
        .delete(customer.id);
    if (!context.mounted) return;

    final errState = ref.read(customerFormControllerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Customer deleted successfully'
              : 'Failed to delete customer: ${errState.error ?? "Unknown error"}',
        ),
        backgroundColor: ok ? SemanticColors.success : SemanticColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customersAsync = ref.watch(customersListProvider);

    return Scaffold(
      appBar: AppTopBar(
        title: 'Customers Master',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Add Customer',
            onPressed: () => context.push('/partners/customers/new'),
          ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async => ref.invalidate(customersListProvider),
        child: customersAsync.when(
          data: (customers) {
            if (customers.isEmpty) {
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
                              Icons.people_outline,
                              size: 56,
                              color: SemanticColors.textMuted,
                            ),
                            SizedBox(height: Spacing.md),
                            Text(
                              'No customers registered',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: FontSizes.body,
                                color: SemanticColors.text,
                              ),
                            ),
                            SizedBox(height: Spacing.xs),
                            Text(
                              'Tap + in the top bar to register your buyers & distributors',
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
              itemCount: customers.length,
              separatorBuilder: (_, __) => const SizedBox(height: Spacing.sm),
              itemBuilder: (context, index) {
                final customer = customers[index];
                return _CustomerCard(
                  customer: customer,
                  onTap: () => context.push('/partners/customers/${customer.id}'),
                  onEditSwipe: () =>
                      context.push('/partners/customers/${customer.id}/edit'),
                  onDeleteHold: () => _confirmDelete(context, ref, customer),
                );
              },
            );
          },
          loading: () => const ShimmerList(itemCount: 8, cardHeight: 88),
          error: (err, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.55,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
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
                          'Failed to load customers',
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
                          onPressed: () => ref.invalidate(customersListProvider),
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

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.customer,
    required this.onTap,
    required this.onEditSwipe,
    required this.onDeleteHold,
  });

  final CustomerDto customer;
  final VoidCallback onTap;
  final VoidCallback onEditSwipe;
  final VoidCallback onDeleteHold;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'C';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasPhone = customer.phone != null && customer.phone!.trim().isNotEmpty;
    final hasCity = customer.city != null && customer.city!.trim().isNotEmpty;
    final hasCompany =
        customer.companyName != null && customer.companyName!.trim().isNotEmpty;
    final subtitleParts = <String>[
      customer.customerCode,
      if (hasCompany) customer.companyName!.trim(),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.md),
      child: Dismissible(
        key: ValueKey('customer_${customer.id}'),
        direction: DismissDirection.startToEnd,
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
                'Edit Customer',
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
            side: const BorderSide(color: SemanticColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onDeleteHold,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.md,
                vertical: 12,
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
                    child: Text(
                      _initials(customer.customerName),
                      style: const TextStyle(
                        color: BrandColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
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
                                customer.customerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: SemanticColors.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: Spacing.xs),
                            _StatusBadge(isActive: customer.isActive),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitleParts.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: FontSizes.caption,
                            color: SemanticColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (hasPhone || hasCity || customer.creditLimit > 0) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: Spacing.md,
                            runSpacing: 4,
                            children: [
                              if (hasPhone)
                                _MetaChip(
                                  icon: Icons.phone_outlined,
                                  label: customer.phone!.trim(),
                                ),
                              if (hasCity)
                                _MetaChip(
                                  icon: Icons.location_on_outlined,
                                  label: customer.city!.trim(),
                                ),
                              if (customer.creditLimit > 0)
                                _MetaChip(
                                  icon: Icons.account_balance_wallet_outlined,
                                  label: 'Limit ${customer.creditLimit.toStringAsFixed(0)}',
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: Spacing.xs),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: SemanticColors.textMuted),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: FontSizes.caption,
            color: SemanticColors.textMuted,
          ),
        ),
      ],
    );
  }
}
