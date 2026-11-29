import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/expenses/application/expense_providers.dart';
import 'package:durvaeco/features/expenses/data/models/expense_category_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExpenseCategoryScreen extends ConsumerStatefulWidget {
  const ExpenseCategoryScreen({super.key});

  @override
  ConsumerState<ExpenseCategoryScreen> createState() =>
      _ExpenseCategoryScreenState();
}

class _ExpenseCategoryScreenState extends ConsumerState<ExpenseCategoryScreen> {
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

  Future<void> _openCategorySheet({ExpenseCategoryDto? category}) async {
    final nameCtrl = TextEditingController(text: category?.categoryName ?? '');
    String? nameError;
    String? errorMsg;
    var isSaving = false;
    final isEdit = category != null;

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
                    isEdit ? 'Edit Expense Category' : 'Add Expense Category',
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
                      label: 'Category Name *',
                      hint: 'e.g. Fuel & Transport',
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
                                    () => nameError =
                                        'Category name is required',
                                  );
                                  return;
                                }

                                setSheetState(() {
                                  isSaving = true;
                                  errorMsg = null;
                                });

                                final dto = ExpenseCategoryDto(
                                  id: category?.id ?? 0,
                                  categoryName: name,
                                  isActive: category?.isActive ?? true,
                                );

                                final repo =
                                    ref.read(expenseRepositoryProvider);
                                final result = isEdit
                                    ? await repo.updateCategory(
                                        category.id,
                                        dto,
                                      )
                                    : await repo.createCategory(dto);

                                if (result.isSuccess && sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop();
                                  ref.invalidate(
                                    activeExpenseCategoriesProvider,
                                  );
                                  try {
                                    final _ = await ref.refresh(
                                      expenseCategoriesProvider.future,
                                    );
                                  } catch (_) {}
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEdit
                                              ? 'Expense category updated'
                                              : 'Expense category added',
                                        ),
                                        backgroundColor: SemanticColors.success,
                                      ),
                                    );
                                  }
                                } else {
                                  final err = result.failureOrNull?.message ??
                                      'Failed to save expense category';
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
                            : Text(
                                isEdit ? 'Update Category' : 'Save Category',
                              ),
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

  Future<void> _confirmDelete(ExpenseCategoryDto cat) async {
    if (_deletingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Expense Category?'),
        content: Text(
          'Category "${cat.categoryName}" will be permanently deleted. This action cannot be undone.',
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
            child: const Text('Delete Category'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = cat.id);
    final result =
        await ref.read(expenseRepositoryProvider).deleteCategory(cat.id);
    if (result.isSuccess && mounted) {
      ref.invalidate(activeExpenseCategoriesProvider);
      try {
        final _ = await ref.refresh(expenseCategoriesProvider.future);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _deletingId = null);

    result.when(
      success: (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Expense category deleted'),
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
    final categoriesAsync = ref.watch(expenseCategoriesProvider);

    return Scaffold(
      appBar: AppTopBar(
        title: 'Expense Categories',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Add Expense Category',
            onPressed: () => _openCategorySheet(),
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
              onRefresh: () async =>
                  ref.invalidate(expenseCategoriesProvider),
              child: categoriesAsync.when(
                data: (categories) {
                  if (categories.isEmpty) {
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
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.receipt_long_outlined,
                                    size: 48,
                                    color: SemanticColors.textMuted,
                                  ),
                                  const SizedBox(height: Spacing.md),
                                  const Text(
                                    'No expense categories yet',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: SemanticColors.text,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Add categories to classify fuel, utilities, maintenance, and other operating expenses.',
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
                                    onPressed: () => _openCategorySheet(),
                                    icon: const Icon(Icons.add, size: 18),
                                    label: const Text('Add Category'),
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
                    itemCount: categories.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: Spacing.sm),
                    itemBuilder: (ctx, index) {
                      final cat = categories[index];
                      final isDeleting = _deletingId == cat.id;

                      return Container(
                        decoration: BoxDecoration(
                          color: SemanticColors.surface,
                          borderRadius: BorderRadius.circular(Radii.md),
                          border: Border.all(color: SemanticColors.border),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: BrandColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(Radii.sm),
                            ),
                            child: const Icon(
                              Icons.receipt_long_outlined,
                              size: 20,
                              color: BrandColors.primary,
                            ),
                          ),
                          title: Text(
                            cat.categoryName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: SemanticColors.text,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 19,
                                  color: BrandColors.primary,
                                ),
                                tooltip: 'Edit Category',
                                onPressed: isDeleting
                                    ? null
                                    : () => _openCategorySheet(category: cat),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 19,
                                  color: SemanticColors.danger,
                                ),
                                tooltip: 'Delete Category',
                                onPressed: isDeleting
                                    ? null
                                    : () => _confirmDelete(cat),
                              ),
                            ],
                          ),
                          onTap: isDeleting
                              ? null
                              : () => _openCategorySheet(category: cat),
                        ),
                      );
                    },
                  );
                },
                loading: () => const ShimmerList(itemCount: 5),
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
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.cloud_off_outlined,
                                size: 42,
                                color: SemanticColors.textMuted,
                              ),
                              const SizedBox(height: Spacing.sm),
                              const Text(
                                'Unable to load expense categories',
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
                                    ref.invalidate(expenseCategoriesProvider),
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
