import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/masters/application/providers/master_providers.dart';
import 'package:durvaeco/features/waste/application/providers/waste_providers.dart';
import 'package:durvaeco/features/waste/data/models/waste_entry_dto.dart';
import 'package:durvaeco/features/waste/presentation/screens/waste_entry_form_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class WasteListScreen extends ConsumerStatefulWidget {
  const WasteListScreen({super.key});

  @override
  ConsumerState<WasteListScreen> createState() => _WasteListScreenState();
}

class _WasteListScreenState extends ConsumerState<WasteListScreen> {
  int? _deletingId;

  Future<void> _confirmDelete(
    WasteEntryDto entry,
    String productLabel,
    String qtyLabel,
  ) async {
    if (_deletingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Scrap Entry?'),
        content: Text(
          'Scrap log for "$productLabel" ($qtyLabel) will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SemanticColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = entry.id);
    final messenger = ScaffoldMessenger.of(context);
    final result =
        await ref.read(wasteRepositoryProvider).deleteEntry(entry.id);
    if (!mounted) return;
    setState(() => _deletingId = null);

    result.when(
      success: (_) {
        ref.invalidate(wasteEntriesListProvider);
        ref.invalidate(wasteMetricsProvider);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Scrap entry deleted'),
            backgroundColor: SemanticColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
      failure: (err) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(err.message),
            backgroundColor: SemanticColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
    );
  }

  Future<void> _openEditForm(WasteEntryDto entry) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => WasteEntryFormScreen(existingEntry: entry),
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(wasteEntriesListProvider);
      ref.invalidate(wasteMetricsProvider);
    }
  }

  String _formatQty(double qty) {
    return qty == qty.roundToDouble()
        ? qty.toInt().toString()
        : qty.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(wasteEntriesListProvider);
    final metrics = ref.watch(wasteMetricsProvider);
    final selectedDisposal = ref.watch(wasteDisposalFilterProvider);
    final productsAsync = ref.watch(productsListProvider);
    final reasonsAsync = ref.watch(activeWasteReasonsProvider);

    final productNameById = <int, String>{
      for (final p in productsAsync.valueOrNull ?? const [])
        (p as dynamic).id as int: (p as dynamic).name as String,
    };
    final reasonNameById = <int, String>{
      for (final r in reasonsAsync.valueOrNull ?? const [])
        (r as dynamic).id as int: (r as dynamic).reasonName as String,
    };

    const filters = <(String, DisposalMethod?)>[
      ('All', null),
      ('Recycled', DisposalMethod.recycled),
      ('Repulped', DisposalMethod.repulped),
      ('Sold as Scrap', DisposalMethod.soldAsScrap),
      ('Discarded', DisposalMethod.discarded),
    ];

    return Scaffold(
      appBar: AppTopBar(
        title: 'Waste & Scrap',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Log Scrap Incident',
            onPressed: () => context.push('/waste/new'),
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
              onRefresh: () async {
                ref.invalidate(wasteEntriesListProvider);
                ref.invalidate(wasteMetricsProvider);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: Spacing.xl),
                children: [
                  // Unified Summary Strip
                  Container(
                    decoration: const BoxDecoration(
                      color: SemanticColors.surface,
                      border: Border(
                        bottom: BorderSide(color: SemanticColors.border),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryCell(
                                label: 'Total Scrap Loss',
                                value:
                                    '₹${metrics.totalLossAmount.toStringAsFixed(0)}',
                                color: SemanticColors.danger,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 48,
                              color: SemanticColors.border,
                            ),
                            Expanded(
                              child: _SummaryCell(
                                label: 'Recycled Rate',
                                value:
                                    '${metrics.recycledPercent.toStringAsFixed(1)}%',
                                color: SemanticColors.success,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 1, color: SemanticColors.border),
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryCell(
                                label: 'Scrap Units',
                                value: _formatQty(metrics.totalWasteQuantity),
                                color: SemanticColors.warning,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 48,
                              color: SemanticColors.border,
                            ),
                            Expanded(
                              child: _SummaryCell(
                                label: 'Incidents',
                                value: '${metrics.entriesCount}',
                                color: SemanticColors.info,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: Spacing.md),

                  // Edge-to-edge Filter Chips (no outer box)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.md,
                    ),
                    child: Row(
                      children: [
                        for (var i = 0; i < filters.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(filters[i].$1),
                            selected: selectedDisposal == filters[i].$2,
                            showCheckmark: false,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            selectedColor: BrandColors.primary,
                            backgroundColor: SemanticColors.surface,
                            side: BorderSide(
                              color: selectedDisposal == filters[i].$2
                                  ? BrandColors.primary
                                  : SemanticColors.border,
                            ),
                            labelStyle: TextStyle(
                              color: selectedDisposal == filters[i].$2
                                  ? Colors.white
                                  : SemanticColors.text,
                              fontWeight: selectedDisposal == filters[i].$2
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              fontSize: 12.5,
                            ),
                            onSelected: (_) => ref
                                .read(wasteDisposalFilterProvider.notifier)
                                .state = filters[i].$2,
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: Spacing.md),

                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.md,
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Scrap & Waste Entries',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: SemanticColors.text,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (entriesAsync.hasValue) ...[
                          const SizedBox(width: 8),
                          Text(
                            '${entriesAsync.value!.length} ${entriesAsync.value!.length == 1 ? 'entry' : 'entries'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: SemanticColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: Spacing.sm),

                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.md,
                    ),
                    child: entriesAsync.when(
                      data: (entries) {
                        if (entries.isEmpty) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: Spacing.lg,
                              vertical: Spacing.xl,
                            ),
                            decoration: BoxDecoration(
                              color: SemanticColors.surface,
                              borderRadius: BorderRadius.circular(Radii.md),
                              border: Border.all(color: SemanticColors.border),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.recycling_outlined,
                                  size: 42,
                                  color: SemanticColors.textMuted,
                                ),
                                const SizedBox(height: Spacing.sm),
                                Text(
                                  selectedDisposal == null
                                      ? 'No scrap incidents logged'
                                      : 'No entries for this disposal filter',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: SemanticColors.text,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  selectedDisposal == null
                                      ? 'Record production waste, repulp recovery, or scrap sales.'
                                      : 'Try switching back to All to view every entry.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: SemanticColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: Spacing.md),
                                if (selectedDisposal == null)
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: BrandColors.primary,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () => context.push('/waste/new'),
                                    icon: const Icon(Icons.add, size: 18),
                                    label: const Text('Log Scrap Incident'),
                                  )
                                else
                                  OutlinedButton(
                                    onPressed: () => ref
                                        .read(
                                          wasteDisposalFilterProvider.notifier,
                                        )
                                        .state = null,
                                    child: const Text('Show All'),
                                  ),
                              ],
                            ),
                          );
                        }

                        return ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: entries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: Spacing.sm),
                          itemBuilder: (ctx, index) {
                            final entry = entries[index];
                            final productLabel = entry.productName ??
                                productNameById[entry.productId] ??
                                'Item #${entry.productId}';
                            final reasonLabel = entry.wasteReasonName ??
                                reasonNameById[entry.wasteReasonId] ??
                                'Scrap';
                            final qtyLabel =
                                '${_formatQty(entry.quantity)} ${entry.unitName ?? 'Units'}';

                            return Dismissible(
                              key: ValueKey('waste_${entry.id}_$index'),
                              direction: _deletingId == entry.id
                                  ? DismissDirection.none
                                  : DismissDirection.horizontal,
                              background: Container(
                                decoration: BoxDecoration(
                                  color: BrandColors.primary,
                                  borderRadius: BorderRadius.circular(Radii.md),
                                ),
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.only(left: 20),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.edit_outlined,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Edit',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              secondaryBackground: Container(
                                decoration: BoxDecoration(
                                  color: SemanticColors.danger,
                                  borderRadius: BorderRadius.circular(Radii.md),
                                ),
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Delete',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Icon(
                                      Icons.delete_outline,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                              confirmDismiss: (direction) async {
                                if (direction == DismissDirection.startToEnd) {
                                  await _openEditForm(entry);
                                  return false;
                                }
                                if (direction == DismissDirection.endToStart) {
                                  await _confirmDelete(
                                    entry,
                                    productLabel,
                                    qtyLabel,
                                  );
                                  return false;
                                }
                                return false;
                              },
                              child: _WasteEntryRow(
                                entry: entry,
                                productLabel: productLabel,
                                reasonLabel: reasonLabel,
                                qtyLabel: qtyLabel,
                                isDeleting: _deletingId == entry.id,
                                onEdit: () => _openEditForm(entry),
                                onDelete: () => _confirmDelete(
                                  entry,
                                  productLabel,
                                  qtyLabel,
                                ),
                              ),
                            );
                          },
                        );
                      },
                      loading: () =>
                          const ShimmerList(itemCount: 5, cardHeight: 88),
                      error: (err, _) => Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(Spacing.lg),
                        decoration: BoxDecoration(
                          color: SemanticColors.surface,
                          borderRadius: BorderRadius.circular(Radii.md),
                          border: Border.all(color: SemanticColors.border),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.cloud_off_outlined,
                              size: 38,
                              color: SemanticColors.textMuted,
                            ),
                            const SizedBox(height: Spacing.sm),
                            const Text(
                              'Unable to load waste entries',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: SemanticColors.text,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              err.toString(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                color: SemanticColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: Spacing.md),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  ref.invalidate(wasteEntriesListProvider),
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
        ],
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: SemanticColors.textMuted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WasteEntryRow extends StatelessWidget {
  const _WasteEntryRow({
    required this.entry,
    required this.productLabel,
    required this.reasonLabel,
    required this.qtyLabel,
    required this.isDeleting,
    required this.onEdit,
    required this.onDelete,
  });

  final WasteEntryDto entry;
  final String productLabel;
  final String reasonLabel;
  final String qtyLabel;
  final bool isDeleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  (String, Color, Color) _badgeStyle(DisposalMethod method) {
    switch (method) {
      case DisposalMethod.recycled:
        return (
          'Recycled',
          SemanticColors.success,
          SemanticColors.success.withValues(alpha: 0.12),
        );
      case DisposalMethod.repulped:
        return (
          'Repulped',
          BrandColors.primary,
          BrandColors.primary.withValues(alpha: 0.12),
        );
      case DisposalMethod.soldAsScrap:
        return (
          'Sold as Scrap',
          SemanticColors.warning,
          SemanticColors.warning.withValues(alpha: 0.12),
        );
      case DisposalMethod.discarded:
        return (
          'Discarded',
          SemanticColors.danger,
          SemanticColors.danger.withValues(alpha: 0.12),
        );
    }
  }

  String _formatDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final mon = d.month.toString().padLeft(2, '0');
    return '$day/$mon/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final (badgeLabel, badgeColor, badgeBg) = _badgeStyle(entry.disposalMethod);

    return Container(
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: SemanticColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: isDeleting ? null : onEdit,
        onLongPress: isDeleting ? null : onDelete,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Product Name + Loss Amount
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      productLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: SemanticColors.text,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '₹${entry.totalLossAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: SemanticColors.danger,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Row 2: Disposal Badge + Date + Quantity
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Text(
                      badgeLabel,
                      style: TextStyle(
                        color: badgeColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Text(
                    qtyLabel,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: SemanticColors.text,
                    ),
                  ),
                  Text(
                    '• ${_formatDate(entry.wasteDate)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: SemanticColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Row 3: Reason / Note
              Text(
                entry.notes != null && entry.notes!.trim().isNotEmpty
                    ? '$reasonLabel • ${entry.notes!.trim()}'
                    : 'Reason: $reasonLabel',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: SemanticColors.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
