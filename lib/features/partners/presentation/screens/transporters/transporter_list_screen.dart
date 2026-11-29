import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/transporter_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class TransporterListScreen extends ConsumerWidget {
  const TransporterListScreen({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    TransporterDto transporter,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Transporter'),
        content: Text(
          'Are you sure you want to delete "${transporter.transporterName}" '
          '(${transporter.transporterCode})? This action cannot be undone.',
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
        .read(transporterFormControllerProvider.notifier)
        .delete(transporter.id);
    if (!context.mounted) return;

    final errState = ref.read(transporterFormControllerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Transporter "${transporter.transporterName}" deleted successfully'
              : 'Failed to delete transporter: ${errState.error ?? "Unknown error"}',
        ),
        backgroundColor: ok ? SemanticColors.success : SemanticColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transportersAsync = ref.watch(transportersListProvider);

    return Scaffold(
      appBar: AppTopBar(
        title: 'Transporters & Logistics',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Add Transporter',
            onPressed: () => context.push('/partners/transporters/new'),
          ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async => ref.invalidate(transportersListProvider),
        child: transportersAsync.when(
          data: (transporters) {
            if (transporters.isEmpty) {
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
                              'No transporters added',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: FontSizes.body,
                                color: SemanticColors.text,
                              ),
                            ),
                            SizedBox(height: Spacing.xs),
                            Text(
                              'Tap + in the top bar to manage your logistics vendors & fleet',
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
              itemCount: transporters.length,
              separatorBuilder: (_, __) => const SizedBox(height: Spacing.sm),
              itemBuilder: (context, index) {
                final transporter = transporters[index];
                return _TransporterCard(
                  transporter: transporter,
                  onTap: () =>
                      context.push('/partners/transporters/${transporter.id}'),
                  onEditSwipe: () => context.push(
                    '/partners/transporters/${transporter.id}/edit',
                  ),
                  onDeleteHold: () =>
                      _confirmDelete(context, ref, transporter),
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
                          'Failed to load transporters',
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
                              ref.invalidate(transportersListProvider),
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

class _TransporterCard extends StatelessWidget {
  const _TransporterCard({
    required this.transporter,
    required this.onTap,
    required this.onEditSwipe,
    required this.onDeleteHold,
  });

  final TransporterDto transporter;
  final VoidCallback onTap;
  final VoidCallback onEditSwipe;
  final VoidCallback onDeleteHold;

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'T';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasContact = transporter.contactPerson != null &&
        transporter.contactPerson!.trim().isNotEmpty;
    final hasPhone =
        transporter.phone != null && transporter.phone!.trim().isNotEmpty;
    final hasAddress =
        transporter.address != null && transporter.address!.trim().isNotEmpty;

    final subtitleParts = <String>[
      transporter.transporterCode,
      if (hasContact) transporter.contactPerson!.trim(),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.md),
      child: Dismissible(
        key: ValueKey('transporter_${transporter.id}'),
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
                'Edit Transporter',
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
                        child: Text(
                          _initials(transporter.transporterName),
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
                                    transporter.transporterName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: SemanticColors.text,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: Spacing.xs),
                                _StatusBadge(isActive: transporter.isActive),
                              ],
                            ),
                            const SizedBox(height: 3),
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
                  if (hasPhone || hasAddress) ...[
                    const SizedBox(height: Spacing.sm),
                    const Divider(height: 1, color: SemanticColors.border),
                    const SizedBox(height: Spacing.sm),
                    Wrap(
                      spacing: Spacing.lg,
                      runSpacing: 4,
                      children: [
                        if (hasPhone)
                          _MetaChip(
                            icon: Icons.phone_outlined,
                            label: transporter.phone!.trim(),
                          ),
                        if (hasAddress)
                          _MetaChip(
                            icon: Icons.location_on_outlined,
                            label: transporter.address!.trim(),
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
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: FontSizes.caption,
              color: SemanticColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
