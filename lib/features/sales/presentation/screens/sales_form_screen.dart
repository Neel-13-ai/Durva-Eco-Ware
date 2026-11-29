import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/masters/application/providers/master_providers.dart';
import 'package:durvaeco/features/masters/data/models/product_dto.dart';
import 'package:durvaeco/features/masters/data/models/warehouse_dto.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/customer_dto.dart';
import 'package:durvaeco/features/sales/application/sales_form_controller.dart';
import 'package:durvaeco/features/sales/application/sales_providers.dart';
import 'package:durvaeco/features/sales/data/models/sale_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class SalesFormScreen extends ConsumerStatefulWidget {
  const SalesFormScreen({super.key, this.existingSale, this.saleId});

  final SaleDto? existingSale;
  final int? saleId;

  @override
  ConsumerState<SalesFormScreen> createState() => _SalesFormScreenState();
}

class _SalesFormScreenState extends ConsumerState<SalesFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _invoiceCtrl = TextEditingController();
  final _transportCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  // Inline line-item composer state (no modal dialog)
  bool _showItemComposer = false;
  int? _editingItemIndex;
  int? _composerProductId;
  String? _composerError;
  final _itemQtyCtrl = TextEditingController(text: '100');
  final _itemPriceCtrl = TextEditingController();
  final _itemDiscountCtrl = TextEditingController(text: '0');
  final _itemTaxCtrl = TextEditingController(text: '0');

  bool _loadingInitial = false;
  String? _loadError;

  bool get _isEditing =>
      widget.existingSale != null || (widget.saleId != null && widget.saleId! > 0);

  @override
  void initState() {
    super.initState();
    if (widget.existingSale == null &&
        widget.saleId != null &&
        widget.saleId! > 0) {
      _loadingInitial = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = ref.read(salesFormControllerProvider.notifier);
      if (widget.existingSale != null) {
        _populateFromSale(widget.existingSale!);
      } else if (widget.saleId != null && widget.saleId! > 0) {
        _loadSale();
      } else {
        controller.initForCreate();
      }
    });
  }

  Future<void> _loadSale() async {
    final saleId = widget.saleId;
    if (saleId == null || saleId <= 0) return;

    setState(() {
      _loadingInitial = true;
      _loadError = null;
    });

    final result = await ref.read(salesRepositoryProvider).getById(saleId);
    if (!mounted) return;

    result.when(
      success: (sale) {
        _populateFromSale(sale);
        setState(() {
          _loadingInitial = false;
          _loadError = null;
        });
      },
      failure: (f) {
        setState(() {
          _loadingInitial = false;
          _loadError = f.message;
        });
      },
    );
  }

  void _populateFromSale(SaleDto sale) {
    ref.read(salesFormControllerProvider.notifier).initForEdit(sale);
    _invoiceCtrl.text = sale.invoiceNumber;
    _transportCtrl.text =
        sale.transportCharge > 0 ? sale.transportCharge.toString() : '';
    _notesCtrl.text = sale.notes ?? '';
  }

  @override
  void dispose() {
    _invoiceCtrl.dispose();
    _transportCtrl.dispose();
    _notesCtrl.dispose();
    _itemQtyCtrl.dispose();
    _itemPriceCtrl.dispose();
    _itemDiscountCtrl.dispose();
    _itemTaxCtrl.dispose();
    super.dispose();
  }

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

  Widget _responsivePair({
    required double maxWidth,
    required Widget first,
    required Widget second,
  }) {
    final isLargeText = MediaQuery.textScalerOf(context).scale(14) > 19;
    if (maxWidth >= 600 && !isLargeText) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: first),
          const SizedBox(width: Spacing.md),
          Expanded(child: second),
        ],
      );
    }
    return Column(
      children: [
        first,
        const SizedBox(height: Spacing.md),
        second,
      ],
    );
  }

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  void _openItemComposer({SaleDetailDto? existing, int? index}) {
    setState(() {
      _showItemComposer = true;
      _editingItemIndex = index;
      _composerError = null;
      if (existing != null) {
        _composerProductId = existing.productId;
        _itemQtyCtrl.text = existing.quantity.toString();
        _itemPriceCtrl.text = existing.unitPrice.toString();
        _itemDiscountCtrl.text = existing.discount.toString();
        _itemTaxCtrl.text = existing.tax.toString();
      } else {
        _composerProductId = null;
        _itemQtyCtrl.text = '100';
        _itemPriceCtrl.text = '';
        _itemDiscountCtrl.text = '0';
        _itemTaxCtrl.text = '0';
      }
    });
  }

  void _closeItemComposer() {
    setState(() {
      _showItemComposer = false;
      _editingItemIndex = null;
      _composerError = null;
    });
  }

  void _saveComposerItem(List<ProductDto> products) {
    if (_composerProductId == null) {
      setState(() => _composerError = 'Select a product before adding.');
      return;
    }
    final qty = double.tryParse(_itemQtyCtrl.text.trim()) ?? 0.0;
    if (qty <= 0) {
      setState(() => _composerError = 'Quantity must be greater than 0.');
      return;
    }
    final price = double.tryParse(_itemPriceCtrl.text.trim()) ?? 0.0;
    if (price <= 0) {
      setState(() => _composerError = 'Enter a unit price greater than ₹0.');
      return;
    }
    final discount = double.tryParse(_itemDiscountCtrl.text.trim()) ?? 0.0;
    final tax = double.tryParse(_itemTaxCtrl.text.trim()) ?? 0.0;
    final chosenProduct =
        products.where((p) => p.id == _composerProductId).firstOrNull;
    final existing = (_editingItemIndex != null &&
            _editingItemIndex! >= 0 &&
            _editingItemIndex! < ref.read(salesFormControllerProvider).items.length)
        ? ref.read(salesFormControllerProvider).items[_editingItemIndex!]
        : null;

    final item = SaleDetailDto(
      id: existing?.id ?? 0,
      saleId: widget.existingSale?.id ?? widget.saleId ?? 0,
      productId: _composerProductId!,
      productName: chosenProduct?.name ?? existing?.productName,
      quantity: qty,
      unitPrice: price,
      discount: discount < 0 ? 0.0 : discount,
      tax: tax < 0 ? 0.0 : tax,
    );

    final notifier = ref.read(salesFormControllerProvider.notifier);
    if (_editingItemIndex != null) {
      notifier.updateItem(_editingItemIndex!, item);
    } else {
      notifier.addItem(item);
    }
    _closeItemComposer();
  }

  Widget _buildInlineItemComposer(List<ProductDto> products) {
    final chosenProduct =
        products.where((p) => p.id == _composerProductId).firstOrNull;
    final qty = double.tryParse(_itemQtyCtrl.text.trim()) ?? 0.0;
    final price = double.tryParse(_itemPriceCtrl.text.trim()) ?? 0.0;
    final discount = double.tryParse(_itemDiscountCtrl.text.trim()) ?? 0.0;
    final tax = double.tryParse(_itemTaxCtrl.text.trim()) ?? 0.0;
    final previewTotal = ((qty * price) - discount + tax).clamp(0.0, double.infinity);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _editingItemIndex != null ? 'Edit Line Item' : 'New Line Item',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: BrandColors.primary,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 18, color: SemanticColors.textMuted),
              tooltip: 'Close',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: _closeItemComposer,
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        if (_composerError != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: Spacing.sm),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: SemanticColors.danger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(Radii.sm),
              border: Border.all(color: SemanticColors.danger.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, size: 16, color: SemanticColors.danger),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _composerError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: SemanticColors.danger,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        DropdownButtonFormField<int>(
          initialValue: _composerProductId,
          isExpanded: true,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: SemanticColors.text,
          ),
          decoration: _fieldDecoration(label: 'Product *'),
          items: products
              .map(
                (p) => DropdownMenuItem(
                  value: p.id,
                  child: Text(
                    p.sellingPrice > 0
                        ? '${p.name} (${p.code}) · ₹${p.sellingPrice.toStringAsFixed(2)}'
                        : '${p.name} (${p.code})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (val) {
            setState(() {
              _composerProductId = val;
              _composerError = null;
              final prod = products.where((p) => p.id == val).firstOrNull;
              if (prod != null) {
                if (prod.sellingPrice > 0) {
                  _itemPriceCtrl.text = prod.sellingPrice.toStringAsFixed(2);
                  final currentQty = double.tryParse(_itemQtyCtrl.text.trim()) ?? 0.0;
                  _itemTaxCtrl.text =
                      (currentQty * prod.sellingPrice * (prod.taxRate / 100)).toStringAsFixed(2);
                } else {
                  _itemPriceCtrl.text = '';
                  _itemTaxCtrl.text = '0';
                }
              }
            });
          },
        ),
        if (chosenProduct != null) ...[
          const SizedBox(height: 6),
          Text(
            chosenProduct.sellingPrice > 0
                ? '${chosenProduct.categoryName ?? "General"} · Default Rate: ₹${chosenProduct.sellingPrice.toStringAsFixed(2)}'
                : '${chosenProduct.categoryName ?? "General"} · No default selling price — enter unit rate below',
            style: const TextStyle(fontSize: 11, color: SemanticColors.textMuted),
          ),
        ],
        const SizedBox(height: Spacing.sm),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _itemQtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _fieldDecoration(label: 'Quantity *'),
                onChanged: (_) => setState(() => _composerError = null),
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: TextFormField(
                controller: _itemPriceCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _fieldDecoration(label: 'Unit Price (₹) *'),
                onChanged: (_) => setState(() => _composerError = null),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _itemDiscountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _fieldDecoration(label: 'Discount (₹)'),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: TextFormField(
                controller: _itemTaxCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _fieldDecoration(label: 'Tax (₹)'),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Line Total',
              style: TextStyle(
                fontSize: 13,
                color: SemanticColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              '₹${previewTotal.toStringAsFixed(2)}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: BrandColors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: _closeItemComposer,
              child: const Text('Cancel'),
            ),
            const SizedBox(width: Spacing.xs),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: BrandColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () => _saveComposerItem(products),
              child: Text(_editingItemIndex != null ? 'Update Item' : 'Add to Invoice'),
            ),
          ],
        ),
        const Divider(height: 24, color: SemanticColors.border),
      ],
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final formNotifier = ref.read(salesFormControllerProvider.notifier);
    final success = await formNotifier.submit();
    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Invoice updated successfully'
                : 'Invoice created successfully',
          ),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/sales');
      }
      return;
    }

    final failure = ref.read(salesFormControllerProvider).failure;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Failed to save invoice: ${failure?.message ?? "Unknown error"}',
        ),
        backgroundColor: SemanticColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(salesFormControllerProvider);
    final formNotifier = ref.read(salesFormControllerProvider.notifier);

    final customersAsync = ref.watch(customersListProvider);
    final warehousesAsync = ref.watch(warehousesListProvider);
    final productsAsync = ref.watch(productsListProvider);

    final customers = customersAsync.valueOrNull ?? <CustomerDto>[];
    final selectedCustomer =
        customers.where((c) => c.id == formState.customerId).firstOrNull;
    final isSubmitting = formState.formStatus == SalesFormStatus.submitting;

    return Scaffold(
      appBar: AppTopBar(
        title: _isEditing ? 'Edit Invoice' : 'New Invoice',
        subtitle: _isEditing
            ? 'Update sales invoice & line items'
            : 'Create a customer sales invoice',
      ),
      backgroundColor: SemanticColors.background,
      body: _loadingInitial
          ? const _SalesFormShimmer()
          : _loadError != null
              ? Center(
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
                          'Unable to load invoice',
                          style: TextStyle(
                            fontSize: FontSizes.body,
                            fontWeight: FontWeight.w600,
                            color: SemanticColors.text,
                          ),
                        ),
                        const SizedBox(height: Spacing.xs),
                        Text(
                          _loadError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: SemanticColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: Spacing.md),
                        FilledButton.icon(
                          onPressed: _loadSale,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final maxWidth = constraints.maxWidth;
                    return Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          Spacing.md,
                          Spacing.md,
                          Spacing.md,
                          Spacing.lg,
                        ),
                        children: [
                          _FormSectionCard(
                            title: 'Invoice Header',
                            icon: Icons.receipt_long_outlined,
                            children: [
                              TextFormField(
                                controller: _invoiceCtrl,
                                textInputAction: TextInputAction.next,
                                decoration: _fieldDecoration(
                                  label: 'Invoice Number *',
                                  hint: 'e.g. INV-2026-001',
                                  prefixIcon: Icons.tag_outlined,
                                  suffixIcon: _isEditing
                                      ? null
                                      : TextButton(
                                          onPressed: () {
                                            final generated =
                                                'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                                            _invoiceCtrl.text = generated;
                                            formNotifier.updateInvoiceNumber(generated);
                                          },
                                          child: const Text(
                                            'Auto',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                        ),
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Invoice number is required'
                                        : null,
                                onChanged: formNotifier.updateInvoiceNumber,
                              ),
                              const SizedBox(height: Spacing.md),
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: customersAsync.when(
                                  data: (List<CustomerDto> custList) {
                                    final validCustomerId = custList.any(
                                            (c) => c.id == formState.customerId)
                                        ? formState.customerId
                                        : null;
                                    return DropdownButtonFormField<int>(
                                      isExpanded: true,
                                      initialValue: validCustomerId,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w400,
                                        color: SemanticColors.text,
                                      ),
                                      decoration: _fieldDecoration(
                                        label: 'Customer *',
                                        prefixIcon: Icons.person_outline,
                                      ),
                                      items: custList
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
                                      validator: (v) => v == null
                                          ? 'Customer is required'
                                          : null,
                                      onChanged: (val) {
                                        if (val != null) {
                                          formNotifier.updateCustomer(val);
                                        }
                                      },
                                    );
                                  },
                                  loading: () =>
                                      const ShimmerDropdown(labelText: 'Customer *'),
                                  error: (err, _) => Text(
                                    'Error loading customers: $err',
                                    style: const TextStyle(
                                      color: SemanticColors.danger,
                                    ),
                                  ),
                                ),
                                second: warehousesAsync.when(
                                  data: (List<WarehouseDto> whList) {
                                    final items = whList.isNotEmpty
                                        ? whList
                                        : [
                                            const WarehouseDto(
                                              id: 1,
                                              name: 'Main Warehouse',
                                              code: 'WH-MAIN',
                                              address: '',
                                            ),
                                          ];
                                    final initialVal = (formState.warehouseId > 0 &&
                                            items.any((w) =>
                                                w.id == formState.warehouseId))
                                        ? formState.warehouseId
                                        : null;
                                    return DropdownButtonFormField<int>(
                                      key: ValueKey(
                                          'sales_wh_${formState.warehouseId}'),
                                      isExpanded: true,
                                      initialValue: initialVal,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w400,
                                        color: SemanticColors.text,
                                      ),
                                      hint: const Text('Select Warehouse'),
                                      decoration: _fieldDecoration(
                                        label: 'Dispatch Warehouse *',
                                        prefixIcon: Icons.warehouse_outlined,
                                      ),
                                      items: items
                                          .map(
                                            (w) => DropdownMenuItem(
                                              value: w.id,
                                              child: Text(
                                                w.name,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          formNotifier.updateWarehouse(val);
                                        }
                                      },
                                    );
                                  },
                                  loading: () => const ShimmerDropdown(
                                    labelText: 'Dispatch Warehouse *',
                                  ),
                                  error: (_, __) => DropdownButtonFormField<int>(
                                    isExpanded: true,
                                    initialValue: 1,
                                    decoration: _fieldDecoration(
                                      label: 'Dispatch Warehouse *',
                                      prefixIcon: Icons.warehouse_outlined,
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 1,
                                        child: Text('Main Warehouse (Default)'),
                                      ),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        formNotifier.updateWarehouse(val);
                                      }
                                    },
                                  ),
                                ),
                              ),
                              if (selectedCustomer != null) ...[
                                const SizedBox(height: Spacing.sm),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SemanticColors.info
                                        .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(Radii.sm),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.credit_card_outlined,
                                        size: 16,
                                        color: SemanticColors.info,
                                      ),
                                      const SizedBox(width: Spacing.sm),
                                      Expanded(
                                        child: Text(
                                          'Credit Limit: ₹${selectedCustomer.creditLimit.toStringAsFixed(0)} · Opening Bal: ₹${selectedCustomer.openingBalance.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            fontSize: FontSizes.caption,
                                            fontWeight: FontWeight.w600,
                                            color: SemanticColors.info,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: Spacing.md),
                              Row(
                                children: [
                                  Expanded(
                                    child: _DatePickerBox(
                                      label: 'Sale Date',
                                      value: _formatDate(
                                        formState.saleDate ?? DateTime.now(),
                                      ),
                                      icon: Icons.calendar_today_outlined,
                                      onTap: () async {
                                        final picked = await showDatePicker(
                                          context: context,
                                          initialDate:
                                              formState.saleDate ?? DateTime.now(),
                                          firstDate: DateTime(2020),
                                          lastDate: DateTime(2030),
                                        );
                                        if (picked != null) {
                                          formNotifier.updateSaleDate(picked);
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: Spacing.sm),
                                  Expanded(
                                    child: _DatePickerBox(
                                      label: 'Due Date',
                                      value: formState.dueDate != null
                                          ? _formatDate(formState.dueDate!)
                                          : 'Not set',
                                      icon: Icons.event_outlined,
                                      onTap: () async {
                                        final picked = await showDatePicker(
                                          context: context,
                                          initialDate: formState.dueDate ??
                                              DateTime.now().add(
                                                const Duration(days: 30),
                                              ),
                                          firstDate: DateTime(2020),
                                          lastDate: DateTime(2030),
                                        );
                                        if (picked != null) {
                                          formNotifier.updateDueDate(picked);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: Spacing.md),
                          _FormSectionCard(
                            title: 'Ordered Products',
                            icon: Icons.inventory_2_outlined,
                            trailing: _showItemComposer
                                ? null
                                : FilledButton.icon(
                                    onPressed: () => _openItemComposer(),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: BrandColors.primary,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      minimumSize: Size.zero,
                                    ),
                                    icon: const Icon(Icons.add, size: 16),
                                    label: const Text(
                                      'Add Product',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                            children: [
                              if (_showItemComposer)
                                _buildInlineItemComposer(
                                  productsAsync.valueOrNull ?? <ProductDto>[],
                                ),
                              if (formState.items.isEmpty && !_showItemComposer)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 20),
                                  child: Center(
                                    child: Text(
                                      'No products added yet. Tap "+ Add Product".',
                                      style: TextStyle(
                                        color: SemanticColors.textMuted,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                )
                              else if (formState.items.isNotEmpty)
                                Column(
                                  children: [
                                    for (var i = 0;
                                        i < formState.items.length;
                                        i++)
                                      if (!(_showItemComposer && _editingItemIndex == i)) ...[
                                        if (i > 0 && !(_showItemComposer && _editingItemIndex == 0 && i == 1))
                                          const Divider(
                                            height: 16,
                                            color: SemanticColors.border,
                                          ),
                                        InkWell(
                                          borderRadius: BorderRadius.circular(Radii.sm),
                                          onTap: () => _openItemComposer(
                                            existing: formState.items[i],
                                            index: i,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 8),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  crossAxisAlignment: CrossAxisAlignment.center,
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        formState.items[i].productName ??
                                                            'Product #${formState.items[i].productId}',
                                                        maxLines: 2,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: const TextStyle(
                                                          fontWeight: FontWeight.w600,
                                                          fontSize: 14,
                                                          color: SemanticColors.text,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: Spacing.sm),
                                                    Text(
                                                      '₹${formState.items[i].lineTotal.toStringAsFixed(2)}',
                                                      style: const TextStyle(
                                                        fontWeight: FontWeight.w700,
                                                        fontSize: 15,
                                                        color: BrandColors.primary,
                                                      ),
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(
                                                        Icons.delete_outline,
                                                        color: SemanticColors.danger,
                                                        size: 20,
                                                      ),
                                                      tooltip: 'Remove item',
                                                      padding: const EdgeInsets.only(left: 8),
                                                      constraints: const BoxConstraints(),
                                                      onPressed: () =>
                                                          formNotifier.removeItem(i),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 6),
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  children: [
                                                    _LineMetaTag(
                                                      label:
                                                          '${formState.items[i].quantity} × ₹${formState.items[i].unitPrice.toStringAsFixed(2)}',
                                                    ),
                                                    if (formState.items[i].discount > 0)
                                                      _LineMetaTag(
                                                        label:
                                                            'Disc -₹${formState.items[i].discount.toStringAsFixed(2)}',
                                                      ),
                                                    if (formState.items[i].tax > 0)
                                                      _LineMetaTag(
                                                        label:
                                                            'Tax +₹${formState.items[i].tax.toStringAsFixed(2)}',
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: Spacing.md),
                          _FormSectionCard(
                            title: 'Summary & Charges',
                            icon: Icons.calculate_outlined,
                            children: [
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: TextFormField(
                                  controller: _transportCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Transport Charge (₹)',
                                    hint: '0',
                                    prefixIcon: Icons.local_shipping_outlined,
                                  ),
                                  onChanged: (val) =>
                                      formNotifier.updateTransportCharge(
                                    double.tryParse(val) ?? 0.0,
                                  ),
                                ),
                                second: TextFormField(
                                  controller: _notesCtrl,
                                  maxLines: 2,
                                  textInputAction: TextInputAction.done,
                                  decoration: _fieldDecoration(
                                    label: 'Order Notes & Terms',
                                    hint: 'Delivery or payment terms',
                                    prefixIcon: Icons.notes_outlined,
                                  ),
                                  onChanged: formNotifier.updateNotes,
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              const Divider(
                                height: 1,
                                color: SemanticColors.border,
                              ),
                              const SizedBox(height: Spacing.sm),
                              _SummaryLine(
                                'Items Subtotal',
                                '₹${formState.itemsSubtotal.toStringAsFixed(2)}',
                              ),
                              const SizedBox(height: 4),
                              _SummaryLine(
                                'Total Tax',
                                '+ ₹${formState.itemsTax.toStringAsFixed(2)}',
                              ),
                              const SizedBox(height: 4),
                              _SummaryLine(
                                'Transport',
                                '+ ₹${formState.transportCharge.toStringAsFixed(2)}',
                              ),
                              const Divider(
                                height: 20,
                                color: SemanticColors.border,
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Grand Total',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: FontSizes.subtitle,
                                        color: SemanticColors.text,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: Spacing.sm),
                                  Text(
                                    '₹${formState.grandTotal.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 20,
                                      color: BrandColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
      bottomNavigationBar: _loadingInitial || _loadError != null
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
                  height: 50,
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: isSubmitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: BrandColors.primary,
                      foregroundColor: Colors.white,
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
                        : const Icon(Icons.check_circle_outline_rounded, size: 20),
                    label: Text(
                      isSubmitting
                          ? 'Saving...'
                          : _isEditing
                              ? 'Update Invoice'
                              : 'Save Invoice',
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
    this.trailing,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final Widget? trailing;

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
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: Spacing.md),
          ...children,
        ],
      ),
    );
  }
}

class _DatePickerBox extends StatelessWidget {
  const _DatePickerBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: SemanticColors.background,
          border: Border.all(color: SemanticColors.border),
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: SemanticColors.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(icon, size: 15, color: BrandColors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: SemanticColors.text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: SemanticColors.textMuted,
            ),
          ),
        ),
        const SizedBox(width: Spacing.sm),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: SemanticColors.text,
          ),
        ),
      ],
    );
  }
}

class _LineMetaTag extends StatelessWidget {
  const _LineMetaTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: SemanticColors.background,
        borderRadius: BorderRadius.circular(Radii.sm),
        border: Border.all(color: SemanticColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: FontSizes.caption,
          fontWeight: FontWeight.w500,
          color: SemanticColors.textMuted,
        ),
      ),
    );
  }
}

class _SalesFormShimmer extends StatelessWidget {
  const _SalesFormShimmer();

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
            ShimmerBox(width: 140, height: 16),
            SizedBox(height: Spacing.md),
            ShimmerBox(width: double.infinity, height: 48),
            SizedBox(height: Spacing.md),
            ShimmerBox(width: double.infinity, height: 48),
          ],
        ),
      ),
    );
  }
}
