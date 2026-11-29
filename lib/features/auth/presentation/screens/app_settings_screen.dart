import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/features/auth/application/auth_providers.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppSettingsScreen extends ConsumerStatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  ConsumerState<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends ConsumerState<AppSettingsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isLoading = true;
  bool _isDeleting = false;
  String? _errorMessage;

  List<Map<String, dynamic>> _appSettings = [];
  List<Map<String, dynamic>> _companySettings = [];
  List<Map<String, dynamic>> _roles = [];

  static const _inputTextStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: SemanticColors.text,
  );

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAllSettings();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  int _readId(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v is int) return v;
      if (v != null) {
        final parsed = int.tryParse(v.toString());
        if (parsed != null) return parsed;
      }
    }
    return 0;
  }

  String _readStr(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return '';
  }

  Future<void> _loadAllSettings() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final repo = ref.read(settingsRepositoryProvider);
    final results = await Future.wait([
      repo.getAppSettings(includeInactive: true),
      repo.getCompanySettings(includeInactive: true),
      repo.getRoles(includeInactive: false),
    ]);

    if (!mounted) return;
    final appRes = results[0];
    final compRes = results[1];
    final roleRes = results[2];

    String? err;
    if (appRes is Err<List<Map<String, dynamic>>>) {
      err = appRes.failure.message;
    } else if (compRes is Err<List<Map<String, dynamic>>> &&
        appRes is! Success) {
      err = compRes.failure.message;
    }

    setState(() {
      _isLoading = false;
      _errorMessage = err;
      if (appRes is Success<List<Map<String, dynamic>>>) {
        _appSettings = appRes.value;
      }
      if (compRes is Success<List<Map<String, dynamic>>>) {
        _companySettings = compRes.value;
      }
      if (roleRes is Success<List<Map<String, dynamic>>>) {
        _roles = roleRes.value;
      }
    });
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    String? errorText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      errorText: errorText,
      labelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: SemanticColors.textMuted,
      ),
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

  void _onAddForCurrentTab() {
    switch (_tabController.index) {
      case 0:
        _openAppSettingSheet();
      case 1:
        _openCompanySheet();
      case 2:
        _openRoleSheet();
    }
  }

  Future<void> _openAppSettingSheet([Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final settingId = isEdit
        ? _readId(item, ['settingId', 'SettingId', 'id', 'Id'])
        : 0;
    final keyCtrl = TextEditingController(
      text: isEdit
          ? _readStr(item, ['settingKey', 'SettingKey', 'key', 'Key'])
          : '',
    );
    final valCtrl = TextEditingController(
      text: isEdit
          ? _readStr(item, ['settingValue', 'SettingValue', 'value', 'Value'])
          : '',
    );

    String? keyError;
    String? valError;
    String? errorMsg;
    var isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SemanticColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.lg)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.sm,
                Spacing.md,
                Spacing.md + bottomInset,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SheetHandle(),
                  Text(
                    isEdit ? 'Edit App Setting' : 'New App Setting',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: SemanticColors.text,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  if (errorMsg != null) _ErrorBanner(message: errorMsg!),
                  TextField(
                    controller: keyCtrl,
                    readOnly: isEdit,
                    autofocus: !isEdit,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Setting Key *',
                      hint: 'e.g. DefaultTaxRate',
                      errorText: keyError,
                    ),
                    onChanged: (_) {
                      if (keyError != null) {
                        setSheetState(() => keyError = null);
                      }
                    },
                  ),
                  const SizedBox(height: Spacing.md),
                  TextField(
                    controller: valCtrl,
                    autofocus: isEdit,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Setting Value *',
                      hint: 'e.g. 18',
                      errorText: valError,
                    ),
                    onChanged: (_) {
                      if (valError != null) {
                        setSheetState(() => valError = null);
                      }
                    },
                  ),
                  const SizedBox(height: Spacing.lg),
                  _SheetActions(
                    isSaving: isSaving,
                    submitLabel: isEdit ? 'Update Setting' : 'Save Setting',
                    onCancel: () => Navigator.of(sheetCtx).pop(),
                    onSubmit: () async {
                      final k = keyCtrl.text.trim();
                      final v = valCtrl.text.trim();
                      if (k.isEmpty || v.isEmpty) {
                        setSheetState(() {
                          keyError = k.isEmpty ? 'Setting key is required' : null;
                          valError =
                              v.isEmpty ? 'Setting value is required' : null;
                        });
                        return;
                      }
                      setSheetState(() {
                        isSaving = true;
                        errorMsg = null;
                      });
                      final repo = ref.read(settingsRepositoryProvider);
                      final payload = {'settingKey': k, 'settingValue': v};
                      final res = isEdit
                          ? await repo.updateAppSetting(settingId, payload)
                          : await repo.createAppSetting(payload);
                      if (res.isSuccess && sheetCtx.mounted) {
                        Navigator.of(sheetCtx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isEdit ? 'Setting updated' : 'Setting created',
                              ),
                              backgroundColor: SemanticColors.success,
                            ),
                          );
                          await _loadAllSettings();
                        }
                      } else if (sheetCtx.mounted) {
                        setSheetState(() {
                          isSaving = false;
                          errorMsg = res.failureOrNull?.message ??
                              'Failed to save setting';
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openCompanySheet([Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final compId = isEdit
        ? _readId(item, ['companyId', 'CompanyId', 'id', 'Id'])
        : 0;

    final nameCtrl = TextEditingController(
      text: isEdit
          ? _readStr(item, ['companyName', 'CompanyName', 'name'])
          : '',
    );
    final taxCtrl = TextEditingController(
      text: isEdit ? _readStr(item, ['taxNumber', 'TaxNumber', 'gstin']) : '',
    );
    final currencyCtrl = TextEditingController(
      text: isEdit
          ? _readStr(item, ['currencyCode', 'CurrencyCode'])
          : 'INR',
    );
    final phoneCtrl = TextEditingController(
      text: isEdit ? _readStr(item, ['phone', 'Phone']) : '',
    );
    final emailCtrl = TextEditingController(
      text: isEdit ? _readStr(item, ['email', 'Email']) : '',
    );
    final addressCtrl = TextEditingController(
      text: isEdit ? _readStr(item, ['address', 'Address']) : '',
    );

    String? nameError;
    String? errorMsg;
    var isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SemanticColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.lg)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.sm,
                Spacing.md,
                Spacing.md + bottomInset,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SheetHandle(),
                  Text(
                    isEdit ? 'Edit Company Profile' : 'Add Company Profile',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: SemanticColors.text,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  if (errorMsg != null) _ErrorBanner(message: errorMsg!),
                  TextField(
                    controller: nameCtrl,
                    autofocus: !isEdit,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Company Legal Name *',
                      hint: 'e.g. Durva Eco Ware',
                      errorText: nameError,
                    ),
                    onChanged: (_) {
                      if (nameError != null) {
                        setSheetState(() => nameError = null);
                      }
                    },
                  ),
                  const SizedBox(height: Spacing.md),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: taxCtrl,
                          style: _inputTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Tax / GSTIN Number',
                            hint: 'e.g. 27AABCD1234E1Z5',
                          ),
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      Expanded(
                        child: TextField(
                          controller: currencyCtrl,
                          style: _inputTextStyle,
                          decoration: _fieldDecoration(
                            label: 'Currency',
                            hint: 'INR',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Spacing.md),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Phone',
                      hint: 'Optional contact number',
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Email',
                      hint: 'Optional billing email',
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  TextField(
                    controller: addressCtrl,
                    maxLines: 2,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Registered Address',
                      hint: 'Optional plant / office address',
                    ),
                  ),
                  const SizedBox(height: Spacing.lg),
                  _SheetActions(
                    isSaving: isSaving,
                    submitLabel: isEdit ? 'Update Profile' : 'Save Profile',
                    onCancel: () => Navigator.of(sheetCtx).pop(),
                    onSubmit: () async {
                      final cname = nameCtrl.text.trim();
                      if (cname.isEmpty) {
                        setSheetState(
                          () => nameError = 'Company name is required',
                        );
                        return;
                      }
                      setSheetState(() {
                        isSaving = true;
                        errorMsg = null;
                      });
                      final repo = ref.read(settingsRepositoryProvider);
                      final payload = <String, dynamic>{
                        'companyName': cname,
                        if (taxCtrl.text.trim().isNotEmpty)
                          'taxNumber': taxCtrl.text.trim(),
                        if (currencyCtrl.text.trim().isNotEmpty)
                          'currencyCode': currencyCtrl.text.trim().toUpperCase(),
                        if (phoneCtrl.text.trim().isNotEmpty)
                          'phone': phoneCtrl.text.trim(),
                        if (emailCtrl.text.trim().isNotEmpty)
                          'email': emailCtrl.text.trim(),
                        if (addressCtrl.text.trim().isNotEmpty)
                          'address': addressCtrl.text.trim(),
                      };
                      final res = isEdit
                          ? await repo.updateCompanySetting(compId, payload)
                          : await repo.createCompanySetting(payload);
                      if (res.isSuccess && sheetCtx.mounted) {
                        Navigator.of(sheetCtx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isEdit
                                    ? 'Company profile updated'
                                    : 'Company profile added',
                              ),
                              backgroundColor: SemanticColors.success,
                            ),
                          );
                          await _loadAllSettings();
                        }
                      } else if (sheetCtx.mounted) {
                        setSheetState(() {
                          isSaving = false;
                          errorMsg = res.failureOrNull?.message ??
                              'Failed to save company profile';
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openRoleSheet([Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final roleId =
        isEdit ? _readId(item, ['roleId', 'RoleId', 'id', 'Id']) : 0;

    final nameCtrl = TextEditingController(
      text: isEdit
          ? _readStr(item, ['roleName', 'RoleName', 'name', 'Name'])
          : '',
    );
    final descCtrl = TextEditingController(
      text: isEdit ? _readStr(item, ['description', 'Description']) : '',
    );

    String? nameError;
    String? errorMsg;
    var isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SemanticColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.lg)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.sm,
                Spacing.md,
                Spacing.md + bottomInset,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SheetHandle(),
                  Text(
                    isEdit ? 'Edit Security Role' : 'Create Security Role',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: SemanticColors.text,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  if (errorMsg != null) _ErrorBanner(message: errorMsg!),
                  TextField(
                    controller: nameCtrl,
                    autofocus: !isEdit,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Role Name *',
                      hint: 'e.g. Quality Auditor',
                      errorText: nameError,
                    ),
                    onChanged: (_) {
                      if (nameError != null) {
                        setSheetState(() => nameError = null);
                      }
                    },
                  ),
                  const SizedBox(height: Spacing.md),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Description & Scope',
                      hint: 'Optional summary of permissions',
                    ),
                  ),
                  const SizedBox(height: Spacing.lg),
                  _SheetActions(
                    isSaving: isSaving,
                    submitLabel: isEdit ? 'Update Role' : 'Save Role',
                    onCancel: () => Navigator.of(sheetCtx).pop(),
                    onSubmit: () async {
                      final rName = nameCtrl.text.trim();
                      if (rName.isEmpty) {
                        setSheetState(
                          () => nameError = 'Role name is required',
                        );
                        return;
                      }
                      setSheetState(() {
                        isSaving = true;
                        errorMsg = null;
                      });
                      final repo = ref.read(settingsRepositoryProvider);
                      final payload = <String, dynamic>{
                        'roleName': rName,
                        if (descCtrl.text.trim().isNotEmpty)
                          'description': descCtrl.text.trim(),
                        if (isEdit) 'isActive': true,
                      };
                      final res = isEdit
                          ? await repo.updateRole(roleId, payload)
                          : await repo.createRole(payload);
                      if (res.isSuccess && sheetCtx.mounted) {
                        Navigator.of(sheetCtx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                                  Text(isEdit ? 'Role updated' : 'Role created'),
                              backgroundColor: SemanticColors.success,
                            ),
                          );
                          await _loadAllSettings();
                        }
                      } else if (sheetCtx.mounted) {
                        setSheetState(() {
                          isSaving = false;
                          errorMsg =
                              res.failureOrNull?.message ?? 'Failed to save role';
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete({
    required String title,
    required String message,
    required Future<Result<bool>> Function() action,
    required String successText,
  }) async {
    if (_isDeleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SemanticColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    final res = await action();
    if (!mounted) return;
    setState(() => _isDeleting = false);

    res.when(
      success: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(successText),
            backgroundColor: SemanticColors.success,
          ),
        );
        _loadAllSettings();
      },
      failure: (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err.message),
            backgroundColor: SemanticColors.danger,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        title: 'System & App Settings',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Add Item',
            onPressed: _onAddForCurrentTab,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'App Config'),
            Tab(text: 'Company Profile'),
            Tab(text: 'RBAC Roles'),
          ],
        ),
      ),
      backgroundColor: SemanticColors.background,
      body: Column(
        children: [
          if (_isDeleting)
            const LinearProgressIndicator(
              minHeight: 2,
              color: BrandColors.primary,
            ),
          Expanded(
            child: _isLoading
                ? const ShimmerList(itemCount: 5, cardHeight: 76)
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(Spacing.lg),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.cloud_off_outlined,
                                size: 42,
                                color: SemanticColors.textMuted,
                              ),
                              const SizedBox(height: Spacing.sm),
                              const Text(
                                'Unable to load settings',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: SemanticColors.text,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: SemanticColors.textMuted,
                                ),
                              ),
                              const SizedBox(height: Spacing.md),
                              OutlinedButton.icon(
                                onPressed: _loadAllSettings,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildAppSettingsTab(),
                          _buildCompanySettingsTab(),
                          _buildRolesTab(),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyTab({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required VoidCallback onAdd,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.55,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 44, color: SemanticColors.textMuted),
                  const SizedBox(height: Spacing.sm),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: SemanticColors.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: SemanticColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: BrandColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onAdd,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(buttonLabel),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGestureRow({
    required Key key,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    String? trailingBadge,
    required Future<void> Function() onEdit,
    required Future<void> Function() onDelete,
  }) {
    return Dismissible(
      key: key,
      direction:
          _isDeleting ? DismissDirection.none : DismissDirection.horizontal,
      background: Container(
        decoration: BoxDecoration(
          color: BrandColors.primary,
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.edit_outlined, color: Colors.white, size: 20),
            SizedBox(width: 6),
            Text(
              'Edit',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        decoration: BoxDecoration(
          color: SemanticColors.danger,
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Delete',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
            SizedBox(width: 6),
            Icon(Icons.delete_outline, color: Colors.white, size: 20),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await onEdit();
          return false;
        }
        if (direction == DismissDirection.endToStart) {
          await onDelete();
          return false;
        }
        return false;
      },
      child: Container(
        decoration: BoxDecoration(
          color: SemanticColors.surface,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: SemanticColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.md),
          onTap: _isDeleting ? null : onEdit,
          onLongPress: _isDeleting ? null : onDelete,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                  child: Icon(icon, size: 20, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14.5,
                                color: SemanticColors.text,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (trailingBadge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: iconColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(Radii.sm),
                              ),
                              child: Text(
                                trailingBadge,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: iconColor,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: SemanticColors.textMuted,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppSettingsTab() {
    return RefreshIndicator(
      color: BrandColors.primary,
      onRefresh: _loadAllSettings,
      child: _appSettings.isEmpty
          ? _buildEmptyTab(
              icon: Icons.tune_outlined,
              title: 'No application settings yet',
              subtitle:
                  'Configure global parameters like currency, stock rules, and alerts.',
              buttonLabel: 'Add Setting',
              onAdd: () => _openAppSettingSheet(),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(Spacing.md),
              itemCount: _appSettings.length,
              separatorBuilder: (_, __) => const SizedBox(height: Spacing.sm),
              itemBuilder: (context, index) {
                final s = _appSettings[index];
                final sId =
                    _readId(s, ['settingId', 'SettingId', 'id', 'Id']);
                final k = _readStr(
                  s,
                  ['settingKey', 'SettingKey', 'key', 'Key'],
                );
                final v = _readStr(
                  s,
                  ['settingValue', 'SettingValue', 'value', 'Value'],
                );

                return _buildGestureRow(
                  key: ValueKey('app_setting_${sId}_$index'),
                  icon: Icons.tune_outlined,
                  iconColor: BrandColors.primary,
                  title: k,
                  subtitle: 'Value: $v',
                  onEdit: () => _openAppSettingSheet(s),
                  onDelete: () => _confirmDelete(
                    title: 'Delete App Setting?',
                    message: 'Setting "$k" will be permanently deleted.',
                    action: () => ref
                        .read(settingsRepositoryProvider)
                        .deleteAppSetting(sId),
                    successText: 'Setting deleted',
                  ),
                );
              },
            ),
    );
  }

  Widget _buildCompanySettingsTab() {
    return RefreshIndicator(
      color: BrandColors.primary,
      onRefresh: _loadAllSettings,
      child: _companySettings.isEmpty
          ? _buildEmptyTab(
              icon: Icons.business_outlined,
              title: 'No company profile yet',
              subtitle:
                  'Add your legal business name, tax number, currency, and address.',
              buttonLabel: 'Add Company Profile',
              onAdd: () => _openCompanySheet(),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(Spacing.md),
              itemCount: _companySettings.length,
              separatorBuilder: (_, __) => const SizedBox(height: Spacing.sm),
              itemBuilder: (context, index) {
                final c = _companySettings[index];
                final compId =
                    _readId(c, ['companyId', 'CompanyId', 'id', 'Id']);
                final name = _readStr(
                  c,
                  ['companyName', 'CompanyName', 'name'],
                );
                final tax = _readStr(c, ['taxNumber', 'TaxNumber', 'gstin']);
                final currency =
                    _readStr(c, ['currencyCode', 'CurrencyCode']);
                final address = _readStr(c, ['address', 'Address']);

                final details = <String>[
                  if (tax.isNotEmpty) 'Tax: $tax',
                  if (address.isNotEmpty) address,
                ].join(' • ');

                return _buildGestureRow(
                  key: ValueKey('company_${compId}_$index'),
                  icon: Icons.business_outlined,
                  iconColor: SemanticColors.info,
                  title: name.isNotEmpty ? name : 'Company Profile',
                  subtitle:
                      details.isNotEmpty ? details : 'Tap to complete profile',
                  trailingBadge: currency.isNotEmpty ? currency : null,
                  onEdit: () => _openCompanySheet(c),
                  onDelete: () => _confirmDelete(
                    title: 'Delete Company Profile?',
                    message:
                        'Company "$name" will be permanently deleted.',
                    action: () => ref
                        .read(settingsRepositoryProvider)
                        .deleteCompanySetting(compId),
                    successText: 'Company profile deleted',
                  ),
                );
              },
            ),
    );
  }

  Widget _buildRolesTab() {
    return RefreshIndicator(
      color: BrandColors.primary,
      onRefresh: _loadAllSettings,
      child: _roles.isEmpty
          ? _buildEmptyTab(
              icon: Icons.admin_panel_settings_outlined,
              title: 'No roles defined yet',
              subtitle:
                  'Create security roles to control user permissions across modules.',
              buttonLabel: 'Add Role',
              onAdd: () => _openRoleSheet(),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(Spacing.md),
              itemCount: _roles.length,
              separatorBuilder: (_, __) => const SizedBox(height: Spacing.sm),
              itemBuilder: (context, index) {
                final r = _roles[index];
                final roleId =
                    _readId(r, ['roleId', 'RoleId', 'id', 'Id']);
                final name = _readStr(r, ['roleName', 'RoleName', 'name']);
                final desc = _readStr(r, ['description', 'Description']);

                return _buildGestureRow(
                  key: ValueKey('role_${roleId}_$index'),
                  icon: Icons.shield_outlined,
                  iconColor: BrandColors.primary,
                  title: name.isNotEmpty ? name : 'Role #$roleId',
                  subtitle:
                      desc.isNotEmpty ? desc : 'System security role',
                  onEdit: () => _openRoleSheet(r),
                  onDelete: () => _confirmDelete(
                    title: 'Delete Role?',
                    message: 'Role "$name" will be permanently deleted.',
                    action: () => ref
                        .read(settingsRepositoryProvider)
                        .deleteRole(roleId),
                    successText: 'Role deleted',
                  ),
                );
              },
            ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: Spacing.md),
        decoration: BoxDecoration(
          color: SemanticColors.border,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: SemanticColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(Radii.sm),
        border: Border.all(
          color: SemanticColors.danger.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline,
            size: 16,
            color: SemanticColors.danger,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: SemanticColors.danger,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetActions extends StatelessWidget {
  const _SheetActions({
    required this.isSaving,
    required this.submitLabel,
    required this.onCancel,
    required this.onSubmit,
  });

  final bool isSaving;
  final String submitLabel;
  final VoidCallback onCancel;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: isSaving ? null : onCancel,
          child: const Text('Cancel'),
        ),
        const SizedBox(width: Spacing.sm),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: BrandColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.md),
            ),
          ),
          onPressed: isSaving ? null : onSubmit,
          child: isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(submitLabel),
        ),
      ],
    );
  }
}
