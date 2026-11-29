import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/partners/application/controllers/partner_controllers.dart';
import 'package:durvaeco/features/partners/application/providers/partner_providers.dart';
import 'package:durvaeco/features/partners/data/models/payment_method_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PaymentMethodFormScreen extends ConsumerStatefulWidget {
  const PaymentMethodFormScreen({
    super.key,
    this.methodId,
    this.initialMethod,
  });

  final int? methodId;
  final PaymentMethodDto? initialMethod;

  @override
  ConsumerState<PaymentMethodFormScreen> createState() =>
      _PaymentMethodFormScreenState();
}

class _PaymentMethodFormScreenState
    extends ConsumerState<PaymentMethodFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;

  bool _isActive = true;
  bool _loadingInitial = false;
  String? _loadError;

  bool get _isEditing => widget.methodId != null && widget.methodId! > 0;

  @override
  void initState() {
    super.initState();
    final m = widget.initialMethod;
    _nameCtrl = TextEditingController(text: m?.methodName ?? '');
    _descCtrl = TextEditingController(text: m?.description ?? '');
    _isActive = m?.isActive ?? true;

    if (_isEditing && m == null) {
      _loadingInitial = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadMethod();
      });
    }
  }

  Future<void> _loadMethod() async {
    final methodId = widget.methodId;
    if (methodId == null) return;

    setState(() {
      _loadingInitial = true;
      _loadError = null;
    });

    final repo = ref.read(paymentMethodRepositoryProvider);
    final result = await repo.getById(methodId);
    if (!mounted) return;

    result.when(
      success: (method) => _populateControllers(method),
      failure: (failure) {
        final cachedList = ref.read(paymentMethodsListProvider).valueOrNull;
        PaymentMethodDto? fallback;
        if (cachedList != null) {
          for (final item in cachedList) {
            if (item.id == methodId) {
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

  void _populateControllers(PaymentMethodDto m) {
    _nameCtrl.text = m.methodName;
    _descCtrl.text = m.description ?? '';
    setState(() {
      _isActive = m.isActive;
      _loadingInitial = false;
      _loadError = null;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final dto = PaymentMethodDto(
      id: widget.methodId ?? 0,
      methodName: _nameCtrl.text.trim(),
      description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      isActive: _isActive,
    );

    final ok = await ref
        .read(paymentMethodFormControllerProvider.notifier)
        .save(dto, isEditing: _isEditing);
    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Payment method updated successfully'
                : 'Payment method added successfully',
          ),
          backgroundColor: SemanticColors.success,
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/partners/payment-methods');
      }
      return;
    }

    final errorState = ref.read(paymentMethodFormControllerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Failed to save payment method: ${errorState.error ?? "Unknown error"}',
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

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(paymentMethodFormControllerProvider);
    final isSubmitting = formState.isLoading;

    return Scaffold(
      appBar: AppTopBar(
        title: _isEditing ? 'Edit Payment Method' : 'New Payment Method',
        subtitle: _isEditing
            ? 'Update payment mode configuration'
            : 'Configure a payment mode for receipts & payouts',
      ),
      backgroundColor: SemanticColors.background,
      body: _loadingInitial
          ? const _PaymentMethodFormShimmer()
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
                          'Unable to load payment method',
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
                          onPressed: _loadMethod,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : Form(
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
                        title: 'Payment Method Details',
                        icon: Icons.payments_outlined,
                        children: [
                          TextFormField(
                            controller: _nameCtrl,
                            textInputAction: TextInputAction.done,
                            decoration: _fieldDecoration(
                              label: 'Method Name *',
                              hint: 'e.g. Bank Transfer, UPI, Cash, Cheque',
                              prefixIcon: Icons.label_outline,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Payment method name is required'
                                : null,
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
                              'Active Payment Method',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: SemanticColors.text,
                              ),
                            ),
                            subtitle: const Text(
                              'Inactive methods are hidden from payment & receipt forms',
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
                              ? 'Update Payment Method'
                              : 'Save Payment Method',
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

class _PaymentMethodFormShimmer extends StatelessWidget {
  const _PaymentMethodFormShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(Spacing.md),
          decoration: BoxDecoration(
            color: SemanticColors.surface,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: SemanticColors.border),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: 160, height: 16),
              SizedBox(height: Spacing.md),
              ShimmerBox(width: double.infinity, height: 48),
              SizedBox(height: Spacing.md),
              ShimmerBox(width: double.infinity, height: 80),
            ],
          ),
        ),
      ],
    );
  }
}
