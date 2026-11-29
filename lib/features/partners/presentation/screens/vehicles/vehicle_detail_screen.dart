import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/vehicle_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({super.key, required this.vehicleId});

  final int vehicleId;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    VehicleDto vehicle,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Vehicle'),
        content: Text(
          'Are you sure you want to delete vehicle "${vehicle.vehicleNumber}" '
          '(${vehicle.vehicleType})? This action cannot be undone.',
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
        .read(vehicleFormControllerProvider.notifier)
        .delete(vehicle.id);
    if (!context.mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vehicle deleted successfully'),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/partners/vehicles');
      }
    } else {
      final err = ref.read(vehicleFormControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete vehicle: ${err ?? "Unknown error"}'),
          backgroundColor: SemanticColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicleAsync = ref.watch(vehicleDetailProvider(vehicleId));
    final formState = ref.watch(vehicleFormControllerProvider);
    final vehicle = vehicleAsync.valueOrNull;

    return Scaffold(
      appBar: AppTopBar(
        title: 'Vehicle Details',
        actions: [
          if (vehicle != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Vehicle',
              onPressed: () => context.push(
                '/partners/vehicles/$vehicleId/edit',
                extra: vehicle,
              ),
            ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: vehicleAsync.when(
        loading: () => const _VehicleDetailShimmer(),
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
                  'Failed to load vehicle details',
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
                  onPressed: () => ref.invalidate(vehicleDetailProvider(vehicleId)),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (v) {
          final hasTransporter =
              v.transporterName != null && v.transporterName!.trim().isNotEmpty;
          final transporterDisplay = hasTransporter
              ? v.transporterName!.trim()
              : (v.transporterId > 0 ? 'Transporter #${v.transporterId}' : 'Not assigned');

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
                        Icons.local_shipping_outlined,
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
                            v.vehicleNumber,
                            style: const TextStyle(
                              fontSize: FontSizes.subtitle,
                              fontWeight: FontWeight.w700,
                              color: SemanticColors.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            v.vehicleType,
                            style: const TextStyle(
                              fontSize: 13,
                              color: SemanticColors.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _StatusBadge(isActive: v.isActive),
                  ],
                ),
              ),
              const SizedBox(height: Spacing.md),
              _DetailSectionCard(
                title: 'Fleet & Transporter',
                icon: Icons.business_outlined,
                rows: [
                  _DetailRow(
                    icon: Icons.local_shipping_outlined,
                    label: 'Transporter',
                    value: transporterDisplay,
                  ),
                  _DetailRow(
                    icon: Icons.category_outlined,
                    label: 'Vehicle Type',
                    value: v.vehicleType,
                  ),
                ],
              ),
              const SizedBox(height: Spacing.md),
              _DetailSectionCard(
                title: 'Driver & Contact',
                icon: Icons.badge_outlined,
                rows: [
                  _DetailRow(
                    icon: Icons.person_outline,
                    label: 'Driver Name',
                    value: (v.driverName != null && v.driverName!.trim().isNotEmpty)
                        ? v.driverName!.trim()
                        : 'Not assigned',
                  ),
                  _DetailRow(
                    icon: Icons.phone_outlined,
                    label: 'Driver Phone',
                    value: (v.driverPhone != null && v.driverPhone!.trim().isNotEmpty)
                        ? v.driverPhone!.trim()
                        : 'Not provided',
                  ),
                ],
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: vehicle == null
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
                        : () => _confirmDelete(context, ref, vehicle),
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
                      'Delete Vehicle',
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

class _VehicleDetailShimmer extends StatelessWidget {
  const _VehicleDetailShimmer();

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
                    ShimmerBox(width: 110, height: 14),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        for (var i = 0; i < 2; i++) ...[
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
          const SizedBox(height: Spacing.md),
        ],
      ],
    );
  }
}
