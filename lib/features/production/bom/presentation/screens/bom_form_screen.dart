import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/masters/application/providers/master_providers.dart';
import 'package:durvaeco/features/masters/data/models/product_dto.dart';
import 'package:durvaeco/features/production/bom/application/controllers/bom_form_controller.dart';
import 'package:durvaeco/features/production/bom/application/providers/bom_providers.dart';
import 'package:durvaeco/features/production/bom/data/models/bom_detail_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class BomFormScreen extends ConsumerStatefulWidget {
  const BomFormScreen({super.key, this.bomId});

  final int? bomId;

  @override
  ConsumerState<BomFormScreen> createState() => _BomFormScreenState();
}

class _BomFormScreenState extends ConsumerState<BomFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _codeCtrl;
  late final TextEditingController _verCtrl;
  late final TextEditingController _batchSizeCtrl;
  late final TextEditingController _notesCtrl;

  // Inline raw material composer state (replaces AlertDialog)
  bool _showComponentComposer = false;
  int? _editingComponentIndex;
  int? _composerMaterialId;
  String? _composerError;
  final _compQtyCtrl = TextEditingController(text: '10');
  final _compScrapCtrl = TextEditingController(text: '2');
  final _compCostCtrl = TextEditingController();

  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _codeCtrl = TextEditingController();
    _verCtrl = TextEditingController(text: '1.0');
    _batchSizeCtrl = TextEditingController(text: '1000');
    _notesCtrl = TextEditingController();

    Future.microtask(() async {
      if (!mounted) return;
      if (widget.bomId != null && widget.bomId! > 0) {
        final existing = await ref.read(bomDetailProvider(widget.bomId!).future);
        if (existing != null && mounted) {
          _codeCtrl.text = existing.bomCode;
          _verCtrl.text = existing.versionNo;
          _batchSizeCtrl.text = existing.batchSize.toString();
          _notesCtrl.text = existing.notes ?? '';
          ref.read(bomFormControllerProvider.notifier).initialize(existing);
        }
      } else {
        ref.read(bomFormControllerProvider.notifier).initialize(null);
      }
    });
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _verCtrl.dispose();
    _batchSizeCtrl.dispose();
    _notesCtrl.dispose();
    _compQtyCtrl.dispose();
    _compScrapCtrl.dispose();
    _compCostCtrl.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    String? prefixText,
    String? suffixText,
    IconData? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefixText,
      suffixText: suffixText,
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

  void _openComponentComposer({BomDetailDto? existing, int? index}) {
    setState(() {
      _showComponentComposer = true;
      _editingComponentIndex = index;
      _composerError = null;
      if (existing != null) {
        _composerMaterialId = existing.rawMaterialId;
        _compQtyCtrl.text = existing.quantityRequired.toString();
        _compScrapCtrl.text = existing.scrapPercent.toString();
        _compCostCtrl.text = existing.unitCost.toString();
      } else {
        _composerMaterialId = null;
        _compQtyCtrl.text = '10';
        _compScrapCtrl.text = '2';
        _compCostCtrl.text = '';
      }
    });
  }

  void _closeComponentComposer() {
    setState(() {
      _showComponentComposer = false;
      _editingComponentIndex = null;
      _composerError = null;
    });
  }

  void _saveComponent(List<ProductDto> products) {
    if (_composerMaterialId == null) {
      setState(() => _composerError = 'Select a raw material before adding.');
      return;
    }
    final qty = double.tryParse(_compQtyCtrl.text.trim()) ?? 0.0;
    if (qty <= 0) {
      setState(() => _composerError = 'Base quantity must be greater than 0.');
      return;
    }
    final scrap = double.tryParse(_compScrapCtrl.text.trim()) ?? 0.0;
    final cost = double.tryParse(_compCostCtrl.text.trim()) ?? 0.0;
    if (cost < 0) {
      setState(() => _composerError = 'Unit cost cannot be negative.');
      return;
    }

    final mat = products.where((p) => p.id == _composerMaterialId).firstOrNull;
    final existing = (_editingComponentIndex != null &&
            _editingComponentIndex! >= 0 &&
            _editingComponentIndex! < ref.read(bomFormControllerProvider).items.length)
        ? ref.read(bomFormControllerProvider).items[_editingComponentIndex!]
        : null;

    final item = BomDetailDto(
      id: existing?.id ?? 0,
      bomId: widget.bomId ?? 0,
      rawMaterialId: _composerMaterialId!,
      rawMaterialName: mat?.name ?? existing?.rawMaterialName,
      rawMaterialCode: mat?.code ?? existing?.rawMaterialCode,
      unitName: mat?.unitName ?? existing?.unitName,
      quantityRequired: qty,
      scrapPercent: scrap < 0 ? 0.0 : scrap,
      unitCost: cost,
    );

    final notifier = ref.read(bomFormControllerProvider.notifier);
    if (_editingComponentIndex != null) {
      notifier.removeItem(_editingComponentIndex!);
    }
    notifier.addItem(item);
    _closeComponentComposer();
  }

  Widget _buildInlineComponentComposer(List<ProductDto> products) {
    final materials = products.where((p) => p.isRawMaterial).toList();
    final pickerItems = materials.isNotEmpty ? materials : products;
    final qty = double.tryParse(_compQtyCtrl.text.trim()) ?? 0.0;
    final scrap = double.tryParse(_compScrapCtrl.text.trim()) ?? 0.0;
    final cost = double.tryParse(_compCostCtrl.text.trim()) ?? 0.0;
    final effQty = qty * (1 + (scrap / 100.0));
    final previewCost = effQty * cost;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _editingComponentIndex != null
                    ? 'Edit Raw Material'
                    : 'New Raw Material',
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
              onPressed: _closeComponentComposer,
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
          initialValue: pickerItems.any((p) => p.id == _composerMaterialId)
              ? _composerMaterialId
              : null,
          isExpanded: true,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: SemanticColors.text,
          ),
          decoration: _fieldDecoration(label: 'Raw Material *'),
          items: pickerItems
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
          onChanged: (val) {
            setState(() {
              _composerMaterialId = val;
              _composerError = null;
              final mat = pickerItems.where((p) => p.id == val).firstOrNull;
              if (mat != null) {
                _compCostCtrl.text =
                    mat.purchasePrice > 0 ? mat.purchasePrice.toStringAsFixed(2) : '';
              }
            });
          },
        ),
        const SizedBox(height: Spacing.sm),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _compQtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _fieldDecoration(label: 'Base Qty *'),
                onChanged: (_) => setState(() => _composerError = null),
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: TextFormField(
                controller: _compScrapCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _fieldDecoration(label: 'Scrap %', suffixText: '%'),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        TextFormField(
          controller: _compCostCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _fieldDecoration(label: 'Unit Cost (₹)', prefixText: '₹ '),
          onChanged: (_) => setState(() => _composerError = null),
        ),
        const SizedBox(height: Spacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Component Cost',
              style: TextStyle(
                fontSize: 13,
                color: SemanticColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              '₹${previewCost.toStringAsFixed(2)}',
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
              onPressed: _closeComponentComposer,
              child: const Text('Cancel'),
            ),
            const SizedBox(width: Spacing.xs),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: BrandColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () => _saveComponent(products),
              child: Text(
                _editingComponentIndex != null ? 'Update Material' : 'Add Material',
              ),
            ),
          ],
        ),
        const Divider(height: 24, color: SemanticColors.border),
      ],
    );
  }

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final formNotifier = ref.read(bomFormControllerProvider.notifier);
    formNotifier.setBomCode(_codeCtrl.text.trim());
    formNotifier.setVersionNo(_verCtrl.text.trim());
    formNotifier.setBatchSize(double.tryParse(_batchSizeCtrl.text) ?? 1000.0);
    formNotifier.setNotes(_notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim());

    final ok = await formNotifier.submit();
    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('BOM recipe saved successfully'),
          backgroundColor: SemanticColors.success,
        ),
      );
      context.pop();
    } else {
      final errMsg =
          ref.read(bomFormControllerProvider).errorMessage ?? 'Failed to save BOM recipe';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errMsg),
          backgroundColor: SemanticColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(bomFormControllerProvider);
    final formNotifier = ref.read(bomFormControllerProvider.notifier);
    final productsAsync = ref.watch(productsListProvider);
    final isLargeText = MediaQuery.textScalerOf(context).scale(14) > 19;

    const dropdownTextStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      color: SemanticColors.text,
    );

    return Scaffold(
      appBar: AppTopBar(
        title: formState.isEdit ? 'Edit BOM Recipe' : 'Create BOM Recipe',
        subtitle: formState.isEdit
            ? 'Update finished product & raw material formula'
            : 'Define finished good output and material recipe',
      ),
      backgroundColor: SemanticColors.background,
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
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Batch: ₹${formState.totalBatchCost.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: SemanticColors.textMuted,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Unit: ₹${formState.costPerUnit.toStringAsFixed(3)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: BrandColors.primary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Flexible(
                child: FilledButton.icon(
                  onPressed: formState.formStatus == BomFormStatus.submitting
                      ? null
                      : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: BrandColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Radii.md),
                    ),
                  ),
                  icon: formState.formStatus == BomFormStatus.submitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: Text(
                    formState.formStatus == BomFormStatus.submitting
                        ? 'Saving...'
                        : 'Save Recipe',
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
              title: 'Recipe Header',
              icon: Icons.science_outlined,
              children: [
                productsAsync.when(
                  data: (products) {
                    final fgProducts =
                        products.where((p) => p.isFinishedGood).toList();
                    final pickerList = fgProducts.isNotEmpty ? fgProducts : products;
                    return DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: pickerList.any((p) => p.id == formState.finishedProductId)
                          ? formState.finishedProductId
                          : null,
                      style: dropdownTextStyle,
                      decoration: _fieldDecoration(
                        label: 'Finished Product (Output) *',
                        prefixIcon: Icons.inventory_2_outlined,
                      ),
                      items: pickerList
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
                      validator: (v) =>
                          (v == null || v <= 0) ? 'Finished product is required' : null,
                      onChanged: (val) {
                        if (val != null) {
                          final p = products.where((item) => item.id == val).firstOrNull;
                          formNotifier.setFinishedProduct(val, p?.name ?? '', p?.unitName);
                        }
                      },
                    );
                  },
                  loading: () => const ShimmerDropdown(
                    labelText: 'Finished Product (Output) *',
                  ),
                  error: (_, __) => const Text(
                    'Error loading finished products',
                    style: TextStyle(color: SemanticColors.danger),
                  ),
                ),
                const SizedBox(height: Spacing.md),
                if (isLargeText) ...[
                  TextFormField(
                    controller: _codeCtrl,
                    decoration: _fieldDecoration(
                      label: 'BOM Code *',
                      hint: 'e.g. BOM-2026-001',
                      prefixIcon: Icons.tag_outlined,
                      suffixIcon: formState.isEdit
                          ? null
                          : TextButton(
                              onPressed: () {
                                final gen =
                                    'BOM-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch % 10000}';
                                _codeCtrl.text = gen;
                                formNotifier.setBomCode(gen);
                              },
                              child: const Text('Auto', style: TextStyle(fontSize: 12)),
                            ),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'BOM code is required' : null,
                  ),
                  const SizedBox(height: Spacing.md),
                  TextFormField(
                    controller: _verCtrl,
                    decoration: _fieldDecoration(label: 'Version No.'),
                  ),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _codeCtrl,
                          decoration: _fieldDecoration(
                            label: 'BOM Code *',
                            hint: 'e.g. BOM-2026-001',
                            prefixIcon: Icons.tag_outlined,
                            suffixIcon: formState.isEdit
                                ? null
                                : TextButton(
                                    onPressed: () {
                                      final gen =
                                          'BOM-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch % 10000}';
                                      _codeCtrl.text = gen;
                                      formNotifier.setBomCode(gen);
                                    },
                                    child: const Text('Auto', style: TextStyle(fontSize: 12)),
                                  ),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'BOM code is required'
                              : null,
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      Expanded(
                        child: TextFormField(
                          controller: _verCtrl,
                          decoration: _fieldDecoration(label: 'Version'),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: Spacing.md),
                TextFormField(
                  controller: _batchSizeCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: _fieldDecoration(
                    label: 'Standard Batch Size (Units) *',
                    hint: 'e.g. 1000',
                    prefixIcon: Icons.scale_outlined,
                  ),
                  validator: (v) {
                    final size = double.tryParse(v ?? '');
                    if (size == null || size <= 0) return 'Batch size must be > 0';
                    return null;
                  },
                  onChanged: (v) => formNotifier.setBatchSize(double.tryParse(v) ?? 1000.0),
                ),
                const SizedBox(height: Spacing.md),
                TextFormField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: _fieldDecoration(
                    label: 'Recipe Notes',
                    hint: 'Optional manufacturing instructions',
                    prefixIcon: Icons.notes_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            _FormSectionCard(
              title: 'Raw Material Components (${formState.items.length})',
              icon: Icons.layers_outlined,
              trailing: _showComponentComposer
                  ? null
                  : FilledButton.icon(
                      onPressed: () => _openComponentComposer(),
                      style: FilledButton.styleFrom(
                        backgroundColor: BrandColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        minimumSize: Size.zero,
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Material', style: TextStyle(fontSize: 12)),
                    ),
              children: [
                if (_showComponentComposer)
                  _buildInlineComponentComposer(
                    productsAsync.valueOrNull ?? <ProductDto>[],
                  ),
                if (formState.items.isEmpty && !_showComponentComposer)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'No raw materials added yet. Tap "+ Add Material".',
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
                      for (var i = 0; i < formState.items.length; i++)
                        if (!(_showComponentComposer && _editingComponentIndex == i)) ...[
                          if (i > 0 &&
                              !(_showComponentComposer &&
                                  _editingComponentIndex == 0 &&
                                  i == 1))
                            const Divider(height: 16, color: SemanticColors.border),
                          InkWell(
                            borderRadius: BorderRadius.circular(Radii.sm),
                            onTap: () => _openComponentComposer(
                              existing: formState.items[i],
                              index: i,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          formState.items[i].rawMaterialName ??
                                              'Material #${formState.items[i].rawMaterialId}',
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
                                        '₹${formState.items[i].itemCost.toStringAsFixed(2)}',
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
                                        tooltip: 'Remove material',
                                        padding: const EdgeInsets.only(left: 8),
                                        constraints: const BoxConstraints(),
                                        onPressed: () => formNotifier.removeItem(i),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      _ComponentMetaTag(
                                        label:
                                            '${formState.items[i].quantityRequired} ${formState.items[i].unitName ?? "Units"}',
                                      ),
                                      if (formState.items[i].scrapPercent > 0)
                                        _ComponentMetaTag(
                                          label: 'Scrap ${formState.items[i].scrapPercent}%',
                                        ),
                                      if (formState.items[i].unitCost > 0)
                                        _ComponentMetaTag(
                                          label:
                                              '₹${formState.items[i].unitCost.toStringAsFixed(2)}/unit',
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: SemanticColors.text,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: Spacing.xs),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: Spacing.md),
          ...children,
        ],
      ),
    );
  }
}

class _ComponentMetaTag extends StatelessWidget {
  const _ComponentMetaTag({required this.label});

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
