import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/supplier_dto.dart';

class SupplierFormScreen extends ConsumerStatefulWidget {
  const SupplierFormScreen({super.key, this.supplierId});

  final int? supplierId;

  @override
  ConsumerState<SupplierFormScreen> createState() => _SupplierFormScreenState();
}

class _SupplierFormScreenState extends ConsumerState<SupplierFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameCtrl;
  late TextEditingController _codeCtrl;
  late TextEditingController _contactCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _cityCtrl;
  late TextEditingController _stateCtrl;
  late TextEditingController _zipCtrl;
  late TextEditingController _gstCtrl;
  late TextEditingController _paymentTermsCtrl;
  late TextEditingController _openingBalanceCtrl;
  bool _isActive = true;
  bool _loadingInitial = false;
  String? _loadError;

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _codeCtrl = TextEditingController();
    _contactCtrl = TextEditingController();
    _phoneCtrl = TextEditingController();
    _emailCtrl = TextEditingController();
    _addressCtrl = TextEditingController();
    _cityCtrl = TextEditingController();
    _stateCtrl = TextEditingController();
    _zipCtrl = TextEditingController();
    _gstCtrl = TextEditingController();
    _paymentTermsCtrl = TextEditingController(text: '30');
    _openingBalanceCtrl = TextEditingController(text: '0');

    if (widget.supplierId != null) {
      _loadingInitial = true;
      Future.microtask(_loadSupplier);
    }
  }

  Future<void> _loadSupplier() async {
    try {
      SupplierDto? found;
      final res = await ref
          .read(supplierRepositoryProvider)
          .getById(widget.supplierId!);
      if (!mounted) return;
      res.when(
        success: (s) => found = s,
        failure: (f) => _loadError = f.message,
      );
      if (found == null) {
        final list = ref.read(suppliersListProvider).valueOrNull;
        if (list != null) {
          found = list.where((s) => s.id == widget.supplierId).firstOrNull;
          if (found != null) _loadError = null;
        }
      }
      if (!mounted) return;
      if (found != null) {
        final s = found!;
        _nameCtrl.text = s.supplierName;
        _codeCtrl.text = s.supplierCode;
        _contactCtrl.text = s.contactPerson ?? '';
        _phoneCtrl.text = s.phone ?? '';
        _emailCtrl.text = s.email ?? '';
        _addressCtrl.text = s.address ?? '';
        _cityCtrl.text = s.city ?? '';
        _stateCtrl.text = s.state ?? '';
        _zipCtrl.text = s.zipCode ?? '';
        _gstCtrl.text = s.taxNumber ?? '';
        _paymentTermsCtrl.text = s.paymentTermsDays.toString();
        _openingBalanceCtrl.text = s.openingBalance == s.openingBalance.roundToDouble()
            ? s.openingBalance.toInt().toString()
            : s.openingBalance.toString();
        setState(() {
          _isActive = s.isActive;
          _loadingInitial = false;
        });
      } else {
        setState(() {
          _loadingInitial = false;
          _loadError ??= 'Supplier not found.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingInitial = false;
        _loadError = 'Unable to load supplier details.';
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _contactCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _zipCtrl.dispose();
    _gstCtrl.dispose();
    _paymentTermsCtrl.dispose();
    _openingBalanceCtrl.dispose();
    super.dispose();
  }

  String? _optionalNull(TextEditingController ctrl) {
    final v = ctrl.text.trim();
    return v.isEmpty ? null : v;
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(supplierFormControllerProvider);
    final isEditing = widget.supplierId != null;

    return Scaffold(
      appBar: AppTopBar(
        title: isEditing ? 'Edit Supplier' : 'New Supplier',
      ),
      backgroundColor: SemanticColors.background,
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(Spacing.md),
        decoration: const BoxDecoration(
          color: SemanticColors.surface,
          border: Border(top: BorderSide(color: SemanticColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: (formState.isLoading || _loadingInitial)
                  ? null
                  : () async {
                      if (_formKey.currentState?.validate() ?? false) {
                        final dto = SupplierDto(
                          id: widget.supplierId ?? 0,
                          supplierCode: _codeCtrl.text.trim(),
                          supplierName: _nameCtrl.text.trim(),
                          contactPerson: _optionalNull(_contactCtrl),
                          phone: _optionalNull(_phoneCtrl),
                          email: _optionalNull(_emailCtrl),
                          address: _optionalNull(_addressCtrl),
                          city: _optionalNull(_cityCtrl),
                          state: _optionalNull(_stateCtrl),
                          zipCode: _optionalNull(_zipCtrl),
                          taxNumber: _optionalNull(_gstCtrl),
                          paymentTermsDays:
                              int.tryParse(_paymentTermsCtrl.text.trim()) ?? 30,
                          openingBalance:
                              double.tryParse(_openingBalanceCtrl.text.trim()) ??
                                  0.0,
                          isActive: _isActive,
                        );

                        final ok = await ref
                            .read(supplierFormControllerProvider.notifier)
                            .save(dto, isEditing: isEditing);
                        if (ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isEditing
                                  ? 'Supplier updated successfully.'
                                  : 'Supplier saved successfully.'),
                              backgroundColor: SemanticColors.success,
                            ),
                          );
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/partners/suppliers');
                          }
                        } else if (context.mounted) {
                          final err =
                              ref.read(supplierFormControllerProvider).error;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to save supplier: $err'),
                              backgroundColor: SemanticColors.danger,
                            ),
                          );
                        }
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: BrandColors.primary,
                foregroundColor: BrandColors.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.md),
                ),
              ),
              icon: formState.isLoading
                  ? const SizedBox.shrink()
                  : Icon(
                      isEditing
                          ? Icons.check_circle_outline_rounded
                          : Icons.add_business_outlined,
                      size: 20,
                    ),
              label: formState.isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: BrandColors.onPrimary,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      isEditing ? 'UPDATE SUPPLIER' : 'SAVE SUPPLIER',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        letterSpacing: 0.3,
                      ),
                    ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: _loadingInitial
            ? const _SupplierFormShimmer()
            : SingleChildScrollView(
                padding: const EdgeInsets.all(Spacing.md),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isWide = constraints.maxWidth >= 600;
                          Widget pair(Widget first, Widget second) {
                            if (!isWide) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  first,
                                  const SizedBox(height: Spacing.md),
                                  second,
                                ],
                              );
                            }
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
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_loadError != null) ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(Spacing.md),
                                  margin:
                                      const EdgeInsets.only(bottom: Spacing.md),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF2F2),
                                    borderRadius:
                                        BorderRadius.circular(Radii.md),
                                    border: Border.all(
                                        color: const Color(0xFFFCA5A5)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.error_outline,
                                          color: SemanticColors.danger),
                                      const SizedBox(width: Spacing.sm),
                                      Expanded(
                                        child: Text(
                                          _loadError!,
                                          style: const TextStyle(
                                              color: SemanticColors.danger),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          setState(() {
                                            _loadingInitial = true;
                                            _loadError = null;
                                          });
                                          _loadSupplier();
                                        },
                                        child: const Text('Retry'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              _FormSectionCard(
                                icon: Icons.storefront_outlined,
                                title: 'Basic Information',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    TextFormField(
                                      controller: _nameCtrl,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        labelText: 'Supplier Name *',
                                        hintText: 'Green Globe Enterprises',
                                        prefixIcon: Icon(
                                            Icons.business_outlined,
                                            size: 20),
                                      ),
                                      validator: (v) {
                                        final val = v?.trim() ?? '';
                                        if (val.isEmpty) {
                                          return 'Supplier name is required';
                                        }
                                        if (val.length < 2) {
                                          return 'Supplier name must be at least 2 characters';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: Spacing.md),
                                    pair(
                                      TextFormField(
                                        controller: _codeCtrl,
                                        textInputAction: TextInputAction.next,
                                        decoration: const InputDecoration(
                                          labelText: 'Supplier Code *',
                                          hintText: 'SUP-001',
                                          prefixIcon: Icon(
                                              Icons.qr_code_2_outlined,
                                              size: 20),
                                        ),
                                        validator: (v) {
                                          final val = v?.trim() ?? '';
                                          if (val.isEmpty) {
                                            return 'Code is required';
                                          }
                                          if (val.contains(' ')) {
                                            return 'Code cannot contain spaces';
                                          }
                                          return null;
                                        },
                                      ),
                                      TextFormField(
                                        controller: _contactCtrl,
                                        textInputAction: TextInputAction.next,
                                        decoration: const InputDecoration(
                                          labelText: 'Contact Person',
                                          hintText: 'Ramesh Gupta',
                                          prefixIcon: Icon(
                                              Icons.person_outline,
                                              size: 20),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              _FormSectionCard(
                                icon: Icons.contact_phone_outlined,
                                title: 'Contact Details',
                                child: pair(
                                  TextFormField(
                                    controller: _phoneCtrl,
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Phone',
                                      hintText: '9876543210',
                                      prefixIcon: Icon(Icons.phone_outlined,
                                          size: 20),
                                    ),
                                    validator: (v) {
                                      final val = v?.trim() ?? '';
                                      if (val.isEmpty) return null;
                                      final digits =
                                          val.replaceAll(RegExp(r'[^0-9]'), '');
                                      if (digits.length < 7 ||
                                          digits.length > 15) {
                                        return 'Enter a valid phone (7–15 digits)';
                                      }
                                      return null;
                                    },
                                  ),
                                  TextFormField(
                                    controller: _emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Email',
                                      hintText: 'ramesh@greenglobe.com',
                                      prefixIcon: Icon(Icons.email_outlined,
                                          size: 20),
                                    ),
                                    validator: (v) {
                                      final val = v?.trim() ?? '';
                                      if (val.isEmpty) return null;
                                      if (!_emailRegex.hasMatch(val)) {
                                        return 'Enter a valid email address';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              _FormSectionCard(
                                icon: Icons.location_on_outlined,
                                title: 'Address & Tax',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    TextFormField(
                                      controller: _addressCtrl,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        labelText: 'Address',
                                        hintText: '12, Industrial Area',
                                        prefixIcon: Icon(
                                            Icons.home_work_outlined,
                                            size: 20),
                                      ),
                                    ),
                                    const SizedBox(height: Spacing.md),
                                    pair(
                                      TextFormField(
                                        controller: _cityCtrl,
                                        textInputAction: TextInputAction.next,
                                        decoration: const InputDecoration(
                                          labelText: 'City',
                                          hintText: 'Indore',
                                          prefixIcon: Icon(
                                              Icons.location_city_outlined,
                                              size: 20),
                                        ),
                                      ),
                                      TextFormField(
                                        controller: _stateCtrl,
                                        textInputAction: TextInputAction.next,
                                        decoration: const InputDecoration(
                                          labelText: 'State',
                                          hintText: 'MP',
                                          prefixIcon: Icon(Icons.map_outlined,
                                              size: 20),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: Spacing.md),
                                    pair(
                                      TextFormField(
                                        controller: _zipCtrl,
                                        keyboardType: TextInputType.text,
                                        textInputAction: TextInputAction.next,
                                        decoration: const InputDecoration(
                                          labelText: 'Pin / Zip Code',
                                          hintText: '396445',
                                          prefixIcon: Icon(
                                              Icons.markunread_mailbox_outlined,
                                              size: 20),
                                        ),
                                        validator: (v) {
                                          final val = v?.trim() ?? '';
                                          if (val.isEmpty) return null;
                                          if (val.length < 3 ||
                                              val.length > 12) {
                                            return 'Enter a valid pin / zip code';
                                          }
                                          return null;
                                        },
                                      ),
                                      TextFormField(
                                        controller: _gstCtrl,
                                        textCapitalization:
                                            TextCapitalization.characters,
                                        textInputAction: TextInputAction.next,
                                        decoration: const InputDecoration(
                                          labelText: 'GST / Tax ID',
                                          hintText: '23AABFG1403A1Z5',
                                          prefixIcon: Icon(
                                              Icons.receipt_long_outlined,
                                              size: 20),
                                        ),
                                        validator: (v) {
                                          final val = v?.trim() ?? '';
                                          if (val.isEmpty) return null;
                                          if (val.length < 5) {
                                            return 'Enter a valid GST / Tax ID';
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              _FormSectionCard(
                                icon: Icons.account_balance_wallet_outlined,
                                title: 'Commercial Terms',
                                child: pair(
                                  TextFormField(
                                    controller: _paymentTermsCtrl,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Payment Terms (Days)',
                                      hintText: 'e.g. 30',
                                      helperText: 'Credit period before payment is due',
                                      prefixIcon: Icon(Icons.schedule_outlined,
                                          size: 20),
                                      suffixText: 'days',
                                    ),
                                    validator: (v) {
                                      final val = v?.trim() ?? '';
                                      if (val.isEmpty) return null;
                                      final days = int.tryParse(val);
                                      if (days == null ||
                                          days < 0 ||
                                          days > 365) {
                                        return 'Enter days between 0 and 365';
                                      }
                                      return null;
                                    },
                                  ),
                                  TextFormField(
                                    controller: _openingBalanceCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    decoration: const InputDecoration(
                                      labelText: 'Opening Balance (₹)',
                                      hintText: '0.00',
                                      helperText: 'Initial payable balance (optional)',
                                      prefixIcon: Icon(
                                          Icons.currency_rupee_outlined,
                                          size: 20),
                                    ),
                                    validator: (v) {
                                      final val = v?.trim() ?? '';
                                      if (val.isEmpty) return null;
                                      final amt = double.tryParse(val);
                                      if (amt == null) {
                                        return 'Enter a valid amount';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ),
                              if (isEditing) ...[
                                const SizedBox(height: Spacing.md),
                                Material(
                                  color: SemanticColors.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: const BorderSide(
                                        color: SemanticColors.border),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: SwitchListTile(
                                    title: const Text(
                                      'Active Status',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                        color: SemanticColors.text,
                                      ),
                                    ),
                                    subtitle: const Text(
                                      'Inactive suppliers are hidden from new purchase orders',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: SemanticColors.textMuted,
                                      ),
                                    ),
                                    value: _isActive,
                                    activeThumbColor: BrandColors.primary,
                                    onChanged: (v) =>
                                        setState(() => _isActive = v),
                                  ),
                                ),
                              ],
                              const SizedBox(height: Spacing.lg),
                            ],
                          );
                        },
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
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SemanticColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: BrandColors.primary),
              const SizedBox(width: 8),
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
          child,
        ],
      ),
    );
  }
}

class _SupplierFormShimmer extends StatelessWidget {
  const _SupplierFormShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: const [
        _FormCardShimmer(fieldCount: 3),
        SizedBox(height: Spacing.md),
        _FormCardShimmer(fieldCount: 2),
        SizedBox(height: Spacing.md),
        _FormCardShimmer(fieldCount: 3),
      ],
    );
  }
}

class _FormCardShimmer extends StatelessWidget {
  const _FormCardShimmer({required this.fieldCount});

  final int fieldCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SemanticColors.border),
      ),
      child: AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 140,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: Spacing.md),
            ...List.generate(
              fieldCount,
              (_) => Container(
                height: 48,
                margin: const EdgeInsets.only(bottom: Spacing.sm),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(Radii.md),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
