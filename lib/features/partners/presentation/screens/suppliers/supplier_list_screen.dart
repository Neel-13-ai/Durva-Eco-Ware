import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/supplier_dto.dart';

class SupplierListScreen extends ConsumerWidget {
  const SupplierListScreen({super.key});

  void _confirmDelete(BuildContext context, WidgetRef ref, SupplierDto supplier) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Supplier'),
        content: Text(
          'Are you sure you want to delete supplier "${supplier.supplierName}" (${supplier.supplierCode})?',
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
                  .read(supplierFormControllerProvider.notifier)
                  .delete(supplier.id);
              if (context.mounted) {
                if (ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Supplier "${supplier.supplierName}" deleted successfully.',
                      ),
                      backgroundColor: SemanticColors.success,
                    ),
                  );
                } else {
                  final err = ref.read(supplierFormControllerProvider).error;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to delete supplier: $err'),
                      backgroundColor: SemanticColors.danger,
                    ),
                  );
                }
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
    final suppliersAsync = ref.watch(suppliersListProvider);

    return Scaffold(
      appBar: AppTopBar(
        title: 'Suppliers Master',
        actions: [
          AppTopBarAddAction(
            onPressed: () => context.push('/partners/suppliers/new'),
            tooltip: 'Add Supplier',
          ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async => ref.invalidate(suppliersListProvider),
        child: suppliersAsync.when(
          data: (suppliers) {
            if (suppliers.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.5,
                    child: const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: Spacing.lg),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.storefront_outlined,
                                size: 64, color: Color(0xFF94A3B8)),
                            SizedBox(height: Spacing.md),
                            Text(
                              'No suppliers registered',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Tap + in the top bar to add your first supplier',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: SemanticColors.textMuted, fontSize: 13),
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
              padding: const EdgeInsets.all(Spacing.md),
              itemCount: suppliers.length,
              separatorBuilder: (_, __) => const SizedBox(height: Spacing.sm),
              itemBuilder: (context, index) {
                final s = suppliers[index];
                return _SupplierCard(
                  supplier: s,
                  onTap: () => context.push('/partners/suppliers/${s.id}'),
                  onEditSwipe: () =>
                      context.push('/partners/suppliers/${s.id}/edit'),
                  onDeleteHold: () => _confirmDelete(context, ref, s),
                );
              },
            );
          },
          loading: () => const ShimmerList(itemCount: 8, cardHeight: 80),
          error: (err, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.5,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.md),
                    child: Text(
                      'Error: $err',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: SemanticColors.danger),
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

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({
    required this.supplier,
    required this.onTap,
    required this.onEditSwipe,
    required this.onDeleteHold,
  });

  final SupplierDto supplier;
  final VoidCallback onTap;
  final VoidCallback onEditSwipe;
  final VoidCallback onDeleteHold;

  @override
  Widget build(BuildContext context) {
    final locationParts = [
      if (supplier.city != null && supplier.city!.isNotEmpty) supplier.city!,
      if (supplier.state != null && supplier.state!.isNotEmpty)
        supplier.state!,
    ];
    final metaParts = [
      if (supplier.contactPerson != null &&
          supplier.contactPerson!.isNotEmpty)
        supplier.contactPerson!,
      if (locationParts.isNotEmpty) locationParts.join(', '),
    ];

    return Dismissible(
      key: ValueKey('supplier_card_${supplier.id}'),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (_) async {
        onEditSwipe();
        return false;
      },
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
        decoration: BoxDecoration(
          color: BrandColors.primary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.edit_outlined, color: BrandColors.onPrimary, size: 20),
            SizedBox(width: 8),
            Text(
              'Edit',
              style: TextStyle(
                color: BrandColors.onPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: SemanticColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: SemanticColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onDeleteHold,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.md,
                vertical: 14,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: BrandColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.storefront_outlined,
                      size: 21,
                      color: BrandColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                supplier.supplierName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: SemanticColors.text,
                                ),
                              ),
                            ),
                            if (!supplier.isActive) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(Radii.sm),
                                ),
                                child: const Text(
                                  'Inactive',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: SemanticColors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: BrandColors.primary.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(Radii.sm),
                              ),
                              child: Text(
                                supplier.supplierCode,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: BrandColors.primary,
                                ),
                              ),
                            ),
                            if (supplier.phone != null &&
                                supplier.phone!.isNotEmpty) ...[
                              const SizedBox(width: 10),
                              const Icon(
                                Icons.phone_outlined,
                                size: 13,
                                color: SemanticColors.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  supplier.phone!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: SemanticColors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (metaParts.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            metaParts.join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: SemanticColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: Color(0xFF94A3B8),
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
