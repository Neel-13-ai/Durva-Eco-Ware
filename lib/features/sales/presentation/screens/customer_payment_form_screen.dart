import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/customer_dto.dart';
import 'package:durvaeco/features/partners/data/models/payment_method_dto.dart';
import 'package:durvaeco/features/sales/application/sales_providers.dart';
import 'package:durvaeco/features/sales/data/models/customer_payment_dto.dart';
import 'package:durvaeco/features/sales/data/models/sale_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CustomerPaymentFormScreen extends ConsumerStatefulWidget {
  const CustomerPaymentFormScreen({
    super.key,
    this.prefilledSale,
    this.prefilledCustomerId,
    this.existingPayment,
  });

  final SaleDto? prefilledSale;
  final int? prefilledCustomerId;
  final CustomerPaymentDto? existingPayment;

  @override
  ConsumerState<CustomerPaymentFormScreen> createState() =>
      _CustomerPaymentFormScreenState();
}

class _CustomerPaymentFormScreenState
    extends ConsumerState<CustomerPaymentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _receiptCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  int? _selectedCustomerId;
  int? _selectedSaleId;
  int? _selectedPaymentMethodId;
  DateTime _paymentDate = DateTime.now();
  bool _isSubmitting = false;
  bool _submitted = false;

  bool get _isEditing => widget.existingPayment != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingPayment;
    if (existing != null) {
      _receiptCtrl.text = existing.receiptNumber;
      _selectedCustomerId = existing.customerId;
      _selectedSaleId = existing.saleId;
      _selectedPaymentMethodId = existing.paymentMethodId;
      _paymentDate = existing.paymentDate;
      _amountCtrl.text = existing.amount.toStringAsFixed(2);
      _refCtrl.text = existing.referenceNo ?? '';
      _notesCtrl.text = existing.notes ?? '';
    } else if (widget.prefilledSale != null) {
      _selectedSaleId = widget.prefilledSale!.id;
      _selectedCustomerId = widget.prefilledSale!.customerId;
      _amountCtrl.text =
          widget.prefilledSale!.outstandingBalance.toStringAsFixed(2);
    } else if (widget.prefilledCustomerId != null) {
      _selectedCustomerId = widget.prefilledCustomerId;
    }
  }

  @override
  void dispose() {
    _receiptCtrl.dispose();
    _amountCtrl.dispose();
    _refCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    IconData? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 18) : null,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: SemanticColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedCustomerId == null ||
        _selectedSaleId == null ||
        _selectedPaymentMethodId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select Customer, Invoice, and Payment Method'),
          backgroundColor: SemanticColors.danger,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final payment = CustomerPaymentDto(
      id: widget.existingPayment?.id ?? 0,
      receiptNumber: _receiptCtrl.text.trim(),
      customerId: _selectedCustomerId!,
      saleId: _selectedSaleId!,
      paymentDate: _paymentDate,
      amount: amount,
      paymentMethodId: _selectedPaymentMethodId!,
      referenceNo: _refCtrl.text.trim().isEmpty ? null : _refCtrl.text.trim(),
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
    );

    final repo = ref.read(customerPaymentRepositoryProvider);
    final result = _isEditing
        ? await repo.updateCustomerPayment(widget.existingPayment!.id, payment)
        : await repo.createPayment(payment);
    if (!mounted) return;

    setState(() => _isSubmitting = false);

    await result.when(
      success: (_) async {
        // Sync Sale's paymentStatus on backend so invoice reflects PAID / PARTIALLY_PAID
        final saleId = _selectedSaleId!;
        final saleRes = await ref.read(salesRepositoryProvider).getById(saleId);
        final allPaysRes = await repo.getAll(saleId: saleId);
        final saleObj = saleRes.dataOrNull;
        if (saleObj != null) {
          final totalPaid = (allPaysRes.dataOrNull ?? const <CustomerPaymentDto>[])
              .where((p) => p.saleId == saleId)
              .fold<double>(0.0, (s, p) => s + p.amount);
          final nextPayStatus = (saleObj.totalAmount > 0 && totalPaid >= saleObj.totalAmount - 0.01)
              ? 'PAID'
              : (totalPaid > 0 ? 'PARTIALLY_PAID' : 'PENDING');
          await ref.read(salesRepositoryProvider).updatePaymentStatus(saleId, nextPayStatus);
        }
        if (!mounted) return;

        ref.invalidate(allCustomerPaymentsProvider);
        ref.invalidate(salesListProvider);
        ref.invalidate(saleDetailProvider(saleId));
        ref.invalidate(salePaymentsProvider(saleId));
        ref.invalidate(customerPaymentsProvider(_selectedCustomerId));
        if (_isEditing) {
          ref.invalidate(customerPaymentDetailProvider(widget.existingPayment!.id));
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? 'Payment receipt updated'
                  : 'Customer payment recorded',
            ),
            backgroundColor: SemanticColors.success,
          ),
        );
        if (context.canPop()) {
          context.pop(true);
        } else {
          context.go('/sales/payments');
        }
      },
      failure: (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: ${err.message}'),
            backgroundColor: SemanticColors.danger,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customersListProvider);
    final salesAsync = ref.watch(salesListProvider);
    final paymentMethodsAsync = ref.watch(paymentMethodsListProvider);

    const dropdownTextStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      color: SemanticColors.text,
    );

    return Scaffold(
      appBar: AppTopBar(
        title: _isEditing ? 'Edit Payment Receipt' : 'Record Customer Payment',
        subtitle: _isEditing
            ? 'Update receipt details against invoice'
            : 'Log a payment receipt against a sales invoice',
      ),
      backgroundColor: SemanticColors.background,
      body: Form(
        key: _formKey,
        autovalidateMode: _submitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.md,
            Spacing.md,
            Spacing.lg,
          ),
          children: [
            _FormSectionCard(
              title: 'Receipt & Party',
              icon: Icons.receipt_long_outlined,
              children: [
                TextFormField(
                  controller: _receiptCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: _fieldDecoration(
                    label: 'Receipt Number *',
                    hint: 'e.g. REC-1001',
                    prefixIcon: Icons.tag_outlined,
                    suffixIcon: _isEditing
                        ? null
                        : TextButton(
                            onPressed: () {
                              setState(() {
                                _receiptCtrl.text =
                                    'REC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                              });
                            },
                            child: const Text(
                              'Auto',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                  ),
                  validator: (v) => v?.trim().isEmpty == true
                      ? 'Receipt number is required'
                      : null,
                ),
                const SizedBox(height: Spacing.md),
                customersAsync.when(
                  data: (List<CustomerDto> customers) =>
                      DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: customers.any((c) => c.id == _selectedCustomerId)
                        ? _selectedCustomerId
                        : null,
                    style: dropdownTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Customer *',
                      prefixIcon: Icons.person_outline,
                    ),
                    items: customers
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(
                              c.customerName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (widget.prefilledSale != null || _isEditing)
                        ? null
                        : (val) => setState(() {
                              _selectedCustomerId = val;
                              _selectedSaleId = null;
                            }),
                    validator: (v) =>
                        v == null ? 'Please select a customer' : null,
                  ),
                  loading: () => const ShimmerDropdown(labelText: 'Customer *'),
                  error: (err, _) => Text(
                    'Error loading customers: $err',
                    style: const TextStyle(color: SemanticColors.danger),
                  ),
                ),
                const SizedBox(height: Spacing.md),
                salesAsync.when(
                  data: (List<SaleDto> sales) {
                    final filteredSales = _selectedCustomerId != null
                        ? sales
                            .where((s) => s.customerId == _selectedCustomerId)
                            .toList()
                        : sales;
                    final validSaleId =
                        filteredSales.any((s) => s.id == _selectedSaleId)
                            ? _selectedSaleId
                            : null;
                    final selectedSale = validSaleId != null
                        ? filteredSales.where((s) => s.id == validSaleId).firstOrNull
                        : null;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue: validSaleId,
                          style: dropdownTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Sales Invoice *',
                            prefixIcon: Icons.inventory_2_outlined,
                          ),
                          items: filteredSales
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.id,
                                  child: Text(
                                    '${s.invoiceNumber} · ₹${s.totalAmount.toStringAsFixed(0)}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (widget.prefilledSale != null || _isEditing)
                              ? null
                              : (val) {
                                  final picked = filteredSales
                                      .where((s) => s.id == val)
                                      .firstOrNull;
                                  setState(() {
                                    _selectedSaleId = val;
                                    if (picked != null &&
                                        _amountCtrl.text.trim().isEmpty &&
                                        picked.outstandingBalance > 0) {
                                      _amountCtrl.text = picked.outstandingBalance
                                          .toStringAsFixed(2);
                                    }
                                  });
                                },
                          validator: (v) =>
                              v == null ? 'Please select an invoice' : null,
                        ),
                        if (selectedSale != null) ...[
                          const SizedBox(height: Spacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: SemanticColors.info.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(Radii.sm),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: SemanticColors.info,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Invoice Total: ₹${selectedSale.totalAmount.toStringAsFixed(2)} · Balance Due: ₹${selectedSale.outstandingBalance.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: SemanticColors.info,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                  loading: () =>
                      const ShimmerDropdown(labelText: 'Sales Invoice *'),
                  error: (err, _) => Text(
                    'Error loading sales: $err',
                    style: const TextStyle(color: SemanticColors.danger),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            _FormSectionCard(
              title: 'Amount & Method',
              icon: Icons.payments_outlined,
              children: [
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  decoration: _fieldDecoration(
                    label: 'Payment Amount (₹) *',
                    hint: '0.00',
                    prefixIcon: Icons.currency_rupee,
                  ),
                  validator: (v) {
                    final num = double.tryParse(v ?? '');
                    if (num == null || num <= 0) {
                      return 'Enter valid amount > 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: Spacing.md),
                paymentMethodsAsync.when(
                  data: (List<PaymentMethodDto> methods) =>
                      DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue:
                        methods.any((m) => m.id == _selectedPaymentMethodId)
                            ? _selectedPaymentMethodId
                            : null,
                    style: dropdownTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Payment Method *',
                      prefixIcon: Icons.account_balance_wallet_outlined,
                    ),
                    items: methods
                        .map(
                          (m) => DropdownMenuItem(
                            value: m.id,
                            child: Text(
                              m.methodName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) =>
                        setState(() => _selectedPaymentMethodId = val),
                    validator: (v) =>
                        v == null ? 'Select payment method' : null,
                  ),
                  loading: () =>
                      const ShimmerDropdown(labelText: 'Payment Method *'),
                  error: (err, _) => Text(
                    'Error loading methods: $err',
                    style: const TextStyle(color: SemanticColors.danger),
                  ),
                ),
                const SizedBox(height: Spacing.md),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _paymentDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setState(() => _paymentDate = picked);
                  },
                  borderRadius: BorderRadius.circular(Radii.md),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: SemanticColors.background,
                      borderRadius: BorderRadius.circular(Radii.md),
                      border: Border.all(color: SemanticColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: BrandColors.primary,
                        ),
                        const SizedBox(width: Spacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Payment Date',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: SemanticColors.textMuted,
                                ),
                              ),
                              Text(
                                _formatDate(_paymentDate),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: SemanticColors.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Text(
                          'Change',
                          style: TextStyle(
                            color: BrandColors.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Spacing.md),
                TextFormField(
                  controller: _refCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: _fieldDecoration(
                    label: 'Reference / Transaction No',
                    hint: 'UTR, cheque #, or UPI ref',
                    prefixIcon: Icons.confirmation_number_outlined,
                  ),
                ),
                const SizedBox(height: Spacing.md),
                TextFormField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  textInputAction: TextInputAction.done,
                  decoration: _fieldDecoration(
                    label: 'Notes',
                    hint: 'Optional payment remarks',
                    prefixIcon: Icons.notes_outlined,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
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
            height: 50,
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isSubmitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: BrandColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.md),
                ),
              ),
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded, size: 20),
              label: Text(
                _isSubmitting
                    ? 'Saving...'
                    : (_isEditing ? 'Update Payment Receipt' : 'Save Payment Receipt'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: FontSizes.body,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FormSectionCard extends StatelessWidget {
  const _FormSectionCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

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
          const SizedBox(height: Spacing.md),
          ...children,
        ],
      ),
    );
  }
}
