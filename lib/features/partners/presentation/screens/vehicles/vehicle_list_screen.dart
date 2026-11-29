import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/vehicle_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class VehicleListScreen extends ConsumerWidget {
  const VehicleListScreen({super.key});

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

    final errState = ref.read(vehicleFormControllerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Vehicle "${vehicle.vehicleNumber}" deleted successfully'
              : 'Failed to delete vehicle: ${errState.error ?? "Unknown error"}',
        ),
        backgroundColor: ok ? SemanticColors.success : SemanticColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehiclesAsync = ref.watch(vehiclesListProvider);

    return Scaffold(
      appBar: AppTopBar(
        title: 'Fleet & Vehicles Master',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Add Vehicle',
            onPressed: () => context.push('/partners/vehicles/new'),
          ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async => ref.invalidate(vehiclesListProvider),
        child: vehiclesAsync.when(
          data: (vehicles) {
            if (vehicles.isEmpty) {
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
                              Icons.local_shipping_outlined,
                              size: 56,
                              color: SemanticColors.textMuted,
                            ),
                            SizedBox(height: Spacing.md),
                            Text(
                              'No vehicles registered',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: FontSizes.body,
                                color: SemanticColors.text,
                              ),
                            ),
                            SizedBox(height: Spacing.xs),
                            Text(
                              'Tap + in the top bar to assign trucks & drivers to transporters',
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
              itemCount: vehicles.length,
              separatorBuilder: (_, __) => const SizedBox(height: Spacing.sm),
              itemBuilder: (context, index) {
                final vehicle = vehicles[index];
                return _VehicleCard(
                  vehicle: vehicle,
                  onTap: () => context.push('/partners/vehicles/${vehicle.id}'),
                  onEditSwipe: () => context.push(
                    '/partners/vehicles/${vehicle.id}/edit',
                    extra: vehicle,
                  ),
                  onDeleteHold: () => _confirmDelete(context, ref, vehicle),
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
                          'Failed to load vehicles',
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
                          onPressed: () => ref.invalidate(vehiclesListProvider),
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

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.vehicle,
    required this.onTap,
    required this.onEditSwipe,
    required this.onDeleteHold,
  });

  final VehicleDto vehicle;
  final VoidCallback onTap;
  final VoidCallback onEditSwipe;
  final VoidCallback onDeleteHold;

  @override
  Widget build(BuildContext context) {
    final hasDriver =
        vehicle.driverName != null && vehicle.driverName!.trim().isNotEmpty;
    final hasPhone =
        vehicle.driverPhone != null && vehicle.driverPhone!.trim().isNotEmpty;
    final hasTransporter =
        vehicle.transporterName != null &&
        vehicle.transporterName!.trim().isNotEmpty;
    final transporterLabel = hasTransporter
        ? vehicle.transporterName!.trim()
        : (vehicle.transporterId > 0
            ? 'Transporter #${vehicle.transporterId}'
            : null);

    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.md),
      child: Dismissible(
        key: ValueKey('vehicle_${vehicle.id}'),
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
                'Edit Vehicle',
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
              padding: const EdgeInsets.all(Spacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: BrandColors.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(Radii.sm),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.local_shipping_outlined,
                          color: BrandColors.primary,
                          size: 22,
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
                                    vehicle.vehicleNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      letterSpacing: 0.4,
                                      color: SemanticColors.text,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: Spacing.xs),
                                _StatusBadge(isActive: vehicle.isActive),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              [
                                vehicle.vehicleType,
                                if (transporterLabel != null) transporterLabel,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: FontSizes.caption,
                                color: SemanticColors.textMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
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
                  if (hasDriver || hasPhone) ...[
                    const SizedBox(height: Spacing.sm),
                    const Divider(height: 1, color: SemanticColors.border),
                    const SizedBox(height: Spacing.sm),
                    Wrap(
                      spacing: Spacing.lg,
                      runSpacing: 4,
                      children: [
                        if (hasDriver)
                          _MetaChip(
                            icon: Icons.person_outline,
                            label: vehicle.driverName!.trim(),
                          ),
                        if (hasPhone)
                          _MetaChip(
                            icon: Icons.phone_outlined,
                            label: vehicle.driverPhone!.trim(),
                          ),
                      ],
                    ),
                  ],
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
