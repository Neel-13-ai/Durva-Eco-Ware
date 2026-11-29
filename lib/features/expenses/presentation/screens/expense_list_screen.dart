import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/expenses/application/expense_providers.dart';
import 'package:durvaeco/features/expenses/data/models/expense_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ExpenseListScreen extends ConsumerStatefulWidget {
  const ExpenseListScreen({super.key});

  @override
  ConsumerState<ExpenseListScreen> createState() => _ExpenseListScreenState();
}

class _ExpenseListScreenState extends ConsumerState<ExpenseListScreen> {
  int? _selectedCategoryId;
  String _search = '';
  final _searchCtrl = TextEditingController();
  final Set<int> _deletingIds = <int>{};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openEdit(ExpenseDto exp) async {
    await context.push('/expenses/edit', extra: exp);
    if (mounted) {
      ref.invalidate(expensesListProvider);
    }
  }

  Future<void> _showDeleteConfirmation(ExpenseDto exp) async {
    if (_deletingIds.contains(exp.id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Expense Voucher?'),
        content: Text(
          'Voucher ${exp.expenseNumber} for ₹${exp.amount.toStringAsFixed(2)} will be permanently deleted. This action cannot be undone.',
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
    setState(() => _deletingIds.add(exp.id));

    final messenger = ScaffoldMessenger.of(context);
    final result =
        await ref.read(expenseRepositoryProvider).deleteExpense(exp.id);
    if (!mounted) return;
    setState(() => _deletingIds.remove(exp.id));

    result.when(
      success: (_) {
        ref.invalidate(expensesListProvider);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Expense deleted'),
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

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(expensesListProvider);
    final categoriesAsync = ref.watch(expenseCategoriesProvider);

    final categoryNameById = <int, String>{
      for (final c in categoriesAsync.valueOrNull ?? const [])
        (c as dynamic).id as int: (c as dynamic).categoryName as String,
    };

    return Scaffold(
      appBar: AppTopBar(
        title: 'Expense Management',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Log Expense',
            onPressed: () async {
              await context.push('/expenses/new');
              if (mounted) {
                ref.invalidate(expensesListProvider);
              }
            },
          ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: Column(
        children: [
          if (_deletingIds.isNotEmpty)
            const LinearProgressIndicator(
              minHeight: 2,
              color: BrandColors.primary,
            ),
          Expanded(
            child: RefreshIndicator(
              color: BrandColors.primary,
              onRefresh: () async {
                ref.invalidate(expensesListProvider);
                ref.invalidate(expenseCategoriesProvider);
              },
              child: expensesAsync.when(
                data: (List<ExpenseDto> allExpenses) {
                  final filtered = allExpenses.where((e) {
                    final resolvedCat = e.categoryName ??
                        categoryNameById[e.expenseCategoryId] ??
                        '';
                    final q = _search.toLowerCase();
                    final matchesSearch = q.isEmpty ||
                        e.expenseNumber.toLowerCase().contains(q) ||
                        (e.vendorName?.toLowerCase().contains(q) ?? false) ||
                        resolvedCat.toLowerCase().contains(q) ||
                        (e.description?.toLowerCase().contains(q) ?? false);

                    if (!matchesSearch) return false;
                    if (_selectedCategoryId != null &&
                        e.expenseCategoryId != _selectedCategoryId) {
                      return false;
                    }
                    return true;
                  }).toList();

                  final totalExpenseAmount =
                      allExpenses.fold(0.0, (sum, e) => sum + e.amount);
                  final avgExpense = allExpenses.isNotEmpty
                      ? totalExpenseAmount / allExpenses.length
                      : 0.0;

                  return ListView(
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
                        child: Row(
                          children: [
                            Expanded(
                              child: _SummaryCell(
                                label: 'Total Outflow',
                                value:
                                    '₹${totalExpenseAmount.toStringAsFixed(0)}',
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
                                label: 'Vouchers',
                                value: '${allExpenses.length}',
                                color: SemanticColors.info,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 48,
                              color: SemanticColors.border,
                            ),
                            Expanded(
                              child: _SummaryCell(
                                label: 'Avg / Entry',
                                value: '₹${avgExpense.toStringAsFixed(0)}',
                                color: BrandColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: Spacing.md),

                      // Search Input
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.md,
                        ),
                        child: TextField(
                          controller: _searchCtrl,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: SemanticColors.text,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                'Search voucher #, payee, category, purpose...',
                            hintStyle: const TextStyle(
                              fontSize: 13,
                              color: SemanticColors.textMuted,
                            ),
                            prefixIcon: const Icon(
                              Icons.search,
                              size: 20,
                              color: SemanticColors.textMuted,
                            ),
                            suffixIcon: _search.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    tooltip: 'Clear search',
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _search = '');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: SemanticColors.surface,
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
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(Radii.md),
                              borderSide: const BorderSide(
                                color: BrandColors.primary,
                                width: 1.5,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          onChanged: (v) => setState(() => _search = v.trim()),
                        ),
                      ),

                      // Edge-to-edge Category Filter Chips (no outer box)
                      categoriesAsync.when(
                        data: (cats) {
                          if (cats.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: Spacing.sm),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: Spacing.md,
                              ),
                              child: Row(
                                children: [
                                  ChoiceChip(
                                    label: const Text('All'),
                                    selected: _selectedCategoryId == null,
                                    showCheckmark: false,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    selectedColor: BrandColors.primary,
                                    backgroundColor: SemanticColors.surface,
                                    side: BorderSide(
                                      color: _selectedCategoryId == null
                                          ? BrandColors.primary
                                          : SemanticColors.border,
                                    ),
                                    labelStyle: TextStyle(
                                      color: _selectedCategoryId == null
                                          ? Colors.white
                                          : SemanticColors.text,
                                      fontWeight: _selectedCategoryId == null
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      fontSize: 12.5,
                                    ),
                                    onSelected: (_) => setState(
                                      () => _selectedCategoryId = null,
                                    ),
                                  ),
                                  for (final c in cats) ...[
                                    const SizedBox(width: 8),
                                    ChoiceChip(
                                      label: Text(c.categoryName),
                                      selected: _selectedCategoryId == c.id,
                                      showCheckmark: false,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      selectedColor: BrandColors.primary,
                                      backgroundColor: SemanticColors.surface,
                                      side: BorderSide(
                                        color: _selectedCategoryId == c.id
                                            ? BrandColors.primary
                                            : SemanticColors.border,
                                      ),
                                      labelStyle: TextStyle(
                                        color: _selectedCategoryId == c.id
                                            ? Colors.white
                                            : SemanticColors.text,
                                        fontWeight: _selectedCategoryId == c.id
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        fontSize: 12.5,
                                      ),
                                      onSelected: (_) => setState(
                                        () => _selectedCategoryId = c.id,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const SizedBox.shrink(),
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
                                'Expense Vouchers',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: SemanticColors.text,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${filtered.length} ${filtered.length == 1 ? 'entry' : 'entries'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: SemanticColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: Spacing.sm),

                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.md,
                        ),
                        child: filtered.isEmpty
                            ? Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Spacing.lg,
                                  vertical: Spacing.xl,
                                ),
                                decoration: BoxDecoration(
                                  color: SemanticColors.surface,
                                  borderRadius:
                                      BorderRadius.circular(Radii.md),
                                  border: Border.all(
                                    color: SemanticColors.border,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    const Icon(
                                      Icons.receipt_long_outlined,
                                      size: 42,
                                      color: SemanticColors.textMuted,
                                    ),
                                    const SizedBox(height: Spacing.sm),
                                    Text(
                                      allExpenses.isEmpty
                                          ? 'No expense vouchers yet'
                                          : 'No matching expenses',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: SemanticColors.text,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      allExpenses.isEmpty
                                          ? 'Log operating expenses like fuel, utilities, and maintenance.'
                                          : 'Try clearing your search or category filter.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: SemanticColors.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: Spacing.md),
                                    if (allExpenses.isEmpty)
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: BrandColors.primary,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () async {
                                          await context.push('/expenses/new');
                                          if (mounted) {
                                            ref.invalidate(
                                              expensesListProvider,
                                            );
                                          }
                                        },
                                        icon: const Icon(Icons.add, size: 18),
                                        label: const Text('Log Expense'),
                                      )
                                    else
                                      OutlinedButton(
                                        onPressed: () {
                                          _searchCtrl.clear();
                                          setState(() {
                                            _search = '';
                                            _selectedCategoryId = null;
                                          });
                                        },
                                        child: const Text('Clear Filters'),
                                      ),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: Spacing.sm),
                                itemBuilder: (ctx, index) {
                                  final exp = filtered[index];
                                  final isDeleting =
                                      _deletingIds.contains(exp.id);
                                  final categoryLabel = exp.categoryName ??
                                      categoryNameById[
                                          exp.expenseCategoryId] ??
                                      'Uncategorized';

                                  return Dismissible(
                                    key: ValueKey('expense_${exp.id}_$index'),
                                    direction: isDeleting
                                        ? DismissDirection.none
                                        : DismissDirection.horizontal,
                                    background: Container(
                                      decoration: BoxDecoration(
                                        color: BrandColors.primary,
                                        borderRadius:
                                            BorderRadius.circular(Radii.md),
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
                                        borderRadius:
                                            BorderRadius.circular(Radii.md),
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
                                      if (direction ==
                                          DismissDirection.startToEnd) {
                                        await _openEdit(exp);
                                        return false;
                                      }
                                      if (direction ==
                                          DismissDirection.endToStart) {
                                        await _showDeleteConfirmation(exp);
                                        return false;
                                      }
                                      return false;
                                    },
                                    child: _ExpenseVoucherRow(
                                      exp: exp,
                                      categoryLabel: categoryLabel,
                                      formattedDate:
                                          _formatDate(exp.expenseDate),
                                      isDeleting: isDeleting,
                                      onTap: () => _openEdit(exp),
                                      onLongPress: () =>
                                          _showDeleteConfirmation(exp),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
                loading: () => const ShimmerList(itemCount: 8, cardHeight: 80),
                error: (err, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.5,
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
                                'Unable to load expenses',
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
                                    ref.invalidate(expensesListProvider),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                fontSize: 16,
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

class _ExpenseVoucherRow extends StatelessWidget {
  const _ExpenseVoucherRow({
    required this.exp,
    required this.categoryLabel,
    required this.formattedDate,
    required this.isDeleting,
    required this.onTap,
    required this.onLongPress,
  });

  final ExpenseDto exp;
  final String categoryLabel;
  final String formattedDate;
  final bool isDeleting;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final hasVendor =
        exp.vendorName != null && exp.vendorName!.trim().isNotEmpty;
    final hasDesc =
        exp.description != null && exp.description!.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: SemanticColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: isDeleting ? null : onTap,
        onLongPress: isDeleting ? null : onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Voucher Number + Amount
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      exp.expenseNumber,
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
                    '₹${exp.amount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: SemanticColors.danger,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Row 2: Category badge + Payee + Date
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
                      color: BrandColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Text(
                      categoryLabel,
                      style: const TextStyle(
                        color: BrandColors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  if (hasVendor)
                    Text(
                      exp.vendorName!.trim(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: SemanticColors.text,
                      ),
                    ),
                  Text(
                    '• $formattedDate',
                    style: const TextStyle(
                      fontSize: 12,
                      color: SemanticColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Row 3: Payment Method + Optional Description
              Text(
                hasDesc
                    ? '${exp.paymentMethodName ?? 'Paid'} • ${exp.description!.trim()}'
                    : (exp.paymentMethodName ?? 'Paid'),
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
