import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/transporter_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class TransporterDetailScreen extends ConsumerWidget {
  const TransporterDetailScreen({super.key, required this.transporterId});

  final int transporterId;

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

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Transporter deleted successfully'),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/partners/transporters');
      }
    } else {
      final err = ref.read(transporterFormControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to delete transporter: ${err ?? "Unknown error"}',
          ),
          backgroundColor: SemanticColors.danger,
        ),
      );
    }
  }

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'T';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transporterAsync = ref.watch(transporterDetailProvider(transporterId));
    final formState = ref.watch(transporterFormControllerProvider);
    final transporter = transporterAsync.valueOrNull;

    return Scaffold(
      appBar: AppTopBar(
        title: 'Transporter Details',
        actions: [
          if (transporter != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Transporter',
              onPressed: () =>
                  context.push('/partners/transporters/$transporterId/edit'),
            ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: transporterAsync.when(
        loading: () => const _TransporterDetailShimmer(),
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
                  'Failed to load transporter details',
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
                      ref.invalidate(transporterDetailProvider(transporterId)),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (t) {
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
                      child: Text(
                        _initials(t.transporterName),
                        style: const TextStyle(
                          color: BrandColors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: FontSizes.subtitle,
                        ),
                      ),
                    ),
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.transporterName,
                            style: const TextStyle(
                              fontSize: FontSizes.subtitle,
                              fontWeight: FontWeight.w700,
                              color: SemanticColors.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            t.transporterCode,
                            style: const TextStyle(
                              fontSize: 13,
                              color: SemanticColors.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _StatusBadge(isActive: t.isActive),
                  ],
                ),
              ),
              const SizedBox(height: Spacing.md),
              _DetailSectionCard(
                title: 'Contact Information',
                icon: Icons.contact_phone_outlined,
                rows: [
                  _DetailRow(
                    icon: Icons.person_outline,
                    label: 'Contact Person',
                    value: (t.contactPerson != null &&
                            t.contactPerson!.trim().isNotEmpty)
                        ? t.contactPerson!.trim()
                        : 'Not provided',
                  ),
                  _DetailRow(
                    icon: Icons.phone_outlined,
                    label: 'Phone',
                    value: (t.phone != null && t.phone!.trim().isNotEmpty)
                        ? t.phone!.trim()
                        : 'Not provided',
                  ),
                  _DetailRow(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: (t.email != null && t.email!.trim().isNotEmpty)
                        ? t.email!.trim()
                        : 'Not provided',
                  ),
                ],
              ),
              const SizedBox(height: Spacing.md),
              _DetailSectionCard(
                title: 'Hub & Office Address',
                icon: Icons.location_on_outlined,
                rows: [
                  _DetailRow(
                    icon: Icons.home_work_outlined,
                    label: 'Address',
                    value: (t.address != null && t.address!.trim().isNotEmpty)
                        ? t.address!.trim()
                        : 'Not provided',
                  ),
                ],
              ),
              const SizedBox(height: Spacing.md),
              Material(
                color: SemanticColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.md),
                  side: const BorderSide(color: SemanticColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: BrandColors.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.local_shipping_outlined,
                      color: BrandColors.primary,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Fleet & Vehicles',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: SemanticColors.text,
                    ),
                  ),
                  subtitle: const Text(
                    'View trucks and drivers assigned to fleet',
                    style: TextStyle(
                      fontSize: FontSizes.caption,
                      color: SemanticColors.textMuted,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: SemanticColors.textMuted,
                  ),
                  onTap: () => context.push('/partners/vehicles'),
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: transporter == null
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
                        : () => _confirmDelete(context, ref, transporter),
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
                      'Delete Transporter',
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

class _TransporterDetailShimmer extends StatelessWidget {
  const _TransporterDetailShimmer();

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
                    ShimmerBox(width: 160, height: 18),
                    SizedBox(height: Spacing.xs),
                    ShimmerBox(width: 100, height: 14),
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
