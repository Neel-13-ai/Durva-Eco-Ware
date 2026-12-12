import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/production/application/controllers/production_execution_controller.dart';
import 'package:durvaeco/features/production/application/providers/production_providers.dart';
import 'package:durvaeco/features/production/data/models/production_material_issue_dto.dart';
import 'package:durvaeco/features/production/data/models/production_order_dto.dart';
import 'package:durvaeco/features/production/data/models/production_output_dto.dart';
import 'package:durvaeco/features/production/data/models/quality_check_dto.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProductionStageTrackerScreen extends ConsumerWidget {
  const ProductionStageTrackerScreen({
    super.key,
    required this.orderId,
    this.initialOrder,
  });

  final int orderId;
  final ProductionOrderDto? initialOrder;

  void _showSnackBar(BuildContext context, String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? SemanticColors.danger : BrandColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showIssueDialog(
    BuildContext context,
    WidgetRef ref,
    ProductionMaterialIssueDto mat,
  ) async {
    final formKey = GlobalKey<FormState>();
    final remaining = (mat.requiredQty - mat.issuedQty).clamp(0.0, double.infinity);
    final qtyCtrl = TextEditingController(
      text: remaining > 0 ? remaining.toStringAsFixed(1) : '',
    );
    final batchCtrl = TextEditingController(
      text: 'RM-BATCH-${DateTime.now().millisecondsSinceEpoch % 10000}',
    );
    bool isSubmitting = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
          insetPadding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: Spacing.lg),
          title: Text(
            'Issue ${mat.productName ?? 'Raw Material'}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: SemanticColors.text),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Required: ${mat.requiredQty.toStringAsFixed(1)} • Already Issued: ${mat.issuedQty.toStringAsFixed(1)} ${mat.unitName ?? 'Units'}',
                    style: const TextStyle(fontSize: 13, color: SemanticColors.textMuted),
                  ),
                  const SizedBox(height: Spacing.md),
                  TextFormField(
                    controller: qtyCtrl,
                    enabled: !isSubmitting,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Quantity to Issue *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final parsed = double.tryParse((v ?? '').trim());
                      if (parsed == null || parsed <= 0) {
                        return 'Enter a quantity greater than 0';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: Spacing.md),
                  TextFormField(
                    controller: batchCtrl,
                    enabled: !isSubmitting,
                    decoration: const InputDecoration(
                      labelText: 'Material Batch No.',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: Spacing.md),
                    _DialogErrorBanner(message: errorMsg!),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            _DialogSubmitButton(
              label: 'Confirm Issue',
              loadingLabel: 'Issuing...',
              isSubmitting: isSubmitting,
              onPressed: () async {
                if (!(formKey.currentState?.validate() ?? false)) return;
                setState(() {
                  isSubmitting = true;
                  errorMsg = null;
                });

                final qty = double.parse(qtyCtrl.text.trim());
                final issue = mat.copyWith(
                  issuedQty: mat.issuedQty + qty,
                  batchNo: batchCtrl.text.trim(),
                );

                final ok = await ref
                    .read(productionExecutionControllerProvider.notifier)
                    .issueMaterial(issue);
                if (!ctx.mounted) return;
                if (ok) {
                  Navigator.of(ctx).pop();
                  _showSnackBar(context, 'Materials issued from warehouse to floor!');
                } else {
                  setState(() {
                    isSubmitting = false;
                    errorMsg = _cleanError(
                      ref.read(productionExecutionControllerProvider).error,
                      'Failed to issue material.',
                    );
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showQcDialog(
    BuildContext context,
    WidgetRef ref,
    ProductionOrderDto order,
  ) async {
    final formKey = GlobalKey<FormState>();
    final defaultSample = order.plannedQty > 0 && order.plannedQty < 50
        ? order.plannedQty.toStringAsFixed(0)
        : '50';
    final sampleCtrl = TextEditingController(text: defaultSample);
    final passedCtrl = TextEditingController(text: defaultSample);
    final remarksCtrl = TextEditingController(text: 'Visual inspection & drop test passed.');
    QualityResult result = QualityResult.pass;
    bool isSubmitting = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setState) {
          final sampleVal = double.tryParse(sampleCtrl.text.trim()) ?? 0.0;
          final passedVal = double.tryParse(passedCtrl.text.trim()) ?? 0.0;
          final failedVal = (sampleVal - passedVal).clamp(0.0, double.infinity);

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
            insetPadding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: Spacing.lg),
            title: const Text(
              'Quality Inspection (QC)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: SemanticColors.text),
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${order.productionNumber} • ${order.finishedProductName ?? 'Finished Good #${order.finishedProductId}'}',
                      style: const TextStyle(fontSize: 13, color: SemanticColors.textMuted),
                    ),
                    const SizedBox(height: Spacing.md),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: sampleCtrl,
                            enabled: !isSubmitting,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Sample Qty *',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              final s = double.tryParse((v ?? '').trim());
                              if (s == null || s <= 0) return 'Must be > 0';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: Spacing.sm),
                        Expanded(
                          child: TextFormField(
                            controller: passedCtrl,
                            enabled: !isSubmitting,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Passed Qty *',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              final p = double.tryParse((v ?? '').trim());
                              final s = double.tryParse(sampleCtrl.text.trim()) ?? 0.0;
                              if (p == null || p < 0) return 'Must be ≥ 0';
                              if (s > 0 && p > s) return 'Exceeds sample';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.xs),
                    Text(
                      'Failed / Rejected Qty: ${failedVal.toStringAsFixed(1)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: failedVal > 0 ? SemanticColors.warning : SemanticColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: Spacing.md),
                    DropdownButtonFormField<QualityResult>(
                      isExpanded: true,
                      initialValue: result,
                      decoration: const InputDecoration(
                        labelText: 'Inspection Verdict *',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: QualityResult.pass,
                          child: Text('PASS (Approved for Output)', overflow: TextOverflow.ellipsis),
                        ),
                        DropdownMenuItem(
                          value: QualityResult.rework,
                          child: Text('REWORK (Requires Correction)', overflow: TextOverflow.ellipsis),
                        ),
                        DropdownMenuItem(
                          value: QualityResult.fail,
                          child: Text('FAIL (Reject to Waste)', overflow: TextOverflow.ellipsis),
                        ),
                      ],
                      onChanged: isSubmitting
                          ? null
                          : (val) {
                              if (val != null) setState(() => result = val);
                            },
                    ),
                    const SizedBox(height: Spacing.md),
                    TextFormField(
                      controller: remarksCtrl,
                      enabled: !isSubmitting,
                      decoration: const InputDecoration(
                        labelText: 'Inspector Remarks',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 2,
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: Spacing.md),
                      _DialogErrorBanner(message: errorMsg!),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              _DialogSubmitButton(
                label: 'Save QC',
                loadingLabel: 'Saving QC...',
                isSubmitting: isSubmitting,
                onPressed: () async {
                  if (!(formKey.currentState?.validate() ?? false)) return;
                  setState(() {
                    isSubmitting = true;
                    errorMsg = null;
                  });

                  final sample = double.parse(sampleCtrl.text.trim());
                  final passed = double.parse(passedCtrl.text.trim());
                  final failed = (sample - passed).clamp(0.0, double.infinity);

                  final qc = QualityCheckDto(
                    id: 0,
                    productionOrderId: order.id,
                    productId: order.finishedProductId,
                    productName: order.finishedProductName,
                    batchNo: 'FG-BATCH-${order.id}',
                    sampleQty: sample,
                    passedQty: passed,
                    failedQty: failed,
                    result: result,
                    checkedBy: '1',
                    checkDate: DateTime.now(),
                    remarks: remarksCtrl.text.trim(),
                  );

                  final ok = await ref
                      .read(productionExecutionControllerProvider.notifier)
                      .recordQC(qc);
                  if (!ctx.mounted) return;
                  if (ok) {
                    Navigator.of(ctx).pop();
                    _showSnackBar(context, 'Quality Check recorded!');
                  } else {
                    setState(() {
                      isSubmitting = false;
                      errorMsg = _cleanError(
                        ref.read(productionExecutionControllerProvider).error,
                        'Failed to save Quality Check.',
                      );
                    });
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showOutputDialog(
    BuildContext context,
    WidgetRef ref,
    ProductionOrderDto order,
  ) async {
    final formKey = GlobalKey<FormState>();
    final goodCtrl = TextEditingController(
      text: order.plannedQty > 0 ? order.plannedQty.toStringAsFixed(0) : '',
    );
    final rejectCtrl = TextEditingController(text: '0');
    final batchCtrl = TextEditingController(
      text: 'FG-${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}-${order.id}',
    );
    bool isSubmitting = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setState) {
          final goodVal = double.tryParse(goodCtrl.text.trim()) ?? 0.0;
          final rejectVal = double.tryParse(rejectCtrl.text.trim()) ?? 0.0;
          final totalVal = goodVal + rejectVal;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
            insetPadding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: Spacing.lg),
            title: const Text(
              'Record Finished Goods Output',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: SemanticColors.text),
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Target Qty: ${order.plannedQty.toStringAsFixed(0)} • Already Recorded: ${order.totalGoodOutput.toStringAsFixed(0)}',
                      style: const TextStyle(fontSize: 13, color: SemanticColors.textMuted),
                    ),
                    const SizedBox(height: Spacing.md),
                    TextFormField(
                      controller: batchCtrl,
                      enabled: !isSubmitting,
                      decoration: const InputDecoration(
                        labelText: 'Finished Goods Batch No. *',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Batch number is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: Spacing.md),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: goodCtrl,
                            enabled: !isSubmitting,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Good Qty *',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              final g = double.tryParse((v ?? '').trim());
                              if (g == null || g < 0) return 'Must be ≥ 0';
                              final r = double.tryParse(rejectCtrl.text.trim()) ?? 0.0;
                              if (g + r <= 0) return 'Total must be > 0';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: Spacing.sm),
                        Expanded(
                          child: TextFormField(
                            controller: rejectCtrl,
                            enabled: !isSubmitting,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Reject Qty',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              final r = double.tryParse((v ?? '').trim());
                              if (r == null || r < 0) return 'Must be ≥ 0';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.xs),
                    Text(
                      'Total Produced: ${totalVal.toStringAsFixed(1)} Units',
                      style: const TextStyle(fontSize: 12, color: SemanticColors.textMuted),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: Spacing.md),
                      _DialogErrorBanner(message: errorMsg!),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              _DialogSubmitButton(
                label: 'Confirm Inward',
                loadingLabel: 'Saving...',
                isSubmitting: isSubmitting,
                onPressed: () async {
                  if (!(formKey.currentState?.validate() ?? false)) return;
                  setState(() {
                    isSubmitting = true;
                    errorMsg = null;
                  });

                  final good = double.parse(goodCtrl.text.trim());
                  final reject = double.tryParse(rejectCtrl.text.trim()) ?? 0.0;

                  final output = ProductionOutputDto(
                    id: 0,
                    productionOrderId: order.id,
                    productId: order.finishedProductId,
                    productName: order.finishedProductName,
                    producedQty: good + reject,
                    goodQty: good,
                    rejectQty: reject,
                    batchNo: batchCtrl.text.trim(),
                    outputDate: DateTime.now(),
                  );

                  final ok = await ref
                      .read(productionExecutionControllerProvider.notifier)
                      .recordOutput(output);
                  if (!ctx.mounted) return;
                  if (ok) {
                    Navigator.of(ctx).pop();
                    _showSnackBar(context, 'Finished goods output recorded!');
                  } else {
                    setState(() {
                      isSubmitting = false;
                      errorMsg = _cleanError(
                        ref.read(productionExecutionControllerProvider).error,
                        'Failed to record output.',
                      );
                    });
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  String _cleanError(Object? err, String fallback) {
    if (err == null) return fallback;
    final raw = err.toString().replaceFirst('Exception: ', '').trim();
    return raw.isEmpty ? fallback : raw;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderAsync = ref.watch(productionOrderDetailProvider(orderId));
    final executionState = ref.watch(productionExecutionControllerProvider);
    final isBusy = executionState.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manufacturing Floor Tracker'),
        backgroundColor: BrandColors.primary,
        foregroundColor: BrandColors.onPrimary,
        elevation: 0,
      ),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async {
          ref.invalidate(productionOrderDetailProvider(orderId));
          try {
            await ref.read(productionOrderDetailProvider(orderId).future);
          } catch (_) {}
        },
        child: Builder(
          builder: (context) {
            final order = orderAsync.valueOrNull ?? initialOrder;
            if (order == null) {
              if (orderAsync.isLoading) {
                return const ShimmerDetailCard();
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.55,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(Spacing.lg),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline, size: 44, color: SemanticColors.textMuted),
                            const SizedBox(height: Spacing.sm),
                            Text(
                              orderAsync.hasError
                                  ? _cleanError(orderAsync.error, 'Failed to load production order')
                                  : 'Production order not found',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: SemanticColors.textMuted),
                            ),
                            const SizedBox(height: Spacing.md),
                            OutlinedButton.icon(
                              onPressed: () => ref.invalidate(productionOrderDetailProvider(orderId)),
                              icon: const Icon(Icons.refresh, size: 18),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            final totalRejected = order.outputs.fold<double>(0.0, (s, o) => s + o.rejectQty);

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(Spacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (orderAsync.isLoading && initialOrder != null)
                    const Padding(
                      padding: EdgeInsets.only(bottom: Spacing.sm),
                      child: LinearProgressIndicator(color: BrandColors.primary),
                    ),

                  // Header Status & Action Card
                  Container(
                    width: double.infinity,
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
                            Expanded(
                              child: Text(
                                order.productionNumber,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: SemanticColors.text,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: Spacing.sm),
                            _ProductionStatusBadge(status: order.status),
                          ],
                        ),
                        const SizedBox(height: Spacing.sm),
                        Text(
                          order.finishedProductName ?? 'Finished Good #${order.finishedProductId}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: SemanticColors.text,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: Spacing.xs),
                        Text(
                          order.shiftName,
                          style: const TextStyle(fontSize: 13, color: SemanticColors.textMuted),
                        ),
                        const SizedBox(height: Spacing.md),
                        Row(
                          children: [
                            _MetricTile(
                              label: 'Target',
                              value: order.plannedQty.toStringAsFixed(0),
                            ),
                            _MetricTile(
                              label: 'Good Output',
                              value: order.totalGoodOutput.toStringAsFixed(0),
                              valueColor: SemanticColors.success,
                            ),
                            _MetricTile(
                              label: 'Rejected',
                              value: totalRejected.toStringAsFixed(0),
                              valueColor: totalRejected > 0
                                  ? SemanticColors.danger
                                  : SemanticColors.textMuted,
                            ),
                          ],
                        ),
                        if (order.status == ProductionStatus.planned ||
                            order.status == ProductionStatus.inProgress) ...[
                          const Divider(height: Spacing.lg, color: SemanticColors.border),
                          if (order.status == ProductionStatus.planned)
                            SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: ElevatedButton.icon(
                                onPressed: isBusy
                                    ? null
                                    : () async {
                                        final ok = await ref
                                            .read(productionExecutionControllerProvider.notifier)
                                            .startProduction(order.id);
                                        if (context.mounted) {
                                          _showSnackBar(
                                            context,
                                            ok ? 'Production started!' : 'Failed to start production.',
                                            isError: !ok,
                                          );
                                        }
                                      },
                                icon: isBusy
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: BrandColors.onPrimary,
                                        ),
                                      )
                                    : const Icon(Icons.play_arrow, size: 20),
                                label: Text(isBusy ? 'Starting...' : 'Start Production'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: SemanticColors.info,
                                  foregroundColor: BrandColors.onPrimary,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(Radii.md),
                                  ),
                                ),
                              ),
                            ),
                          if (order.status == ProductionStatus.inProgress) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 44,
                                    child: OutlinedButton.icon(
                                      onPressed: isBusy ? null : () => _showQcDialog(context, ref, order),
                                      icon: const Icon(Icons.verified_outlined, size: 18),
                                      label: const Text(
                                        'Quality Check',
                                        style: TextStyle(fontSize: 13),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: BrandColors.primary,
                                        side: const BorderSide(color: BrandColors.primary),
                                        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(Radii.md),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: Spacing.sm),
                                Expanded(
                                  child: SizedBox(
                                    height: 44,
                                    child: ElevatedButton.icon(
                                      onPressed: isBusy ? null : () => _showOutputDialog(context, ref, order),
                                      icon: const Icon(Icons.inventory_2_outlined, size: 18),
                                      label: const Text(
                                        'Record Output',
                                        style: TextStyle(fontSize: 13),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: BrandColors.primary,
                                        foregroundColor: BrandColors.onPrimary,
                                        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(Radii.md),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: Spacing.sm),
                            SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: ElevatedButton.icon(
                                onPressed: isBusy
                                    ? null
                                    : () async {
                                        final ok = await ref
                                            .read(productionExecutionControllerProvider.notifier)
                                            .completeProduction(order.id);
                                        if (context.mounted) {
                                          _showSnackBar(
                                            context,
                                            ok
                                                ? 'Production order marked as Completed!'
                                                : 'Failed to complete production order.',
                                            isError: !ok,
                                          );
                                        }
                                      },
                                icon: isBusy
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: BrandColors.onPrimary,
                                        ),
                                      )
                                    : const Icon(Icons.check_circle_outline, size: 20),
                                label: Text(isBusy ? 'Completing...' : 'Complete Production Run'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: BrandColors.secondary,
                                  foregroundColor: BrandColors.onPrimary,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(Radii.md),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: Spacing.md),

                  // Material Issues Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Material Requisitions (${order.materials.length})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: SemanticColors.text,
                        ),
                      ),
                      if (order.isMaterialsFullyIssued)
                        const Text(
                          'All Issued',
                          style: TextStyle(
                            color: SemanticColors.success,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Spacing.sm),

                  if (order.materials.isEmpty)
                    const _EmptySectionCard(message: 'No material requisitions linked to this run.')
                  else
                    ...order.materials.map(
                      (m) => Card(
                        margin: const EdgeInsets.only(bottom: Spacing.sm),
                        elevation: 0,
                        color: SemanticColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Radii.md),
                          side: const BorderSide(color: SemanticColors.border),
                        ),
                        child: ListTile(
                          title: Text(
                            m.productName ?? 'Material #${m.productId}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Required: ${m.requiredQty.toStringAsFixed(1)} • Issued: ${m.issuedQty.toStringAsFixed(1)} ${m.unitName ?? 'Units'}',
                          ),
                          trailing: m.isFullyIssued
                              ? const Icon(Icons.check_circle, color: SemanticColors.success, size: 22)
                              : OutlinedButton(
                                  onPressed: isBusy ? null : () => _showIssueDialog(context, ref, m),
                                  style: OutlinedButton.styleFrom(foregroundColor: BrandColors.primary),
                                  child: const Text('Issue'),
                                ),
                        ),
                      ),
                    ),
                  const SizedBox(height: Spacing.md),

                  // Recorded Outputs Section
                  if (order.outputs.isNotEmpty) ...[
                    Text(
                      'Recorded Outputs (${order.outputs.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: SemanticColors.text,
                      ),
                    ),
                    const SizedBox(height: Spacing.sm),
                    ...order.outputs.map(
                      (out) => Card(
                        margin: const EdgeInsets.only(bottom: Spacing.sm),
                        elevation: 0,
                        color: SemanticColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Radii.md),
                          side: const BorderSide(color: SemanticColors.border),
                        ),
                        child: ListTile(
                          leading: const Icon(Icons.inventory_2_outlined, color: BrandColors.primary),
                          title: Text(
                            out.batchNo.isNotEmpty ? out.batchNo : 'Batch #${out.id}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Good: ${out.goodQty.toStringAsFixed(0)} • Reject: ${out.rejectQty.toStringAsFixed(0)}',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: Spacing.md),
                  ],

                  // Multi-Stage Sequential Tracker
                  Text(
                    'Manufacturing Stages (${order.stages.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: SemanticColors.text,
                    ),
                  ),
                  const SizedBox(height: Spacing.sm),

                  if (order.stages.isEmpty)
                    const _EmptySectionCard(
                      message: 'Use Quality Check, Record Output, and Complete Run above to finish this batch.',
                    )
                  else
                    ...order.stages.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final stage = entry.value;
                      final stageColor = stage.isCompleted
                          ? SemanticColors.success
                          : (stage.isInProgress ? SemanticColors.info : SemanticColors.textMuted);

                      return Card(
                        margin: const EdgeInsets.only(bottom: Spacing.sm),
                        elevation: 0,
                        color: SemanticColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Radii.md),
                          side: BorderSide(
                            color: stage.isCompleted || stage.isInProgress
                                ? stageColor
                                : SemanticColors.border,
                          ),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            radius: 14,
                            backgroundColor: stage.isPending ? SemanticColors.border : stageColor,
                            foregroundColor: stage.isPending ? SemanticColors.textMuted : BrandColors.onPrimary,
                            child: Text(
                              '${idx + 1}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                          title: Text(
                            stage.stageName ?? 'Stage #${stage.stageId}',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          subtitle: Text(
                            stage.status.name.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: stageColor,
                            ),
                          ),
                          trailing: stage.isPending
                              ? OutlinedButton(
                                  onPressed: isBusy
                                      ? null
                                      : () => ref
                                          .read(productionExecutionControllerProvider.notifier)
                                          .startStage(stage),
                                  style: OutlinedButton.styleFrom(foregroundColor: SemanticColors.info),
                                  child: const Text('Start'),
                                )
                              : (stage.isInProgress
                                  ? ElevatedButton(
                                      onPressed: isBusy
                                          ? null
                                          : () => ref
                                              .read(productionExecutionControllerProvider.notifier)
                                              .completeStage(stage),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: BrandColors.secondary,
                                        foregroundColor: BrandColors.onPrimary,
                                      ),
                                      child: const Text('Complete'),
                                    )
                                  : const Icon(Icons.check_circle, color: SemanticColors.success, size: 22)),
                        ),
                      );
                    }),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ProductionStatusBadge extends StatelessWidget {
  const _ProductionStatusBadge({required this.status});
  final ProductionStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      ProductionStatus.draft => ('DRAFT', SemanticColors.textMuted),
      ProductionStatus.planned => ('PLANNED', SemanticColors.info),
      ProductionStatus.inProgress => ('IN PROGRESS', SemanticColors.warning),
      ProductionStatus.completed => ('COMPLETED', SemanticColors.success),
      ProductionStatus.cancelled => ('CANCELLED', SemanticColors.danger),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Text(
        label,
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: color),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    this.valueColor = SemanticColors.text,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: SemanticColors.textMuted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: valueColor),
          ),
        ],
      ),
    );
  }
}

class _EmptySectionCard extends StatelessWidget {
  const _EmptySectionCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: SemanticColors.border),
      ),
      child: Text(
        message,
        style: const TextStyle(fontSize: 13, color: SemanticColors.textMuted),
      ),
    );
  }
}

class _DialogErrorBanner extends StatelessWidget {
  const _DialogErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Spacing.sm),
      decoration: BoxDecoration(
        color: SemanticColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: SemanticColors.danger.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 18, color: SemanticColors.danger),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12, color: SemanticColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

class _DialogSubmitButton extends StatelessWidget {
  const _DialogSubmitButton({
    required this.label,
    required this.loadingLabel,
    required this.isSubmitting,
    required this.onPressed,
  });

  final String label;
  final String loadingLabel;
  final bool isSubmitting;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: isSubmitting ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: BrandColors.primary,
        foregroundColor: BrandColors.onPrimary,
        minimumSize: const Size(120, 42),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
      ),
      child: isSubmitting
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: BrandColors.onPrimary),
                ),
                const SizedBox(width: Spacing.sm),
                Text(loadingLabel),
              ],
            )
          : Text(label),
    );
  }
}
