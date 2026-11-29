import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/waste/application/providers/waste_providers.dart';
import 'package:durvaeco/features/waste/data/models/waste_reason_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WasteReasonScreen extends ConsumerStatefulWidget {
  const WasteReasonScreen({super.key});

  @override
  ConsumerState<WasteReasonScreen> createState() => _WasteReasonScreenState();
}

class _WasteReasonScreenState extends ConsumerState<WasteReasonScreen> {
  int? _deletingId;

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    String? errorText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      errorText: errorText,
      labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
      filled: true,
      fillColor: SemanticColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: const BorderSide(color: SemanticColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: const BorderSide(color: SemanticColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: const BorderSide(color: BrandColors.primary, width: 1.5),
      ),
    );
  }

  Future<void> _openReasonSheet({WasteReasonDto? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.reasonName ?? '');
    String? nameError;
    String? errorMsg;
    var isSaving = false;
    final isEdit = existing != null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SemanticColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.lg)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.sm,
                Spacing.md,
                Spacing.md + bottomInset,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: Spacing.md),
                      decoration: BoxDecoration(
                        color: SemanticColors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Text(
                    isEdit ? 'Edit Waste Reason' : 'Add Waste Reason',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: SemanticColors.text,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  if (errorMsg != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: Spacing.sm),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: SemanticColors.danger.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(Radii.sm),
                        border: Border.all(
                          color: SemanticColors.danger.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 16,
                            color: SemanticColors.danger,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              errorMsg!,
                              style: const TextStyle(
                                color: SemanticColors.danger,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: SemanticColors.text,
                    ),
                    decoration: _fieldDecoration(
                      label: 'Reason Name *',
                      hint: 'e.g. Mold Overheat Scorching',
                      errorText: nameError,
                    ),
                    onChanged: (_) {
                      if (nameError != null) {
                        setSheetState(() => nameError = null);
                      }
                    },
                  ),
                  const SizedBox(height: Spacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: isSaving
                            ? null
                            : () => Navigator.of(sheetCtx).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: Spacing.sm),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: BrandColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Radii.md),
                          ),
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                final name = nameCtrl.text.trim();
                                if (name.isEmpty) {
                                  setSheetState(
                                    () => nameError = 'Reason name is required',
                                  );
                                  return;
                                }

                                setSheetState(() {
                                  isSaving = true;
                                  errorMsg = null;
                                });

                                final dto = WasteReasonDto(
                                  id: existing?.id ?? 0,
                                  reasonName: name,
                                  isActive: existing?.isActive ?? true,
                                );

                                final repo = ref.read(wasteRepositoryProvider);
                                final result = isEdit
                                    ? await repo.updateReason(existing.id, dto)
                                    : await repo.createReason(dto);

                                if (result.isSuccess && sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop();
                                  try {
                                    final _ = await ref.refresh(
                                      activeWasteReasonsProvider.future,
                                    );
                                  } catch (_) {}
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEdit
                                              ? 'Waste reason updated'
                                              : 'Waste reason added',
                                        ),
                                        backgroundColor: SemanticColors.success,
                                      ),
                                    );
                                  }
                                } else {
                                  final err = result.failureOrNull?.message ??
                                      'Failed to save waste reason';
                                  if (sheetCtx.mounted) {
                                    setSheetState(() {
                                      isSaving = false;
                                      errorMsg = err;
                                    });
                                  }
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(isEdit ? 'Update Reason' : 'Save Reason'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(WasteReasonDto reason) async {
    if (_deletingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Waste Reason?'),
        content: Text(
          'Reason "${reason.reasonName}" will be permanently deleted. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SemanticColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Reason'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = reason.id);
    final result = await ref.read(wasteRepositoryProvider).deleteReason(reason.id);
    if (result.isSuccess && mounted) {
      try {
        final _ = await ref.refresh(activeWasteReasonsProvider.future);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _deletingId = null);

    result.when(
      success: (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Waste reason deleted'),
          backgroundColor: SemanticColors.success,
        ),
      ),
      failure: (err) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err.message),
          backgroundColor: SemanticColors.danger,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reasonsAsync = ref.watch(activeWasteReasonsProvider);

    return Scaffold(
      appBar: AppTopBar(
        title: 'Waste & Scrap Reasons',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Add Waste Reason',
            onPressed: () => _openReasonSheet(),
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
              onRefresh: () async => ref.invalidate(activeWasteReasonsProvider),
              child: reasonsAsync.when(
                data: (reasons) {
                  if (reasons.isEmpty) {
                    return ListView(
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
                                    Icons.rule_folder_outlined,
                                    size: 52,
                                    color: SemanticColors.textMuted,
                                  ),
                                  const SizedBox(height: Spacing.md),
                                  const Text(
                                    'No waste reasons yet',
                                    style: TextStyle(
                                      fontSize: FontSizes.body,
                                      fontWeight: FontWeight.w600,
                                      color: SemanticColors.text,
                                    ),
                                  ),
                                  const SizedBox(height: Spacing.xs),
                                  const Text(
                                    'Add standardized defect or scrap reasons to use when logging waste.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: SemanticColors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: Spacing.md),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: BrandColors.primary,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () => _openReasonSheet(),
                                    icon: const Icon(Icons.add, size: 18),
                                    label: const Text('Add Reason'),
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
                    itemCount: reasons.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: Spacing.sm),
                    itemBuilder: (ctx, index) {
                      final reason = reasons[index];
                      final isDeleting = _deletingId == reason.id;

                      return Dismissible(
                        key: ValueKey('waste_reason_${reason.id}'),
                        direction: isDeleting
                            ? DismissDirection.none
                            : DismissDirection.startToEnd,
                        background: Container(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(
                            horizontal: Spacing.lg,
                          ),
                          decoration: BoxDecoration(
                            color: BrandColors.primary,
                            borderRadius: BorderRadius.circular(Radii.md),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.edit_outlined, color: Colors.white),
                              SizedBox(width: Spacing.xs),
                              Text(
                                'Edit Reason',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        confirmDismiss: (_) async {
                          await _openReasonSheet(existing: reason);
                          return false;
                        },
                        child: Material(
                          color: SemanticColors.surface,
                          borderRadius: BorderRadius.circular(Radii.md),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(Radii.md),
                            onTap: isDeleting
                                ? null
                                : () => _openReasonSheet(existing: reason),
                            onLongPress: isDeleting
                                ? null
                                : () => _confirmDelete(reason),
                            child: Container(
                              padding: const EdgeInsets.all(Spacing.md),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(Radii.md),
                                border: Border.all(
                                  color: isDeleting
                                      ? SemanticColors.danger
                                          .withValues(alpha: 0.4)
                                      : SemanticColors.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: SemanticColors.warning
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Icon(
                                      Icons.warning_amber_rounded,
                                      size: 20,
                                      color: SemanticColors.warning,
                                    ),
                                  ),
                                  const SizedBox(width: Spacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          reason.reasonName,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 15,
                                            color: SemanticColors.text,
                                          ),
                                        ),
                                        if (reason.description != null &&
                                            reason.description!
                                                .trim()
                                                .isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            reason.description!.trim(),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: FontSizes.caption,
                                              color: SemanticColors.textMuted,
                                            ),
                                          ),
                                        ],
                                        if (isDeleting) ...[
                                          const SizedBox(height: 2),
                                          const Text(
                                            'Deleting reason...',
                                            style: TextStyle(
                                              fontSize: FontSizes.caption,
                                              color: SemanticColors.danger,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 20,
                                      color: SemanticColors.danger,
                                    ),
                                    tooltip: 'Delete Reason',
                                    onPressed: isDeleting
                                        ? null
                                        : () => _confirmDelete(reason),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
                loading: () => const ShimmerList(itemCount: 8, cardHeight: 72),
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
                                'Unable to load waste reasons',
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
                                    ref.invalidate(activeWasteReasonsProvider),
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
}
