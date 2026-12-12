import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/dispatch/application/delivery_form_controller.dart';
import 'package:durvaeco/features/dispatch/application/dispatch_providers.dart';
import 'package:durvaeco/features/dispatch/data/models/delivery_dto.dart';
import 'package:durvaeco/features/dispatch/presentation/screens/delivery_form_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class DeliveryDetailScreen extends ConsumerWidget {
  const DeliveryDetailScreen({
    super.key,
    required this.deliveryId,
    this.initialDelivery,
  });

  final int deliveryId;
  final DeliveryDto? initialDelivery;

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  Future<void> _updateDeliveryStatus(
    BuildContext context,
    WidgetRef ref,
    String nextStatus,
    String successMessage,
  ) async {
    final ok = await ref
        .read(deliveryFormControllerProvider.notifier)
        .submitStatusUpdate(deliveryId, nextStatus);
    if (!context.mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMessage),
          backgroundColor: SemanticColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      final failure = ref.read(deliveryFormControllerProvider).failure;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to update delivery: ${failure?.message ?? "Unknown error"}',
          ),
          backgroundColor: SemanticColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    DeliveryDto delivery,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Delivery?'),
        content: Text(
          'Delivery challan "${delivery.deliveryNumber}" will be deleted and '
          'dispatched items will be returned to inventory. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SemanticColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete Delivery'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final ok = await ref
        .read(deliveryFormControllerProvider.notifier)
        .deleteDelivery(deliveryId);
    if (!context.mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Delivery challan cancelled successfully'),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/dispatch');
      }
    } else {
      final failure = ref.read(deliveryFormControllerProvider).failure;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to cancel delivery: ${failure?.message ?? "Unknown error"}',
          ),
          backgroundColor: SemanticColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deliveryAsync = ref.watch(deliveryDetailProvider(deliveryId));
    final formState = ref.watch(deliveryFormControllerProvider);
    final delivery = deliveryAsync.valueOrNull ?? initialDelivery;
    final isSubmitting = formState.formStatus == DeliveryFormStatus.submitting;

    return Scaffold(
      appBar: AppTopBar(
        title: delivery?.deliveryNumber.isNotEmpty == true
            ? delivery!.deliveryNumber
            : 'Challan #$deliveryId',
        actions: [
          if (delivery != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Delivery Challan',
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        DeliveryFormScreen(existingDelivery: delivery),
                  ),
                );
                ref.invalidate(deliveryDetailProvider(deliveryId));
                ref.invalidate(deliveryListProvider);
              },
            ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async => ref.invalidate(deliveryDetailProvider(deliveryId)),
        child: delivery != null
            ? _buildContent(delivery)
            : deliveryAsync.when(
                loading: () => const _DeliveryDetailShimmer(),
                error: (err, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.55,
                      child: Center(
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
                                'Failed to load delivery challan',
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
                                onPressed: () => ref.invalidate(
                                    deliveryDetailProvider(deliveryId)),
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
                data: _buildContent,
              ),
      ),
      bottomNavigationBar: delivery == null ||
              delivery.status == 'DELIVERED' ||
              delivery.status == 'CANCELLED'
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
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: isSubmitting
                              ? null
                              : () => _confirmDelete(context, ref, delivery),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SemanticColors.danger,
                            side: const BorderSide(color: SemanticColors.danger),
                            padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(Radii.md),
                            ),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text(
                            'Cancel Delivery',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                      ),
                    ),
                    if (delivery.status == 'DRAFT' ||
                        delivery.status == 'DISPATCHED') ...[
                      const SizedBox(width: Spacing.sm),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: isSubmitting
                                ? null
                                : () {
                                    if (delivery.status == 'DRAFT') {
                                      _updateDeliveryStatus(
                                        context,
                                        ref,
                                        'DISPATCHED',
                                        'Delivery marked as Dispatched!',
                                      );
                                    } else {
                                      _updateDeliveryStatus(
                                        context,
                                        ref,
                                        'DELIVERED',
                                        'Delivery marked as Delivered!',
                                      );
                                    }
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: delivery.status == 'DRAFT'
                                  ? SemanticColors.info
                                  : BrandColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(Radii.md),
                              ),
                            ),
                            icon: isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    delivery.status == 'DRAFT'
                                        ? Icons.local_shipping_outlined
                                        : Icons.check_circle_outline,
                                    size: 18,
                                  ),
                            label: Text(
                              isSubmitting
                                  ? 'Updating...'
                                  : (delivery.status == 'DRAFT'
                                      ? 'Mark Dispatched'
                                      : 'Mark Delivered'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildContent(DeliveryDto d) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      d.deliveryNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: FontSizes.subtitle,
                        color: SemanticColors.text,
                      ),
                    ),
                  ),
                  _StatusBadge(status: d.status),
                ],
              ),
              const SizedBox(height: Spacing.md),
              const Divider(height: 1, color: SemanticColors.border),
              const SizedBox(height: Spacing.md),
              _DetailRow(
                icon: Icons.person_outline,
                label: 'Customer',
                value: d.customerName ?? 'Customer #${d.customerId}',
              ),
              const SizedBox(height: Spacing.sm),
              _DetailRow(
                icon: Icons.receipt_long_outlined,
                label: 'Sales Invoice',
                value: d.invoiceNumber ?? 'Order #${d.saleId}',
              ),
              const SizedBox(height: Spacing.sm),
              _DetailRow(
                icon: Icons.calendar_today_outlined,
                label: 'Delivery Date',
                value: _formatDate(d.deliveryDate),
              ),
              if (d.deliveryAddress != null &&
                  d.deliveryAddress!.trim().isNotEmpty) ...[
                const SizedBox(height: Spacing.sm),
                _DetailRow(
                  icon: Icons.location_on_outlined,
                  label: 'Destination Address',
                  value: d.deliveryAddress!.trim(),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        _SectionCard(
          title: 'Logistics & Fleet Details',
          icon: Icons.local_shipping_outlined,
          child: Column(
            children: [
              _DetailRow(
                icon: Icons.business_outlined,
                label: 'Transporter',
                value: d.transporterName ?? 'Direct Company Fleet',
              ),
              const SizedBox(height: Spacing.sm),
              _DetailRow(
                icon: Icons.directions_car_outlined,
                label: 'Vehicle Number',
                value: d.vehicleNumber ?? 'Not assigned',
              ),
              const SizedBox(height: Spacing.sm),
              _DetailRow(
                icon: Icons.badge_outlined,
                label: 'Driver',
                value: [
                  d.driverName ?? 'Not assigned',
                  if (d.driverPhone != null && d.driverPhone!.trim().isNotEmpty)
                    d.driverPhone!.trim(),
                ].join(' · '),
              ),
              if (d.trackingNumber != null &&
                  d.trackingNumber!.trim().isNotEmpty) ...[
                const SizedBox(height: Spacing.sm),
                _DetailRow(
                  icon: Icons.qr_code_2_outlined,
                  label: 'Tracking / LR No',
                  value: d.trackingNumber!.trim(),
                ),
              ],
              const SizedBox(height: Spacing.sm),
              _DetailRow(
                icon: Icons.currency_rupee,
                label: 'Freight Amount',
                value: '₹${d.freightAmount.toStringAsFixed(2)}',
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        _SectionCard(
          title: 'Dispatched Items',
          icon: Icons.inventory_2_outlined,
          child: d.items.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: Spacing.sm),
                  child: Text(
                    'No line items recorded.',
                    style: TextStyle(color: SemanticColors.textMuted),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < d.items.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 16, color: SemanticColors.border),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              d.items[i].productName ??
                                  'Product #${d.items[i].productId}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: SemanticColors.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: Spacing.sm),
                          Text(
                            '${d.items[i].quantity.toStringAsFixed(0)} pcs',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: BrandColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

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
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: SemanticColors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          const Divider(height: 1, color: SemanticColors.border),
          const SizedBox(height: Spacing.sm),
          child,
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
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (status == 'DELIVERED') {
      color = SemanticColors.success;
    } else if (status == 'DISPATCHED') {
      color = SemanticColors.info;
    } else if (status == 'CANCELLED') {
      color = SemanticColors.danger;
    } else {
      color = SemanticColors.warning;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: FontSizes.caption,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _DeliveryDetailShimmer extends StatelessWidget {
  const _DeliveryDetailShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(Spacing.md),
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(height: Spacing.md),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(Spacing.md),
        decoration: BoxDecoration(
          color: SemanticColors.surface,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: SemanticColors.border),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerBox(width: 150, height: 18),
            SizedBox(height: Spacing.md),
            ShimmerBox(width: double.infinity, height: 14),
            SizedBox(height: Spacing.sm),
            ShimmerBox(width: 220, height: 14),
          ],
        ),
      ),
    );
  }
}
