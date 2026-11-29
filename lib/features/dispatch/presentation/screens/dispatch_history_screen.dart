import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/dispatch/application/delivery_form_controller.dart';
import 'package:durvaeco/features/dispatch/application/dispatch_providers.dart';
import 'package:durvaeco/features/dispatch/data/models/delivery_dto.dart';
import 'package:durvaeco/features/dispatch/presentation/screens/delivery_detail_screen.dart';
import 'package:durvaeco/features/dispatch/presentation/screens/delivery_form_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DispatchHistoryScreen extends ConsumerStatefulWidget {
  const DispatchHistoryScreen({super.key});

  @override
  ConsumerState<DispatchHistoryScreen> createState() =>
      _DispatchHistoryScreenState();
}

class _DispatchHistoryScreenState extends ConsumerState<DispatchHistoryScreen> {
  String _filter = 'ALL';
  String _search = '';
  int? _deletingId;

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  Future<void> _confirmDelete(DeliveryDto delivery) async {
    if (_deletingId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Delivery?'),
        content: Text(
          'Delete delivery challan "${delivery.deliveryNumber}"? '
          'Dispatched items will be returned to inventory.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SemanticColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete Delivery'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = delivery.id);
    final ok = await ref
        .read(deliveryFormControllerProvider.notifier)
        .deleteDelivery(delivery.id);

    if (ok && mounted) {
      try {
        final _ = await ref.refresh(deliveryListProvider.future);
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() => _deletingId = null);

    final failure = ref.read(deliveryFormControllerProvider).failure;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Delivery "${delivery.deliveryNumber}" cancelled'
              : 'Failed to cancel delivery: ${failure?.message ?? "Unknown error"}',
        ),
        backgroundColor: ok ? SemanticColors.success : SemanticColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deliveriesAsync = ref.watch(deliveryListProvider);
    ref.watch(deliveryFormControllerProvider);

    return Scaffold(
      appBar: AppTopBar(
        title: 'Dispatch Logistics',
        actions: [
          AppTopBarAddAction(
            tooltip: 'New Dispatch',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DeliveryFormScreen(),
                ),
              );
            },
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
              onRefresh: () async => ref.invalidate(deliveryListProvider),
              child: deliveriesAsync.when(
                data: (List<DeliveryDto> allDeliveries) {
                  final filtered = allDeliveries.where((d) {
                    final matchesSearch = _search.isEmpty ||
                        d.deliveryNumber
                            .toLowerCase()
                            .contains(_search.toLowerCase()) ||
                        (d.customerName
                                ?.toLowerCase()
                                .contains(_search.toLowerCase()) ??
                            false) ||
                        (d.transporterName
                                ?.toLowerCase()
                                .contains(_search.toLowerCase()) ??
                            false) ||
                        (d.driverName
                                ?.toLowerCase()
                                .contains(_search.toLowerCase()) ??
                            false);
                    if (!matchesSearch) return false;

                    if (_filter == 'DRAFT') return d.status == 'DRAFT';
                    if (_filter == 'DISPATCHED') return d.status == 'DISPATCHED';
                    if (_filter == 'DELIVERED') return d.status == 'DELIVERED';
                    return true;
                  }).toList();

                  final totalDispatched = allDeliveries
                      .where((d) => d.status == 'DISPATCHED')
                      .length;
                  final totalDelivered = allDeliveries
                      .where((d) => d.status == 'DELIVERED')
                      .length;

                  return Column(
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          color: SemanticColors.surface,
                          border: Border(
                            bottom: BorderSide(color: SemanticColors.border),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.md,
                          vertical: Spacing.sm,
                        ),
                        child: Row(
                          children: [
                            _MetricTile(
                              label: 'Total',
                              value: allDeliveries.length.toString(),
                              color: SemanticColors.info,
                            ),
                            const SizedBox(width: Spacing.sm),
                            _MetricTile(
                              label: 'In Transit',
                              value: totalDispatched.toString(),
                              color: SemanticColors.warning,
                            ),
                            const SizedBox(width: Spacing.sm),
                            _MetricTile(
                              label: 'Delivered',
                              value: totalDelivered.toString(),
                              color: SemanticColors.success,
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Spacing.md,
                          Spacing.sm,
                          Spacing.md,
                          Spacing.xs,
                        ),
                        child: Column(
                          children: [
                            TextField(
                              decoration: InputDecoration(
                                hintText: 'Search delivery #, customer, driver...',
                                prefixIcon: const Icon(Icons.search, size: 20),
                                filled: true,
                                fillColor: SemanticColors.surface,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(Radii.md),
                                  borderSide: const BorderSide(
                                    color: SemanticColors.border,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(Radii.md),
                                  borderSide: const BorderSide(
                                    color: SemanticColors.border,
                                  ),
                                ),
                              ),
                              onChanged: (v) =>
                                  setState(() => _search = v.trim()),
                            ),
                            const SizedBox(height: Spacing.xs),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _buildFilterChip('ALL', 'All'),
                                  _buildFilterChip('DRAFT', 'Drafts'),
                                  _buildFilterChip('DISPATCHED', 'In Transit'),
                                  _buildFilterChip('DELIVERED', 'Delivered'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: filtered.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: [
                                  SizedBox(
                                    height:
                                        MediaQuery.of(context).size.height *
                                            0.42,
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: Spacing.lg,
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.local_shipping_outlined,
                                              size: 52,
                                              color: SemanticColors.textMuted,
                                            ),
                                            const SizedBox(height: Spacing.md),
                                            Text(
                                              allDeliveries.isEmpty
                                                  ? 'No delivery dispatches yet'
                                                  : 'No dispatches match filter',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: FontSizes.body,
                                                color: SemanticColors.text,
                                              ),
                                            ),
                                            const SizedBox(height: Spacing.xs),
                                            Text(
                                              allDeliveries.isEmpty
                                                  ? 'Tap + in the top bar or check the Pending Dispatch Queue'
                                                  : 'Try clearing search or changing status filter',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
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
                              )
                            : ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  Spacing.md,
                                  Spacing.xs,
                                  Spacing.md,
                                  Spacing.lg,
                                ),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: Spacing.sm),
                                itemBuilder: (ctx, index) {
                                  final delivery = filtered[index];
                                  final isDeleting = _deletingId == delivery.id;
                                  return _DeliveryCard(
                                    delivery: delivery,
                                    formattedDate:
                                        _formatDate(delivery.deliveryDate),
                                    isDeleting: isDeleting,
                                    onTap: isDeleting
                                        ? null
                                        : () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    DeliveryDetailScreen(
                                                  deliveryId: delivery.id,
                                                  initialDelivery: delivery,
                                                ),
                                              ),
                                            );
                                          },
                                    onEditSwipe: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => DeliveryFormScreen(
                                            existingDelivery: delivery,
                                          ),
                                        ),
                                      );
                                    },
                                    onDeleteHold: () =>
                                        _confirmDelete(delivery),
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
                loading: () => const ShimmerList(itemCount: 8, cardHeight: 96),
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
                                'Failed to load dispatches',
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
                                    ref.invalidate(deliveryListProvider),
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

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: Spacing.xs),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: BrandColors.primary,
        backgroundColor: SemanticColors.surface,
        side: BorderSide(
          color: isSelected ? BrandColors.primary : SemanticColors.border,
        ),
        labelStyle: TextStyle(
          fontSize: FontSizes.caption,
          fontWeight: FontWeight.w600,
          color: isSelected ? Colors.white : SemanticColors.text,
        ),
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: SemanticColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({
    required this.delivery,
    required this.formattedDate,
    required this.isDeleting,
    required this.onTap,
    required this.onEditSwipe,
    required this.onDeleteHold,
  });

  final DeliveryDto delivery;
  final String formattedDate;
  final bool isDeleting;
  final VoidCallback? onTap;
  final VoidCallback onEditSwipe;
  final VoidCallback onDeleteHold;

  @override
  Widget build(BuildContext context) {
    final totalUnits = delivery.items.fold(0.0, (sum, i) => sum + i.quantity);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: isDeleting ? 0.55 : 1.0,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.md),
        child: Dismissible(
          key: ValueKey('delivery_${delivery.id}'),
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
                  'Edit Delivery',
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
                padding: const EdgeInsets.all(Spacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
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
                        const SizedBox(width: Spacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      delivery.deliveryNumber,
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
                                  _StatusBadge(status: delivery.status),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                delivery.customerName ??
                                    'Customer #${delivery.customerId}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: SemanticColors.textMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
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
                    const SizedBox(height: Spacing.sm),
                    const Divider(height: 1, color: SemanticColors.border),
                    const SizedBox(height: Spacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isDeleting
                                ? 'Cancelling delivery...'
                                : '${delivery.transporterName ?? "Direct Fleet"} · ${delivery.vehicleNumber ?? "Unassigned"} · $formattedDate',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.caption,
                              color: isDeleting
                                  ? SemanticColors.danger
                                  : SemanticColors.textMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: Spacing.sm),
                        Text(
                          '${totalUnits.toStringAsFixed(0)} pcs',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: SemanticColors.text,
                          ),
                        ),
                      ],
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
