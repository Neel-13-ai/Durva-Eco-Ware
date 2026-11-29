import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/vehicle_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class VehicleFormScreen extends ConsumerStatefulWidget {
  const VehicleFormScreen({
    super.key,
    this.vehicleId,
    this.initialVehicle,
  });

  final int? vehicleId;
  final VehicleDto? initialVehicle;

  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends ConsumerState<VehicleFormScreen> {
  static const List<String> _standardTypes = [
    'Truck (10 Ton)',
    'Mini Truck (Tata Ace)',
    'Container (20 Ft)',
    'Pickup (1.5 Ton)',
  ];

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _numCtrl;
  late final TextEditingController _driverCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _capacityCtrl;

  int? _selectedTransporterId;
  String _vehicleType = _standardTypes.first;
  bool _isActive = true;
  bool _loadingInitial = false;
  String? _loadError;

  bool get _isEditing => widget.vehicleId != null && widget.vehicleId! > 0;

  @override
  void initState() {
    super.initState();
    final v = widget.initialVehicle;
    _numCtrl = TextEditingController(text: v?.vehicleNumber ?? '');
    _driverCtrl = TextEditingController(text: v?.driverName ?? '');
    _phoneCtrl = TextEditingController(text: v?.driverPhone ?? '');
    _capacityCtrl = TextEditingController(text: v?.capacity ?? '');
    _selectedTransporterId =
        v != null && v.transporterId > 0 ? v.transporterId : null;
    _vehicleType = v?.vehicleType ?? _standardTypes.first;
    _isActive = v?.isActive ?? true;

    if (_isEditing && v == null) {
      _loadingInitial = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadVehicle();
      });
    }
  }

  Future<void> _loadVehicle() async {
    final vehicleId = widget.vehicleId;
    if (vehicleId == null) return;

    setState(() {
      _loadingInitial = true;
      _loadError = null;
    });

    final repo = ref.read(vehicleRepositoryProvider);
    final result = await repo.getById(vehicleId);
    if (!mounted) return;

    result.when(
      success: (vehicle) => _populateControllers(vehicle),
      failure: (failure) {
        final cachedList = ref.read(vehiclesListProvider).valueOrNull;
        VehicleDto? fallback;
        if (cachedList != null) {
          for (final item in cachedList) {
            if (item.id == vehicleId) {
              fallback = item;
              break;
            }
          }
        }
        if (fallback != null) {
          _populateControllers(fallback);
        } else {
          setState(() {
            _loadingInitial = false;
            _loadError = failure.message;
          });
        }
      },
    );
  }

  void _populateControllers(VehicleDto v) {
    _numCtrl.text = v.vehicleNumber;
    _driverCtrl.text = v.driverName ?? '';
    _phoneCtrl.text = v.driverPhone ?? '';
    _capacityCtrl.text = v.capacity ?? '';
    setState(() {
      _selectedTransporterId = v.transporterId > 0 ? v.transporterId : null;
      _vehicleType = v.vehicleType;
      _isActive = v.isActive;
      _loadingInitial = false;
      _loadError = null;
    });
  }

  @override
  void dispose() {
    _numCtrl.dispose();
    _driverCtrl.dispose();
    _phoneCtrl.dispose();
    _capacityCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final dto = VehicleDto(
      id: widget.vehicleId ?? 0,
      transporterId: _selectedTransporterId!,
      vehicleNumber: _numCtrl.text.trim().toUpperCase(),
      driverName:
          _driverCtrl.text.trim().isEmpty ? null : _driverCtrl.text.trim(),
      driverPhone:
          _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
      vehicleType: _vehicleType,
      capacity:
          _capacityCtrl.text.trim().isEmpty ? null : _capacityCtrl.text.trim(),
      isActive: _isActive,
    );

    final ok = await ref
        .read(vehicleFormControllerProvider.notifier)
        .save(dto, isEditing: _isEditing);
    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Vehicle updated successfully'
                : 'Vehicle added successfully',
          ),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/partners/vehicles');
      }
      return;
    }

    final errorState = ref.read(vehicleFormControllerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Failed to save vehicle: ${errorState.error ?? "Unknown error"}',
        ),
        backgroundColor: SemanticColors.danger,
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    IconData? prefixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 18) : null,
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
    if (maxWidth >= 600) {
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

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(vehicleFormControllerProvider);
    final transportersAsync = ref.watch(activeTransportersProvider);
    final isSubmitting = formState.isLoading;

    final availableTypes = _standardTypes.contains(_vehicleType)
        ? _standardTypes
        : [_vehicleType, ..._standardTypes];

    return Scaffold(
      appBar: AppTopBar(
        title: _isEditing ? 'Edit Vehicle' : 'New Vehicle',
        subtitle: _isEditing
            ? 'Update fleet vehicle & driver details'
            : 'Register a truck and assign a transporter',
      ),
      backgroundColor: SemanticColors.background,
      body: _loadingInitial
          ? const _VehicleFormShimmer()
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
                          'Unable to load vehicle',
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
                          onPressed: _loadVehicle,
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
                            title: 'Vehicle & Transporter',
                            icon: Icons.local_shipping_outlined,
                            children: [
                              transportersAsync.when(
                                data: (transporters) {
                                  final validTransporterId = transporters
                                          .any((t) => t.id == _selectedTransporterId)
                                      ? _selectedTransporterId
                                      : null;
                                  return DropdownButtonFormField<int>(
                                    isExpanded: true,
                                    initialValue: validTransporterId,
                                    decoration: _fieldDecoration(
                                      label: 'Transporter *',
                                      hint: 'Select transporter',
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
                                    validator: (val) => val == null
                                        ? 'Transporter is required'
                                        : null,
                                    onChanged: (val) => setState(
                                      () => _selectedTransporterId = val,
                                    ),
                                  );
                                },
                                loading: () =>
                                    const ShimmerDropdown(labelText: 'Transporter *'),
                                error: (_, __) => const Text(
                                  'Error loading transporters',
                                  style: TextStyle(color: SemanticColors.danger),
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: TextFormField(
                                  controller: _numCtrl,
                                  textCapitalization: TextCapitalization.characters,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Vehicle Number *',
                                    hint: 'e.g. GJ-05-AB-1234',
                                    prefixIcon: Icons.confirmation_number_outlined,
                                  ),
                                  validator: (val) =>
                                      (val == null || val.trim().isEmpty)
                                          ? 'Vehicle number is required'
                                          : null,
                                ),
                                second: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _vehicleType,
                                  decoration: _fieldDecoration(
                                    label: 'Vehicle Type',
                                    hint: 'Select vehicle type',
                                    prefixIcon: Icons.category_outlined,
                                  ),
                                  items: availableTypes
                                      .map(
                                        (type) => DropdownMenuItem(
                                          value: type,
                                          child: Text(
                                            type,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _vehicleType = val);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: Spacing.md),
                          _FormSectionCard(
                            title: 'Driver & Capacity',
                            icon: Icons.badge_outlined,
                            children: [
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: TextFormField(
                                  controller: _driverCtrl,
                                  textCapitalization: TextCapitalization.words,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Driver Name',
                                    hint: 'Primary driver name',
                                    prefixIcon: Icons.person_outline,
                                  ),
                                ),
                                second: TextFormField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.done,
                                  decoration: _fieldDecoration(
                                    label: 'Driver Phone',
                                    hint: 'e.g. +91 98765 43210',
                                    prefixIcon: Icons.phone_outlined,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_isEditing) ...[
                            const SizedBox(height: Spacing.md),
                            Material(
                              color: SemanticColors.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(Radii.md),
                                side: const BorderSide(color: SemanticColors.border),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: SwitchListTile(
                                value: _isActive,
                                activeThumbColor: BrandColors.primary,
                                title: const Text(
                                  'Active Vehicle',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: SemanticColors.text,
                                  ),
                                ),
                                subtitle: const Text(
                                  'Inactive vehicles are hidden from dispatch selection',
                                  style: TextStyle(
                                    fontSize: FontSizes.caption,
                                    color: SemanticColors.textMuted,
                                  ),
                                ),
                                onChanged: (val) => setState(() => _isActive = val),
                              ),
                            ),
                          ],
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
                              ? 'Update Vehicle'
                              : 'Save Vehicle',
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
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: SemanticColors.text,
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

class _VehicleFormShimmer extends StatelessWidget {
  const _VehicleFormShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(Spacing.md),
      itemCount: 2,
      separatorBuilder: (_, __) => const SizedBox(height: Spacing.md),
      itemBuilder: (_, index) => Container(
        padding: const EdgeInsets.all(Spacing.md),
        decoration: BoxDecoration(
          color: SemanticColors.surface,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: SemanticColors.border),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerBox(width: 150, height: 16),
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
