import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/customer_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CustomerFormScreen extends ConsumerStatefulWidget {
  const CustomerFormScreen({super.key, this.customerId});

  final int? customerId;

  @override
  ConsumerState<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends ConsumerState<CustomerFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _zipCtrl = TextEditingController();
  final _taxCtrl = TextEditingController();
  final _creditLimitCtrl = TextEditingController();
  final _openingBalanceCtrl = TextEditingController();

  bool _isActive = true;
  bool _loadingInitial = false;
  String? _loadError;

  bool get _isEditing => widget.customerId != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _loadingInitial = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadCustomer();
      });
    } else {
      _creditLimitCtrl.text = '0';
      _openingBalanceCtrl.text = '0';
    }
  }

  Future<void> _loadCustomer() async {
    final customerId = widget.customerId;
    if (customerId == null) return;

    setState(() {
      _loadingInitial = true;
      _loadError = null;
    });

    final repo = ref.read(customerRepositoryProvider);
    final result = await repo.getById(customerId);
    if (!mounted) return;

    result.when(
      success: (customer) => _populateControllers(customer),
      failure: (failure) {
        final cachedList = ref.read(customersListProvider).valueOrNull;
        CustomerDto? fallback;
        if (cachedList != null) {
          for (final item in cachedList) {
            if (item.id == customerId) {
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

  void _populateControllers(CustomerDto customer) {
    _nameCtrl.text = customer.customerName;
    _codeCtrl.text = customer.customerCode;
    _companyCtrl.text = customer.companyName ?? '';
    _contactCtrl.text = customer.contactPerson ?? '';
    _phoneCtrl.text = customer.phone ?? '';
    _emailCtrl.text = customer.email ?? '';
    _addressCtrl.text = customer.address ?? '';
    _cityCtrl.text = customer.city ?? '';
    _stateCtrl.text = customer.state ?? '';
    _zipCtrl.text = customer.zipCode ?? '';
    _taxCtrl.text = customer.taxNumber ?? '';
    _creditLimitCtrl.text = _formatNumber(customer.creditLimit);
    _openingBalanceCtrl.text = _formatNumber(customer.openingBalance);
    setState(() {
      _isActive = customer.isActive;
      _loadingInitial = false;
      _loadError = null;
    });
  }

  String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _companyCtrl.dispose();
    _contactCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _zipCtrl.dispose();
    _taxCtrl.dispose();
    _creditLimitCtrl.dispose();
    _openingBalanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final creditLimit =
        double.tryParse(_creditLimitCtrl.text.trim()) ?? 0.0;
    final openingBalance =
        double.tryParse(_openingBalanceCtrl.text.trim()) ?? 0.0;

    final dto = CustomerDto(
      id: widget.customerId ?? 0,
      customerCode: _codeCtrl.text.trim(),
      customerName: _nameCtrl.text.trim(),
      companyName: _companyCtrl.text.trim(),
      contactPerson: _contactCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      state: _stateCtrl.text.trim(),
      zipCode: _zipCtrl.text.trim(),
      taxNumber: _taxCtrl.text.trim(),
      creditLimit: creditLimit,
      openingBalance: openingBalance,
      isActive: _isActive,
    );

    final ok = await ref
        .read(customerFormControllerProvider.notifier)
        .save(dto, isEditing: _isEditing);
    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Customer updated successfully'
                : 'Customer created successfully',
          ),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/partners/customers');
      }
      return;
    }

    final errorState = ref.read(customerFormControllerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Failed to save customer: ${errorState.error ?? "Unknown error"}',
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
    final formState = ref.watch(customerFormControllerProvider);
    final isSubmitting = formState.isLoading;

    return Scaffold(
      appBar: AppTopBar(
        title: _isEditing ? 'Edit Customer' : 'New Customer',
        subtitle: _isEditing
            ? 'Update customer master record'
            : 'Register a new buyer or distributor',
      ),
      backgroundColor: SemanticColors.background,
      body: _loadingInitial
          ? const _CustomerFormShimmer()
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
                          'Unable to load customer',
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
                          onPressed: _loadCustomer,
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
                            title: 'Identity & Company',
                            icon: Icons.badge_outlined,
                            children: [
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: TextFormField(
                                  controller: _nameCtrl,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Customer Name *',
                                    hint: 'e.g. Green Horizon Retail',
                                    prefixIcon: Icons.person_outline,
                                  ),
                                  validator: (v) => (v == null || v.trim().isEmpty)
                                      ? 'Customer name is required'
                                      : null,
                                ),
                                second: TextFormField(
                                  controller: _codeCtrl,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Customer Code *',
                                    hint: 'e.g. CUST-101',
                                    prefixIcon: Icons.qr_code_2_outlined,
                                  ),
                                  validator: (v) => (v == null || v.trim().isEmpty)
                                      ? 'Customer code is required'
                                      : null,
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              TextFormField(
                                controller: _companyCtrl,
                                textInputAction: TextInputAction.next,
                                decoration: _fieldDecoration(
                                  label: 'Company Name',
                                  hint: 'Registered legal or trade name',
                                  prefixIcon: Icons.business_outlined,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: Spacing.md),
                          _FormSectionCard(
                            title: 'Contact Information',
                            icon: Icons.contact_phone_outlined,
                            children: [
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: TextFormField(
                                  controller: _contactCtrl,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Contact Person',
                                    hint: 'Primary point of contact',
                                    prefixIcon: Icons.perm_identity_outlined,
                                  ),
                                ),
                                second: TextFormField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Phone Number',
                                    hint: 'e.g. +91 98765 43210',
                                    prefixIcon: Icons.phone_outlined,
                                  ),
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              TextFormField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: _fieldDecoration(
                                  label: 'Email Address',
                                  hint: 'billing@customer.com',
                                  prefixIcon: Icons.email_outlined,
                                ),
                                validator: (v) {
                                  final trimmed = v?.trim() ?? '';
                                  if (trimmed.isEmpty) return null;
                                  final valid = RegExp(
                                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                  ).hasMatch(trimmed);
                                  return valid
                                      ? null
                                      : 'Enter a valid email address';
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: Spacing.md),
                          _FormSectionCard(
                            title: 'Address & Tax',
                            icon: Icons.location_on_outlined,
                            children: [
                              TextFormField(
                                controller: _addressCtrl,
                                maxLines: 2,
                                textInputAction: TextInputAction.next,
                                decoration: _fieldDecoration(
                                  label: 'Street Address',
                                  hint: 'Building, street, industrial area',
                                  prefixIcon: Icons.home_work_outlined,
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: TextFormField(
                                  controller: _cityCtrl,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'City',
                                    hint: 'e.g. Surat',
                                    prefixIcon: Icons.location_city_outlined,
                                  ),
                                ),
                                second: TextFormField(
                                  controller: _stateCtrl,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'State',
                                    hint: 'e.g. Gujarat',
                                    prefixIcon: Icons.map_outlined,
                                  ),
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: TextFormField(
                                  controller: _zipCtrl,
                                  keyboardType: TextInputType.text,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'ZIP / PIN Code',
                                    hint: 'e.g. 395007',
                                    prefixIcon: Icons.markunread_mailbox_outlined,
                                  ),
                                ),
                                second: TextFormField(
                                  controller: _taxCtrl,
                                  textCapitalization: TextCapitalization.characters,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'GST / Tax Number',
                                    hint: 'e.g. 24AABCU9603R1ZM',
                                    prefixIcon: Icons.receipt_long_outlined,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: Spacing.md),
                          _FormSectionCard(
                            title: 'Commercial Terms',
                            icon: Icons.account_balance_outlined,
                            children: [
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: TextFormField(
                                  controller: _creditLimitCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Credit Limit',
                                    hint: '0 for no credit limit',
                                    prefixIcon: Icons.credit_score_outlined,
                                  ),
                                  validator: (v) {
                                    final trimmed = v?.trim() ?? '';
                                    if (trimmed.isEmpty) return null;
                                    final parsed = double.tryParse(trimmed);
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter a valid non-negative amount';
                                    }
                                    return null;
                                  },
                                ),
                                second: TextFormField(
                                  controller: _openingBalanceCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                                  textInputAction: TextInputAction.done,
                                  decoration: _fieldDecoration(
                                    label: 'Opening Balance',
                                    hint: '0 if starting fresh',
                                    prefixIcon: Icons.account_balance_wallet_outlined,
                                  ),
                                  validator: (v) {
                                    final trimmed = v?.trim() ?? '';
                                    if (trimmed.isEmpty) return null;
                                    if (double.tryParse(trimmed) == null) {
                                      return 'Enter a valid numeric balance';
                                    }
                                    return null;
                                  },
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
                                  'Active Customer',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: SemanticColors.text,
                                  ),
                                ),
                                subtitle: const Text(
                                  'Inactive customers are hidden from new sales orders',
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
                              ? 'Update Customer'
                              : 'Save Customer',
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
                  maxLines: 2,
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

class _CustomerFormShimmer extends StatelessWidget {
  const _CustomerFormShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(Spacing.md),
      itemCount: 4,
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
            const ShimmerBox(width: double.infinity, height: 48),
            const SizedBox(height: Spacing.md),
            ShimmerBox(
              width: index.isEven ? double.infinity : 220,
              height: 48,
            ),
          ],
        ),
      ),
    );
  }
}
