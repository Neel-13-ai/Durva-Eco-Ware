import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/expenses/application/expense_form_controller.dart';
import 'package:durvaeco/features/expenses/application/expense_providers.dart';
import 'package:durvaeco/features/expenses/data/models/expense_category_dto.dart';
import 'package:durvaeco/features/expenses/data/models/expense_dto.dart';
import 'package:durvaeco/features/masters/application/providers/master_providers.dart';
import 'package:durvaeco/features/masters/data/models/warehouse_dto.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/payment_method_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExpenseFormScreen extends ConsumerStatefulWidget {
  final ExpenseDto? existingExpense;

  const ExpenseFormScreen({super.key, this.existingExpense});

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _expenseNoCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _vendorCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _submitted = false;

  static const _inputTextStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: SemanticColors.text,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = ref.read(expenseFormControllerProvider.notifier);
      if (widget.existingExpense != null) {
        controller.initForEdit(widget.existingExpense!);
        _expenseNoCtrl.text = widget.existingExpense!.expenseNumber;
        _amountCtrl.text = widget.existingExpense!.amount.toString();
        _vendorCtrl.text = widget.existingExpense!.vendorName ?? '';
        _refCtrl.text = widget.existingExpense!.referenceNo ?? '';
        _descCtrl.text = widget.existingExpense!.description ?? '';
      } else {
        controller.initForCreate();
        final generated =
            'EXP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
        _expenseNoCtrl.text = generated;
        controller.updateExpenseNumber(generated);
      }
    });
  }

  @override
  void dispose() {
    _expenseNoCtrl.dispose();
    _amountCtrl.dispose();
    _vendorCtrl.dispose();
    _refCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      labelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: SemanticColors.textMuted,
      ),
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

  Widget _sectionCard({required String title, required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: SemanticColors.border),
      ),
      padding: const EdgeInsets.all(Spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: BrandColors.primary,
            ),
          ),
          const SizedBox(height: Spacing.md),
          ...children,
        ],
      ),
    );
  }

  Widget _emptyLookupNotice(String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        message,
        style: const TextStyle(
          fontSize: 12,
          color: SemanticColors.warning,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(expenseFormControllerProvider);
    final formNotifier = ref.read(expenseFormControllerProvider.notifier);

    final categoriesAsync = ref.watch(activeExpenseCategoriesProvider);
    final warehousesAsync = ref.watch(warehousesListProvider);
    final paymentMethodsAsync = ref.watch(paymentMethodsListProvider);

    final isInitialLoading = categoriesAsync.isLoading ||
        warehousesAsync.isLoading ||
        paymentMethodsAsync.isLoading;

    final isSubmitting = formState.formStatus == ExpenseFormStatus.submitting;

    return Scaffold(
      appBar: AppTopBar(
        title: widget.existingExpense != null
            ? 'Edit Expense Voucher'
            : 'New Expense Voucher',
      ),
      backgroundColor: SemanticColors.background,
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.md,
            vertical: Spacing.sm,
          ),
          decoration: const BoxDecoration(
            color: SemanticColors.surface,
            border: Border(top: BorderSide(color: SemanticColors.border)),
          ),
          child: SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: (isSubmitting || isInitialLoading)
                  ? null
                  : () async {
                      if (!_submitted) {
                        setState(() => _submitted = true);
                      }
                      if (!(_formKey.currentState?.validate() ?? false)) return;
                      final success = await formNotifier.submit();
                      if (!context.mounted) return;
                      if (success) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              widget.existingExpense != null
                                  ? 'Expense updated'
                                  : 'Expense voucher logged',
                            ),
                            backgroundColor: SemanticColors.success,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        Navigator.of(context).pop();
                      } else {
                        final failure =
                            ref.read(expenseFormControllerProvider).failure;
                        if (failure != null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(failure.message),
                              backgroundColor: SemanticColors.danger,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: BrandColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.md),
                ),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      widget.existingExpense != null
                          ? 'Update Expense Voucher'
                          : 'Save Expense Voucher',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ),
      ),
      body: isInitialLoading
          ? const _ExpenseFormShimmer()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(Spacing.md),
              child: Form(
                key: _formKey,
                autovalidateMode: _submitted
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _sectionCard(
                      title: 'Voucher & Classification',
                      children: [
                        TextFormField(
                          controller: _expenseNoCtrl,
                          style: _inputTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Voucher Number *',
                            hint: 'e.g. EXP-10024',
                            suffixIcon: widget.existingExpense == null
                                ? TextButton(
                                    onPressed: () {
                                      final generated =
                                          'EXP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                                      _expenseNoCtrl.text = generated;
                                      formNotifier
                                          .updateExpenseNumber(generated);
                                    },
                                    child: const Text('Auto'),
                                  )
                                : null,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Voucher number is required'
                              : null,
                          onChanged: formNotifier.updateExpenseNumber,
                        ),
                        const SizedBox(height: Spacing.md),
                        categoriesAsync.when(
                          data: (List<ExpenseCategoryDto> categories) {
                            final selectedCategory = categories.any(
                              (c) => c.id == formState.expenseCategoryId,
                            )
                                ? formState.expenseCategoryId
                                : null;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DropdownButtonFormField<int>(
                                  isExpanded: true,
                                  initialValue: selectedCategory,
                                  style: _inputTextStyle,
                                  decoration: _fieldDecoration(
                                    label: 'Expense Category *',
                                  ),
                                  items: categories
                                      .map(
                                        (c) => DropdownMenuItem(
                                          value: c.id,
                                          child: Text(
                                            c.categoryName,
                                            style: _inputTextStyle,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  validator: (v) => (v == null || v <= 0)
                                      ? 'Please select an expense category'
                                      : null,
                                  onChanged: (val) {
                                    if (val != null) {
                                      formNotifier.updateCategory(val);
                                    }
                                  },
                                ),
                                if (categories.isEmpty)
                                  _emptyLookupNotice(
                                    'No expense categories found. Add one in Expense Categories first.',
                                  ),
                              ],
                            );
                          },
                          loading: () => const ShimmerDropdown(
                            labelText: 'Expense Category *',
                          ),
                          error: (_, __) => _emptyLookupNotice(
                            'Unable to load expense categories. Pull back and retry.',
                          ),
                        ),
                        const SizedBox(height: Spacing.md),
                        warehousesAsync.when(
                          data: (List<WarehouseDto> warehouses) {
                            final selectedWarehouse = warehouses.any(
                              (w) => w.id == formState.warehouseId,
                            )
                                ? formState.warehouseId
                                : null;
                            return DropdownButtonFormField<int>(
                              isExpanded: true,
                              initialValue: selectedWarehouse,
                              style: _inputTextStyle,
                              decoration: _fieldDecoration(
                                label: 'Warehouse / Location (Optional)',
                              ),
                              items: warehouses
                                  .map(
                                    (w) => DropdownMenuItem(
                                      value: w.id,
                                      child: Text(
                                        w.name,
                                        style: _inputTextStyle,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: formNotifier.updateWarehouse,
                            );
                          },
                          loading: () => const ShimmerDropdown(
                            labelText: 'Warehouse / Location (Optional)',
                          ),
                          error: (_, __) => _emptyLookupNotice(
                            'Unable to load warehouses.',
                          ),
                        ),
                        const SizedBox(height: Spacing.md),
                        InkWell(
                          borderRadius: BorderRadius.circular(Radii.md),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate:
                                  formState.expenseDate ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              formNotifier.updateDate(picked);
                            }
                          },
                          child: InputDecorator(
                            decoration: _fieldDecoration(
                              label: 'Expense Date',
                              prefixIcon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                                color: BrandColors.primary,
                              ),
                              suffixIcon: const Icon(
                                Icons.chevron_right,
                                color: SemanticColors.textMuted,
                              ),
                            ),
                            child: Text(
                              _formatDate(
                                formState.expenseDate ?? DateTime.now(),
                              ),
                              style: _inputTextStyle,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.md),
                    _sectionCard(
                      title: 'Payment & Notes',
                      children: [
                        TextFormField(
                          controller: _amountCtrl,
                          style: _inputTextStyle,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: _fieldDecoration(
                            label: 'Expense Amount (₹) *',
                            hint: '0.00',
                            prefixIcon: const Icon(
                              Icons.currency_rupee,
                              size: 18,
                            ),
                          ),
                          validator: (v) {
                            final parsed = double.tryParse(v?.trim() ?? '');
                            if (parsed == null || parsed <= 0) {
                              return 'Enter a valid amount greater than 0';
                            }
                            return null;
                          },
                          onChanged: (v) => formNotifier
                              .updateAmount(double.tryParse(v) ?? 0.0),
                        ),
                        const SizedBox(height: Spacing.xs),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            500.0,
                            1000.0,
                            2500.0,
                            5000.0,
                            10000.0,
                          ].map((amt) {
                            return ActionChip(
                              label: Text(
                                '₹${amt.toStringAsFixed(0)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              onPressed: () {
                                _amountCtrl.text = amt.toStringAsFixed(0);
                                formNotifier.updateAmount(amt);
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: Spacing.md),
                        paymentMethodsAsync.when(
                          data: (List<PaymentMethodDto> methods) {
                            final selectedMethod = methods.any(
                              (m) => m.id == formState.paymentMethodId,
                            )
                                ? formState.paymentMethodId
                                : null;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DropdownButtonFormField<int>(
                                  isExpanded: true,
                                  initialValue: selectedMethod,
                                  style: _inputTextStyle,
                                  decoration: _fieldDecoration(
                                    label: 'Payment Method *',
                                  ),
                                  items: methods
                                      .map(
                                        (m) => DropdownMenuItem(
                                          value: m.id,
                                          child: Text(
                                            m.methodName,
                                            style: _inputTextStyle,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  validator: (v) => (v == null || v <= 0)
                                      ? 'Please select a payment method'
                                      : null,
                                  onChanged: (val) {
                                    if (val != null) {
                                      formNotifier.updatePaymentMethod(val);
                                    }
                                  },
                                ),
                                if (methods.isEmpty)
                                  _emptyLookupNotice(
                                    'No payment methods found.',
                                  ),
                              ],
                            );
                          },
                          loading: () => const ShimmerDropdown(
                            labelText: 'Payment Method *',
                          ),
                          error: (_, __) => _emptyLookupNotice(
                            'Unable to load payment methods.',
                          ),
                        ),
                        const SizedBox(height: Spacing.md),
                        TextFormField(
                          controller: _vendorCtrl,
                          style: _inputTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Vendor / Payee Name',
                            hint: 'Optional payee or supplier',
                          ),
                          onChanged: formNotifier.updateVendorName,
                        ),
                        const SizedBox(height: Spacing.md),
                        TextFormField(
                          controller: _refCtrl,
                          style: _inputTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Bill / Receipt / Ref No',
                            hint: 'Optional invoice or UTR reference',
                          ),
                          onChanged: formNotifier.updateReferenceNo,
                        ),
                        const SizedBox(height: Spacing.md),
                        TextFormField(
                          controller: _descCtrl,
                          style: _inputTextStyle,
                          maxLines: 2,
                          decoration: _fieldDecoration(
                            label: 'Description / Purpose',
                            hint: 'Optional notes about this expense',
                          ),
                          onChanged: formNotifier.updateDescription,
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.lg),
                  ],
                ),
              ),
            ),
    );
  }
}

class _ExpenseFormShimmer extends StatelessWidget {
  const _ExpenseFormShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Container(
          decoration: BoxDecoration(
            color: SemanticColors.surface,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: SemanticColors.border),
          ),
          padding: const EdgeInsets.all(Spacing.md),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: 160, height: 18),
              SizedBox(height: Spacing.md),
              ShimmerBox(height: 48, borderRadius: Radii.md),
              SizedBox(height: Spacing.md),
              ShimmerBox(height: 48, borderRadius: Radii.md),
              SizedBox(height: Spacing.md),
              ShimmerBox(height: 48, borderRadius: Radii.md),
              SizedBox(height: Spacing.md),
              ShimmerBox(height: 48, borderRadius: Radii.md),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        Container(
          decoration: BoxDecoration(
            color: SemanticColors.surface,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: SemanticColors.border),
          ),
          padding: const EdgeInsets.all(Spacing.md),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: 140, height: 18),
              SizedBox(height: Spacing.md),
              ShimmerBox(height: 48, borderRadius: Radii.md),
              SizedBox(height: Spacing.md),
              ShimmerBox(height: 48, borderRadius: Radii.md),
              SizedBox(height: Spacing.md),
              ShimmerBox(height: 68, borderRadius: Radii.md),
            ],
          ),
        ),
      ],
    );
  }
}
