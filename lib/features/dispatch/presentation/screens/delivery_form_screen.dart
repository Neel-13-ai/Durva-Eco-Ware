import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/dispatch/application/delivery_form_controller.dart';
import 'package:durvaeco/features/dispatch/data/models/delivery_dto.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/customer_dto.dart';
import 'package:durvaeco/features/partners/data/models/transporter_dto.dart';
import 'package:durvaeco/features/partners/data/models/vehicle_dto.dart';
import 'package:durvaeco/features/sales/application/sales_providers.dart';
import 'package:durvaeco/features/sales/data/models/sale_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class DeliveryFormScreen extends ConsumerStatefulWidget {
  const DeliveryFormScreen({
    super.key,
    this.prefilledSale,
    this.existingDelivery,
  });

  final SaleDto? prefilledSale;
  final DeliveryDto? existingDelivery;

  @override
  ConsumerState<DeliveryFormScreen> createState() => _DeliveryFormScreenState();
}

class _DeliveryFormScreenState extends ConsumerState<DeliveryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _deliveryNoCtrl = TextEditingController();
  final _driverNameCtrl = TextEditingController();
  final _driverPhoneCtrl = TextEditingController();
  final _trackingCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _freightCtrl = TextEditingController();
  bool _submitted = false;

  bool get _isEditing => widget.existingDelivery != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = ref.read(deliveryFormControllerProvider.notifier);
      if (widget.existingDelivery != null) {
        final d = widget.existingDelivery!;
        controller.initForEdit(d);
        _deliveryNoCtrl.text = d.deliveryNumber;
        _driverNameCtrl.text = d.driverName ?? '';
        _driverPhoneCtrl.text = d.driverPhone ?? '';
        _trackingCtrl.text = d.trackingNumber ?? '';
        _addressCtrl.text = d.deliveryAddress ?? '';
        _freightCtrl.text =
            d.freightAmount > 0 ? d.freightAmount.toString() : '';
      } else if (widget.prefilledSale != null) {
        final s = widget.prefilledSale!;
        controller.initFromSale(s);
        _freightCtrl.text =
            s.transportCharge > 0 ? s.transportCharge.toString() : '';
      } else {
        controller.initForCreate();
      }
    });
  }

  @override
  void dispose() {
    _deliveryNoCtrl.dispose();
    _driverNameCtrl.dispose();
    _driverPhoneCtrl.dispose();
    _trackingCtrl.dispose();
    _addressCtrl.dispose();
    _freightCtrl.dispose();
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

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final success =
        await ref.read(deliveryFormControllerProvider.notifier).submit();
    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Delivery updated successfully'
                : 'Delivery dispatch created successfully',
          ),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/dispatch');
      }
      return;
    }

    final failure = ref.read(deliveryFormControllerProvider).failure;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Failed to save dispatch: ${failure?.message ?? "Unknown error"}',
        ),
        backgroundColor: SemanticColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(deliveryFormControllerProvider);
    final formNotifier = ref.read(deliveryFormControllerProvider.notifier);

    final salesAsync = ref.watch(salesListProvider);
    final customersAsync = ref.watch(customersListProvider);
    final transportersAsync = ref.watch(transportersListProvider);
    final vehiclesAsync = ref.watch(vehiclesListProvider);
    final isSubmitting = formState.formStatus == DeliveryFormStatus.submitting;

    const dropdownTextStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      color: SemanticColors.text,
    );

    return Scaffold(
      appBar: AppTopBar(
        title: _isEditing ? 'Edit Delivery Dispatch' : 'New Outward Dispatch',
        subtitle: _isEditing
            ? 'Update shipment & fleet details'
            : 'Assign fleet and dispatch confirmed order',
      ),
      backgroundColor: SemanticColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth;
          return Form(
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
                  title: 'Shipment Header',
                  icon: Icons.receipt_long_outlined,
                  children: [
                    TextFormField(
                      controller: _deliveryNoCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: _fieldDecoration(
                        label: 'Delivery / Challan Number *',
                        hint: 'e.g. DEL-1001',
                        prefixIcon: Icons.tag_outlined,
                        suffixIcon: _isEditing
                            ? null
                            : TextButton(
                                onPressed: () {
                                  final generated =
                                      'DEL-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                                  _deliveryNoCtrl.text = generated;
                                  formNotifier.updateDeliveryNumber(generated);
                                },
                                child: const Text(
                                  'Auto',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Delivery number is required'
                          : null,
                      onChanged: formNotifier.updateDeliveryNumber,
                    ),
                    const SizedBox(height: Spacing.md),
                    _responsivePair(
                      maxWidth: maxWidth,
                      first: salesAsync.when(
                        data: (List<SaleDto> sales) =>
                            DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue:
                              sales.any((s) => s.id == formState.saleId)
                                  ? formState.saleId
                                  : null,
                          style: dropdownTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Sales Order / Invoice *',
                            prefixIcon: Icons.inventory_2_outlined,
                          ),
                          items: sales
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.id,
                                  child: Text(
                                    '${s.invoiceNumber} - ${s.customerName ?? ""}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          validator: (v) =>
                              v == null ? 'Sales order is required' : null,
                          onChanged: widget.prefilledSale != null
                              ? null
                              : (val) {
                                  if (val != null) {
                                    final sale =
                                        sales.firstWhere((s) => s.id == val);
                                    formNotifier.initFromSale(sale);
                                  }
                                },
                        ),
                        loading: () => const ShimmerDropdown(
                          labelText: 'Sales Order / Invoice *',
                        ),
                        error: (err, _) => Text(
                          'Error loading sales: $err',
                          style: const TextStyle(color: SemanticColors.danger),
                        ),
                      ),
                      second: customersAsync.when(
                        data: (List<CustomerDto> customers) =>
                            DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue: customers
                                  .any((c) => c.id == formState.customerId)
                              ? formState.customerId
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
                          validator: (v) =>
                              v == null ? 'Customer is required' : null,
                          onChanged: (val) {
                            if (val != null) {
                              formNotifier.updateCustomerId(val);
                            }
                          },
                        ),
                        loading: () =>
                            const ShimmerDropdown(labelText: 'Customer *'),
                        error: (err, _) => Text(
                          'Error loading customers: $err',
                          style: const TextStyle(color: SemanticColors.danger),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.md),
                _FormSectionCard(
                  title: 'Transporter & Fleet Logistics',
                  icon: Icons.local_shipping_outlined,
                  children: [
                    _responsivePair(
                      maxWidth: maxWidth,
                      first: transportersAsync.when(
                        data: (List<TransporterDto> transporters) =>
                            DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue: transporters
                                  .any((t) => t.id == formState.transporterId)
                              ? formState.transporterId
                              : null,
                          style: dropdownTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Transporter',
                            prefixIcon: Icons.business_outlined,
                          ),
                          items: transporters
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t.id,
                                  child: Text(
                                    t.transporterName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) =>
                              formNotifier.updateTransporterId(val),
                        ),
                        loading: () =>
                            const ShimmerDropdown(labelText: 'Transporter'),
                        error: (err, _) => Text('Error: $err'),
                      ),
                      second: vehiclesAsync.when(
                        data: (List<VehicleDto> vehicles) {
                          final filteredVehicles = formState.transporterId != null
                              ? vehicles
                                  .where((v) =>
                                      v.transporterId ==
                                      formState.transporterId)
                                  .toList()
                              : vehicles;
                          return DropdownButtonFormField<int>(
                            isExpanded: true,
                            initialValue: filteredVehicles
                                    .any((v) => v.id == formState.vehicleId)
                                ? formState.vehicleId
                                : null,
                            style: dropdownTextStyle,
                            decoration: _fieldDecoration(
                              label: 'Vehicle / Truck',
                              prefixIcon: Icons.directions_car_outlined,
                            ),
                            items: filteredVehicles
                                .map(
                                  (v) => DropdownMenuItem(
                                    value: v.id,
                                    child: Text(
                                      '${v.vehicleNumber} (${v.vehicleType})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                final veh =
                                    vehicles.firstWhere((v) => v.id == val);
                                formNotifier.updateVehicle(veh);
                                _driverNameCtrl.text = veh.driverName ?? '';
                                _driverPhoneCtrl.text = veh.driverPhone ?? '';
                              }
                            },
                          );
                        },
                        loading: () =>
                            const ShimmerDropdown(labelText: 'Vehicle / Truck'),
                        error: (err, _) => Text('Error: $err'),
                      ),
                    ),
                    const SizedBox(height: Spacing.md),
                    _responsivePair(
                      maxWidth: maxWidth,
                      first: TextFormField(
                        controller: _driverNameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: _fieldDecoration(
                          label: 'Driver Name',
                          prefixIcon: Icons.badge_outlined,
                        ),
                        onChanged: formNotifier.updateDriverName,
                      ),
                      second: TextFormField(
                        controller: _driverPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        decoration: _fieldDecoration(
                          label: 'Driver Phone',
                          prefixIcon: Icons.phone_outlined,
                        ),
                        onChanged: formNotifier.updateDriverPhone,
                      ),
                    ),
                    const SizedBox(height: Spacing.md),
                    _responsivePair(
                      maxWidth: maxWidth,
                      first: TextFormField(
                        controller: _trackingCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: _fieldDecoration(
                          label: 'Tracking / LR No',
                          prefixIcon: Icons.qr_code_2_outlined,
                        ),
                        onChanged: formNotifier.updateTrackingNumber,
                      ),
                      second: TextFormField(
                        controller: _freightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.next,
                        decoration: _fieldDecoration(
                          label: 'Freight (₹)',
                          prefixIcon: Icons.currency_rupee,
                        ),
                        onChanged: (v) => formNotifier.updateFreightAmount(
                          double.tryParse(v) ?? 0.0,
                        ),
                      ),
                    ),
                    const SizedBox(height: Spacing.md),
                    TextFormField(
                      controller: _addressCtrl,
                      maxLines: 2,
                      textInputAction: TextInputAction.done,
                      decoration: _fieldDecoration(
                        label: 'Delivery Destination Address',
                        prefixIcon: Icons.location_on_outlined,
                      ),
                      onChanged: formNotifier.updateDeliveryAddress,
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.md),
                _FormSectionCard(
                  title: 'Items to Dispatch',
                  icon: Icons.inventory_2_outlined,
                  trailing: Text(
                    '${formState.totalDispatchedUnits.toStringAsFixed(0)} pcs',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: BrandColors.primary,
                    ),
                  ),
                  children: [
                    if (formState.items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'Select a sales order to load items for dispatch.',
                          style: TextStyle(color: SemanticColors.textMuted),
                        ),
                      )
                    else
                      Column(
                        children: [
                          for (var i = 0; i < formState.items.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                height: 16,
                                color: SemanticColors.border,
                              ),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        formState.items[i].productName ??
                                            'Product #${formState.items[i].productId}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: SemanticColors.text,
                                        ),
                                      ),
                                      Text(
                                        'Product ID: ${formState.items[i].productId}',
                                        style: const TextStyle(
                                          fontSize: FontSizes.caption,
                                          color: SemanticColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: Spacing.sm),
                                SizedBox(
                                  width: 110,
                                  child: TextFormField(
                                    key: ValueKey(
                                      'del_qty_${i}_${formState.items[i].productId}_${formState.items.length}',
                                    ),
                                    initialValue: formState.items[i].quantity
                                        .toStringAsFixed(0),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: _fieldDecoration(
                                      label: 'Qty',
                                    ),
                                    onChanged: (v) {
                                      final num = double.tryParse(v) ?? 0.0;
                                      formNotifier.updateItemQuantity(i, num);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ],
            ),
          );
        },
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
                        ? 'Update Dispatch'
                        : 'Confirm & Dispatch',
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
