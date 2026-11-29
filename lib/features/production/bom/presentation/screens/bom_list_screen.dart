import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/production/bom/application/controllers/bom_form_controller.dart';
import 'package:durvaeco/features/production/bom/data/models/bom_header_dto.dart';
import 'package:durvaeco/features/production/bom/application/providers/bom_providers.dart';

class BomListScreen extends ConsumerStatefulWidget {
  const BomListScreen({super.key});

  @override
  ConsumerState<BomListScreen> createState() => _BomListScreenState();
}

class _BomListScreenState extends ConsumerState<BomListScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  int? _deletingId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(BomHeaderDto bom) async {
    if (_deletingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete BOM Recipe?'),
        content: Text(
          'Delete BOM recipe "${bom.bomCode}" for "${bom.finishedProductName ?? "Product #${bom.finishedProductId}"}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SemanticColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Delete Recipe'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = bom.id);
    final ok = await ref.read(bomFormControllerProvider.notifier).delete(bom.id);
    if (ok && mounted) {
      try {
        final _ = await ref.refresh(bomsListProvider.future);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _deletingId = null);

    final errMsg = ref.read(bomFormControllerProvider).errorMessage;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'BOM recipe "${bom.bomCode}" deleted'
              : 'Failed to delete: ${errMsg ?? "Unknown error"}',
        ),
        backgroundColor: ok ? SemanticColors.success : SemanticColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bomsAsync = ref.watch(bomsListProvider);
    ref.watch(bomFormControllerProvider);

    return Scaffold(
      appBar: AppTopBar(
        title: 'Bill of Materials',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Create BOM Recipe',
            onPressed: () => context.push('/bom/new'),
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
          // Search Header
          Container(
            padding: const EdgeInsets.all(Spacing.md),
            color: SemanticColors.surface,
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by BOM code, product name...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: SemanticColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(Radii.md),
                  borderSide: const BorderSide(color: SemanticColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(Radii.md),
                  borderSide: const BorderSide(color: SemanticColors.border),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
            ),
          ),
          const Divider(height: 1, color: SemanticColors.border),

          // List of BOMs
          Expanded(
            child: RefreshIndicator(
              color: BrandColors.primary,
              onRefresh: () async {
                ref.invalidate(bomsListProvider);
                try {
                  await ref.read(bomsListProvider.future);
                } catch (_) {}
              },
              child: bomsAsync.when(
                data: (boms) {
                  final filtered = boms.where((b) {
                    if (_searchQuery.isEmpty) return true;
                    final code = b.bomCode.toLowerCase();
                    final name = (b.finishedProductName ?? '').toLowerCase();
                    return code.contains(_searchQuery) || name.contains(_searchQuery);
                  }).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.5,
                          child: const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.science_outlined, size: 48, color: Color(0xFF94A3B8)),
                                SizedBox(height: 12),
                                Text('No BOM recipes found', style: TextStyle(color: Color(0xFF64748B), fontSize: 16)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(Spacing.md),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: Spacing.sm),
                    itemBuilder: (ctx, index) {
                      final bom = filtered[index];
                      final isDeleting = _deletingId == bom.id;
                      return Dismissible(
                        key: ValueKey('bom_${bom.id}'),
                        direction: isDeleting
                            ? DismissDirection.none
                            : DismissDirection.startToEnd,
                        background: Container(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
                          decoration: BoxDecoration(
                            color: BrandColors.primary,
                            borderRadius: BorderRadius.circular(Radii.md),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.edit_outlined, color: Colors.white),
                              SizedBox(width: Spacing.xs),
                              Text(
                                'Edit Recipe',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        confirmDismiss: (_) async {
                          await context.push('/bom/${bom.id}/edit');
                          return false;
                        },
                        child: _BomCard(
                          bom: bom,
                          isDeleting: isDeleting,
                          onLongPress: () => _confirmDelete(bom),
                        ),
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
                      child: Center(child: Text('Error: $err')),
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
}

class _BomCard extends StatelessWidget {
  const _BomCard({
    required this.bom,
    this.isDeleting = false,
    this.onLongPress,
  });

  final BomHeaderDto bom;
  final bool isDeleting;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final isEffective = bom.isEffectiveNow;

    return Material(
      color: SemanticColors.surface,
      borderRadius: BorderRadius.circular(Radii.md),
      child: InkWell(
        onTap: isDeleting ? null : () => context.push('/bom/${bom.id}'),
        onLongPress: isDeleting ? null : onLongPress,
        borderRadius: BorderRadius.circular(Radii.md),
        child: Container(
          padding: const EdgeInsets.all(Spacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(
              color: isDeleting
                  ? SemanticColors.danger.withValues(alpha: 0.4)
                  : SemanticColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isEffective
                          ? SemanticColors.success.withValues(alpha: 0.12)
                          : SemanticColors.background,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isEffective ? 'ACTIVE' : 'INACTIVE',
                      style: TextStyle(
                        color: isEffective
                            ? SemanticColors.success
                            : SemanticColors.textMuted,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: BrandColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Text(
                      'v${bom.versionNo}',
                      style: const TextStyle(
                        color: BrandColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(
                      bom.bomCode,
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: SemanticColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                bom.finishedProductName ?? 'Finished Good #${bom.finishedProductId}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: SemanticColors.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isDeleting
                    ? 'Deleting recipe...'
                    : 'Batch: ${bom.batchSize.toStringAsFixed(0)} ${bom.finishedProductUnit ?? "Units"} · ${bom.componentCount} components',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: isDeleting
                      ? SemanticColors.danger
                      : SemanticColors.textMuted,
                ),
              ),
              const Divider(height: 16, color: SemanticColors.border),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Batch Cost',
                          style: TextStyle(fontSize: 11, color: SemanticColors.textMuted),
                        ),
                        Text(
                          '₹${bom.totalBatchCost.toStringAsFixed(2)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: SemanticColors.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Cost / Unit',
                          style: TextStyle(fontSize: 11, color: SemanticColors.textMuted),
                        ),
                        Text(
                          '₹${bom.costPerUnit.toStringAsFixed(3)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: BrandColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: SemanticColors.textMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
