import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/masters/application/providers/master_providers.dart';
import 'package:durvaeco/features/waste/application/controllers/waste_entry_form_controller.dart';
import 'package:durvaeco/features/waste/application/providers/waste_providers.dart';
import 'package:durvaeco/features/waste/data/models/waste_entry_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class WasteEntryFormScreen extends ConsumerStatefulWidget {
  const WasteEntryFormScreen({super.key, this.existingEntry});

  final WasteEntryDto? existingEntry;

  @override
  ConsumerState<WasteEntryFormScreen> createState() =>
      _WasteEntryFormScreenState();
}

class _WasteEntryFormScreenState extends ConsumerState<WasteEntryFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _qtyCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _batchCtrl;
  late final TextEditingController _notesCtrl;
  DisposalMethod _selectedDisposal = DisposalMethod.recycled;
  bool _submitted = false;

  bool get _isEditing => widget.existingEntry != null;

  static const TextStyle _inputTextStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: SemanticColors.text,
  );

  @override
  void initState() {
    super.initState();
    final existing = widget.existingEntry;
    _qtyCtrl = TextEditingController(
      text: existing != null ? existing.quantity.toString() : '10',
    );
    _costCtrl = TextEditingController(
      text: existing != null && existing.unitCost > 0
          ? existing.unitCost.toStringAsFixed(2)
          : '',
    );
    _batchCtrl = TextEditingController(text: existing?.batchNo ?? '');
    _notesCtrl = TextEditingController(text: existing?.notes ?? '');
    if (existing != null) {
      _selectedDisposal = existing.disposalMethod;
    }

    Future.microtask(() {
      if (!mounted) return;
      ref.read(wasteEntryFormControllerProvider.notifier).initialize(existing);
    });
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _costCtrl.dispose();
    _batchCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    String? prefixText,
    IconData? prefixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefixText,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 18) : null,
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

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final formNotifier = ref.read(wasteEntryFormControllerProvider.notifier);
    formNotifier.setDisposalMethod(_selectedDisposal);
    formNotifier.setBatchNo(
      _batchCtrl.text.trim().isEmpty ? null : _batchCtrl.text.trim(),
    );
    formNotifier.setNotes(
      _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
    );

    final ok = await formNotifier.submit();
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Waste entry updated'
                : 'Waste incident logged & inventory updated',
          ),
          backgroundColor: SemanticColors.success,
        ),
      );
      context.pop(true);
    } else {
      final errMsg = ref.read(wasteEntryFormControllerProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: ${errMsg ?? "Unknown error"}'),
          backgroundColor: SemanticColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(wasteEntryFormControllerProvider);
    final formNotifier = ref.read(wasteEntryFormControllerProvider.notifier);
    final productsAsync = ref.watch(productsListProvider);
    final warehousesAsync = ref.watch(activeWarehousesProvider);
    final reasonsAsync = ref.watch(activeWasteReasonsProvider);
    final isLargeText = MediaQuery.textScalerOf(context).scale(14) > 19;
    final isInitialLoading = productsAsync.isLoading ||
        warehousesAsync.isLoading ||
        reasonsAsync.isLoading;

    return Scaffold(
      appBar: AppTopBar(
        title: _isEditing ? 'Edit Waste Incident' : 'Log Scrap / Waste',
        subtitle: _isEditing
            ? 'Update scrap quantity, reason, or disposal method'
            : 'Record production scrap or damaged stock',
      ),
      backgroundColor: SemanticColors.background,
      bottomNavigationBar: isInitialLoading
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
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Scrap Loss',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.caption,
                              color: SemanticColors.textMuted,
                            ),
                          ),
                          Text(
                            '₹${formState.totalLossAmount.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: SemanticColors.danger,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Flexible(
                      child: FilledButton.icon(
                        onPressed:
                            formState.formStatus == WasteFormStatus.submitting
                                ? null
                                : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: BrandColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Radii.md),
                          ),
                        ),
                        icon: formState.formStatus == WasteFormStatus.submitting
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 18,
                              ),
                        label: Text(
                          formState.formStatus == WasteFormStatus.submitting
                              ? 'Saving...'
                              : (_isEditing ? 'Update Entry' : 'Save Entry'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: isInitialLoading
          ? const _WasteFormShimmer()
          : Form(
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
                    title: 'Item & Location',
                    icon: Icons.inventory_2_outlined,
                    children: [
                      productsAsync.when(
                        data: (products) => DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue:
                              products.any((p) => p.id == formState.productId)
                                  ? formState.productId
                                  : null,
                          style: _inputTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Product / Material *',
                            prefixIcon: Icons.category_outlined,
                          ),
                          items: products
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text(
                                    '${p.name} (${p.code})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          validator: (v) => (v == null || v <= 0)
                              ? 'Product is required'
                              : null,
                          onChanged: (val) {
                            if (val != null) {
                              final p = products
                                  .where((item) => item.id == val)
                                  .firstOrNull;
                              if (p != null) {
                                _costCtrl.text = p.purchasePrice > 0
                                    ? p.purchasePrice.toStringAsFixed(2)
                                    : '';
                                formNotifier.setProduct(
                                  p.id,
                                  p.name,
                                  p.purchasePrice,
                                );
                              }
                            }
                          },
                        ),
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const Text(
                          'Error loading products',
                          style: TextStyle(color: SemanticColors.danger),
                        ),
                      ),
                      const SizedBox(height: Spacing.md),
                      warehousesAsync.when(
                        data: (warehouses) => DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue:
                              warehouses.any((w) => w.id == formState.warehouseId)
                                  ? formState.warehouseId
                                  : null,
                          style: _inputTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Origin Warehouse *',
                            prefixIcon: Icons.warehouse_outlined,
                          ),
                          items: warehouses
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
                          validator: (v) => (v == null || v <= 0)
                              ? 'Warehouse is required'
                              : null,
                          onChanged: (val) {
                            if (val != null) formNotifier.setWarehouseId(val);
                          },
                        ),
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const Text(
                          'Error loading warehouses',
                          style: TextStyle(color: SemanticColors.danger),
                        ),
                      ),
                      const SizedBox(height: Spacing.md),
                      reasonsAsync.when(
                        data: (reasons) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DropdownButtonFormField<int>(
                              isExpanded: true,
                              initialValue: reasons.any(
                                      (r) => r.id == formState.wasteReasonId)
                                  ? formState.wasteReasonId
                                  : null,
                              style: _inputTextStyle,
                              decoration: _fieldDecoration(
                                label: 'Defect / Waste Reason *',
                                hint: reasons.isEmpty
                                    ? 'No waste reasons configured'
                                    : null,
                              ),
                              items: reasons
                                  .map(
                                    (r) => DropdownMenuItem(
                                      value: r.id,
                                      child: Text(
                                        r.reasonName,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              validator: (v) => (v == null || v <= 0)
                                  ? 'Reason is required'
                                  : null,
                              onChanged: reasons.isEmpty
                                  ? null
                                  : (val) {
                                      if (val != null) {
                                        formNotifier.setWasteReasonId(val);
                                      }
                                    },
                            ),
                            if (reasons.isEmpty) ...[
                              const SizedBox(height: 6),
                              const Text(
                                'No waste reasons found. Add one in More → Waste Reason Codes first.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: SemanticColors.warning,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const Text(
                          'Error loading reasons',
                          style: TextStyle(color: SemanticColors.danger),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Spacing.md),
                  _FormSectionCard(
                    title: 'Disposal & Quantity',
                    icon: Icons.recycling_outlined,
                    children: [
                      const Text(
                        'Disposal / Recovery Method *',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: SemanticColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: Spacing.xs),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _DisposalOptionChip(
                            label: 'Recycled',
                            selected:
                                _selectedDisposal == DisposalMethod.recycled,
                            onSelected: () => setState(
                              () => _selectedDisposal = DisposalMethod.recycled,
                            ),
                          ),
                          _DisposalOptionChip(
                            label: 'Repulped',
                            selected:
                                _selectedDisposal == DisposalMethod.repulped,
                            onSelected: () => setState(
                              () => _selectedDisposal = DisposalMethod.repulped,
                            ),
                          ),
                          _DisposalOptionChip(
                            label: 'Scrap Sale',
                            selected:
                                _selectedDisposal == DisposalMethod.soldAsScrap,
                            onSelected: () => setState(
                              () =>
                                  _selectedDisposal = DisposalMethod.soldAsScrap,
                            ),
                          ),
                          _DisposalOptionChip(
                            label: 'Discarded',
                            selected:
                                _selectedDisposal == DisposalMethod.discarded,
                            onSelected: () => setState(
                              () => _selectedDisposal = DisposalMethod.discarded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Spacing.md),
                      if (isLargeText) ...[
                        TextFormField(
                          controller: _qtyCtrl,
                          style: _inputTextStyle,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: _fieldDecoration(label: 'Scrap Quantity *'),
                          validator: (v) {
                            final qty = double.tryParse(v ?? '');
                            if (qty == null || qty <= 0) {
                              return 'Quantity must be > 0';
                            }
                            return null;
                          },
                          onChanged: (v) => formNotifier
                              .setQuantity(double.tryParse(v) ?? 0.0),
                        ),
                        const SizedBox(height: Spacing.md),
                        TextFormField(
                          controller: _costCtrl,
                          style: _inputTextStyle,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: _fieldDecoration(
                            label: 'Unit Cost (₹) *',
                            prefixText: '₹ ',
                          ),
                          validator: (v) {
                            final cost = double.tryParse(v ?? '');
                            if (cost == null || cost < 0) {
                              return 'Valid cost required';
                            }
                            return null;
                          },
                          onChanged: (v) => formNotifier
                              .setUnitCost(double.tryParse(v) ?? 0.0),
                        ),
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _qtyCtrl,
                                style: _inputTextStyle,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration:
                                    _fieldDecoration(label: 'Scrap Quantity *'),
                                validator: (v) {
                                  final qty = double.tryParse(v ?? '');
                                  if (qty == null || qty <= 0) {
                                    return 'Quantity must be > 0';
                                  }
                                  return null;
                                },
                                onChanged: (v) => formNotifier
                                    .setQuantity(double.tryParse(v) ?? 0.0),
                              ),
                            ),
                            const SizedBox(width: Spacing.sm),
                            Expanded(
                              child: TextFormField(
                                controller: _costCtrl,
                                style: _inputTextStyle,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: _fieldDecoration(
                                  label: 'Unit Cost (₹) *',
                                  prefixText: '₹ ',
                                ),
                                validator: (v) {
                                  final cost = double.tryParse(v ?? '');
                                  if (cost == null || cost < 0) {
                                    return 'Valid cost required';
                                  }
                                  return null;
                                },
                                onChanged: (v) => formNotifier
                                    .setUnitCost(double.tryParse(v) ?? 0.0),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: Spacing.md),
                  _FormSectionCard(
                    title: 'Traceability & Notes',
                    icon: Icons.notes_outlined,
                    children: [
                      TextFormField(
                        controller: _batchCtrl,
                        style: _inputTextStyle,
                        decoration: _fieldDecoration(
                          label: 'Batch No. / Lot ID',
                          hint: 'Optional production batch',
                          prefixIcon: Icons.qr_code_2_outlined,
                        ),
                      ),
                      const SizedBox(height: Spacing.md),
                      TextFormField(
                        controller: _notesCtrl,
                        style: _inputTextStyle,
                        maxLines: 2,
                        decoration: _fieldDecoration(
                          label: 'Incident Notes & Observations',
                          hint: 'Optional root cause or remarks',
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

class _WasteFormShimmer extends StatelessWidget {
  const _WasteFormShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(Spacing.md),
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(height: Spacing.md),
      itemBuilder: (_, index) => Container(
        padding: const EdgeInsets.all(Spacing.md),
        decoration: BoxDecoration(
          color: SemanticColors.surface,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: SemanticColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ShimmerBox(width: 140, height: 16),
            const SizedBox(height: Spacing.md),
            const ShimmerBox(width: double.infinity, height: 46),
            const SizedBox(height: Spacing.md),
            const ShimmerBox(width: double.infinity, height: 46),
            if (index == 0) ...[
              const SizedBox(height: Spacing.md),
              const ShimmerBox(width: double.infinity, height: 46),
            ],
          ],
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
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

class _DisposalOptionChip extends StatelessWidget {
  const _DisposalOptionChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      selectedColor: BrandColors.primary.withValues(alpha: 0.14),
      labelStyle: TextStyle(
        color: selected ? BrandColors.primary : SemanticColors.textMuted,
        fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
        fontSize: 13,
      ),
    );
  }
}
