import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/transporter_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class TransporterFormScreen extends ConsumerStatefulWidget {
  const TransporterFormScreen({super.key, this.transporterId});

  final int? transporterId;

  @override
  ConsumerState<TransporterFormScreen> createState() =>
      _TransporterFormScreenState();
}

class _TransporterFormScreenState extends ConsumerState<TransporterFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _gstCtrl = TextEditingController();

  bool _isActive = true;
  bool _loadingInitial = false;
  String? _loadError;

  bool get _isEditing => widget.transporterId != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _loadingInitial = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadTransporter();
      });
    }
  }

  Future<void> _loadTransporter() async {
    final transporterId = widget.transporterId;
    if (transporterId == null) return;

    setState(() {
      _loadingInitial = true;
      _loadError = null;
    });

    final repo = ref.read(transporterRepositoryProvider);
    final result = await repo.getById(transporterId);
    if (!mounted) return;

    result.when(
      success: (transporter) => _populateControllers(transporter),
      failure: (failure) {
        final cachedList = ref.read(transportersListProvider).valueOrNull;
        TransporterDto? fallback;
        if (cachedList != null) {
          for (final item in cachedList) {
            if (item.id == transporterId) {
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

  void _populateControllers(TransporterDto t) {
    _nameCtrl.text = t.transporterName;
    _codeCtrl.text = t.transporterCode;
    _contactCtrl.text = t.contactPerson ?? '';
    _phoneCtrl.text = t.phone ?? '';
    _emailCtrl.text = t.email ?? '';
    _addressCtrl.text = t.address ?? '';
    _gstCtrl.text = t.gstNumber ?? '';
    setState(() {
      _isActive = t.isActive;
      _loadingInitial = false;
      _loadError = null;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _contactCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _gstCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final dto = TransporterDto(
      id: widget.transporterId ?? 0,
      transporterCode: _codeCtrl.text.trim(),
      transporterName: _nameCtrl.text.trim(),
      contactPerson:
          _contactCtrl.text.trim().isEmpty ? null : _contactCtrl.text.trim(),
      phone: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
      address:
          _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
      gstNumber: _gstCtrl.text.trim().isEmpty ? null : _gstCtrl.text.trim(),
      isActive: _isActive,
    );

    final ok = await ref
        .read(transporterFormControllerProvider.notifier)
        .save(dto, isEditing: _isEditing);
    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Transporter updated successfully'
                : 'Transporter saved successfully',
          ),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/partners/transporters');
      }
      return;
    }

    final errorState = ref.read(transporterFormControllerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Failed to save transporter: ${errorState.error ?? "Unknown error"}',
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
    final formState = ref.watch(transporterFormControllerProvider);
    final isSubmitting = formState.isLoading;

    return Scaffold(
      appBar: AppTopBar(
        title: _isEditing ? 'Edit Transporter' : 'New Transporter',
        subtitle: _isEditing
            ? 'Update logistics partner details'
            : 'Register a transport vendor for fleet dispatch',
      ),
      backgroundColor: SemanticColors.background,
      body: _loadingInitial
          ? const _TransporterFormShimmer()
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
                          'Unable to load transporter',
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
                          onPressed: _loadTransporter,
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
                            title: 'Identity',
                            icon: Icons.badge_outlined,
                            children: [
                              _responsivePair(
                                maxWidth: maxWidth,
                                first: TextFormField(
                                  controller: _nameCtrl,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Transporter Name *',
                                    hint: 'e.g. Purohit Roadways',
                                    prefixIcon: Icons.local_shipping_outlined,
                                  ),
                                  validator: (v) => (v == null || v.trim().isEmpty)
                                      ? 'Transporter name is required'
                                      : null,
                                ),
                                second: TextFormField(
                                  controller: _codeCtrl,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Transporter Code *',
                                    hint: 'e.g. TR-001',
                                    prefixIcon: Icons.qr_code_2_outlined,
                                  ),
                                  validator: (v) => (v == null || v.trim().isEmpty)
                                      ? 'Transporter code is required'
                                      : null,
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
                                    hint: 'Primary coordinator',
                                    prefixIcon: Icons.person_outline,
                                  ),
                                ),
                                second: TextFormField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    label: 'Phone Number',
                                    hint: 'e.g. +91 98222 11222',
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
                                  hint: 'dispatch@transporter.com',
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
                            title: 'Hub Address',
                            icon: Icons.location_on_outlined,
                            children: [
                              TextFormField(
                                controller: _addressCtrl,
                                maxLines: 2,
                                textInputAction: TextInputAction.done,
                                decoration: _fieldDecoration(
                                  label: 'Hub / Office Address',
                                  hint: 'Transport hub, highway, city',
                                  prefixIcon: Icons.home_work_outlined,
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
                                  'Active Transporter',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: SemanticColors.text,
                                  ),
                                ),
                                subtitle: const Text(
                                  'Inactive transporters are hidden from dispatch selection',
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
                              ? 'Update Transporter'
                              : 'Save Transporter',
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

class _TransporterFormShimmer extends StatelessWidget {
  const _TransporterFormShimmer();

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
