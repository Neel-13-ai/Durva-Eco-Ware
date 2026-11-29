import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/features/auth/application/auth_providers.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class UserManagementScreen extends ConsumerStatefulWidget {
  const UserManagementScreen({super.key});

  @override
  ConsumerState<UserManagementScreen> createState() =>
      _UserManagementScreenState();
}

class _UserManagementScreenState extends ConsumerState<UserManagementScreen> {
  bool _isLoading = true;
  int? _deletingId;
  String _searchQuery = '';
  int? _selectedRoleId;
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _roles = [];
  String? _errorMessage;

  static const _inputTextStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: SemanticColors.text,
  );

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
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

  bool _readActive(Map<String, dynamic> u) {
    if (u['status']?.toString().toUpperCase() == 'INACTIVE') return false;
    if (u['isActive'] == false || u['IsActive'] == false) return false;
    return true;
  }

  String _roleNameForId(int roleId) {
    for (final r in _roles) {
      if (_readId(r, ['roleId', 'RoleId', 'id', 'Id']) == roleId) {
        final name = _readStr(r, ['roleName', 'RoleName', 'name', 'Name']);
        if (name.isNotEmpty) return name;
      }
    }
    return switch (roleId) {
      1 => 'Admin',
      2 => 'Manager',
      3 => 'Stock Staff',
      4 => 'Sales Staff',
      5 => 'Viewer',
      _ => 'Staff',
    };
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final repo = ref.read(userRepositoryProvider);
    final results = await Future.wait([
      repo.getUsers(includeInactive: true),
      repo.getRoles(includeInactive: false),
    ]);

    if (!mounted) return;
    final usersRes = results[0];
    final rolesRes = results[1];

    if (rolesRes is Success<List<Map<String, dynamic>>>) {
      _roles = rolesRes.value;
    }

    switch (usersRes) {
      case Success<List<Map<String, dynamic>>>(value: final data):
        setState(() {
          _users = data;
          _isLoading = false;
        });
      case Err<List<Map<String, dynamic>>>(failure: final f):
        setState(() {
          _errorMessage = f.message;
          _isLoading = false;
        });
    }
  }

  List<Map<String, dynamic>> get _filteredUsers {
    return _users.where((u) {
      final rId = _readId(u, ['roleId', 'RoleId']);
      if (_selectedRoleId != null && rId != _selectedRoleId) return false;
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      final name =
          _readStr(u, ['fullName', 'FullName', 'userName', 'UserName'])
              .toLowerCase();
      final username = _readStr(u, ['userName', 'UserName']).toLowerCase();
      final email = _readStr(u, ['email', 'Email']).toLowerCase();
      final role = _roleNameForId(rId).toLowerCase();
      return name.contains(q) ||
          username.contains(q) ||
          email.contains(q) ||
          role.contains(q);
    }).toList();
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    String? errorText,
    IconData? prefixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      errorText: errorText,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 18) : null,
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

  Future<void> _openUserSheet([Map<String, dynamic>? existingUser]) async {
    final isEdit = existingUser != null;
    final userId = isEdit
        ? _readId(existingUser, ['userId', 'UserId', 'id', 'Id'])
        : 0;

    final nameCtrl = TextEditingController(
      text: isEdit
          ? _readStr(existingUser, ['fullName', 'FullName', 'displayName'])
          : '',
    );
    final userNameCtrl = TextEditingController(
      text: isEdit ? _readStr(existingUser, ['userName', 'UserName']) : '',
    );
    final emailCtrl = TextEditingController(
      text: isEdit ? _readStr(existingUser, ['email', 'Email']) : '',
    );
    final phoneCtrl = TextEditingController(
      text: isEdit ? _readStr(existingUser, ['phone', 'Phone']) : '',
    );
    final passCtrl = TextEditingController();

    final availableRoles = _roles.isNotEmpty
        ? _roles
        : const [
            {'RoleId': 1, 'RoleName': 'Admin'},
            {'RoleId': 2, 'RoleName': 'Manager'},
            {'RoleId': 3, 'RoleName': 'Stock Staff'},
            {'RoleId': 4, 'RoleName': 'Sales Staff'},
            {'RoleId': 5, 'RoleName': 'Viewer'},
          ];

    var selectedRoleId = isEdit
        ? _readId(existingUser, ['roleId', 'RoleId'])
        : _readId(availableRoles.first, ['roleId', 'RoleId', 'id', 'Id']);
    if (!availableRoles.any(
      (r) => _readId(r, ['roleId', 'RoleId', 'id', 'Id']) == selectedRoleId,
    )) {
      selectedRoleId =
          _readId(availableRoles.first, ['roleId', 'RoleId', 'id', 'Id']);
    }

    var isActive = isEdit ? _readActive(existingUser) : true;
    var isSaving = false;
    String? nameError;
    String? userNameError;
    String? passError;
    String? errorMsg;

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
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: Spacing.md),
                      decoration: BoxDecoration(
                        color: SemanticColors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isEdit ? 'Edit User Account' : 'Create User Account',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: SemanticColors.text,
                          ),
                        ),
                      ),
                      if (isEdit)
                        TextButton.icon(
                          onPressed: isSaving
                              ? null
                              : () {
                                  Navigator.of(sheetCtx).pop();
                                  _showChangePasswordDialog(
                                    userId,
                                    nameCtrl.text.trim(),
                                  );
                                },
                          icon: const Icon(Icons.lock_reset, size: 17),
                          label: const Text('Password'),
                        ),
                    ],
                  ),
                  const SizedBox(height: Spacing.sm),
                  if (errorMsg != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: Spacing.sm),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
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
                              errorMsg!,
                              style: const TextStyle(
                                color: SemanticColors.danger,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  TextField(
                    controller: nameCtrl,
                    autofocus: !isEdit,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Full Name *',
                      hint: 'e.g. Rahul Sharma',
                      errorText: nameError,
                      prefixIcon: Icons.badge_outlined,
                    ),
                    onChanged: (_) {
                      if (nameError != null) {
                        setSheetState(() => nameError = null);
                      }
                    },
                  ),
                  const SizedBox(height: Spacing.md),
                  if (!isEdit) ...[
                    TextField(
                      controller: userNameCtrl,
                      style: _inputTextStyle,
                      decoration: _fieldDecoration(
                        label: 'Username *',
                        hint: 'e.g. rahul.sharma',
                        errorText: userNameError,
                        prefixIcon: Icons.person_outline,
                      ),
                      onChanged: (_) {
                        if (userNameError != null) {
                          setSheetState(() => userNameError = null);
                        }
                      },
                    ),
                    const SizedBox(height: Spacing.md),
                  ],
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Email',
                      hint: 'e.g. rahul@durvaeco.com',
                      prefixIcon: Icons.alternate_email,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Phone',
                      hint: 'e.g. 9876543210',
                      prefixIcon: Icons.phone_outlined,
                    ),
                  ),
                  if (!isEdit) ...[
                    const SizedBox(height: Spacing.md),
                    TextField(
                      controller: passCtrl,
                      obscureText: true,
                      style: _inputTextStyle,
                      decoration: _fieldDecoration(
                        label: 'Initial Password *',
                        hint: 'Minimum 6 characters',
                        errorText: passError,
                        prefixIcon: Icons.lock_outline,
                      ),
                      onChanged: (_) {
                        if (passError != null) {
                          setSheetState(() => passError = null);
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: Spacing.md),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: selectedRoleId,
                    style: _inputTextStyle,
                    decoration: _fieldDecoration(
                      label: 'Security Role *',
                      prefixIcon: Icons.security_outlined,
                    ),
                    items: availableRoles.map((r) {
                      final rId = _readId(r, ['roleId', 'RoleId', 'id', 'Id']);
                      final rName = _readStr(
                        r,
                        ['roleName', 'RoleName', 'name', 'Name'],
                      );
                      return DropdownMenuItem<int>(
                        value: rId,
                        child: Text(
                          rName,
                          style: _inputTextStyle,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setSheetState(() => selectedRoleId = val);
                      }
                    },
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: Spacing.sm),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Account Active',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: SemanticColors.text,
                        ),
                      ),
                      subtitle: Text(
                        isActive ? 'User can log in' : 'User is deactivated',
                        style: const TextStyle(
                          fontSize: 12,
                          color: SemanticColors.textMuted,
                        ),
                      ),
                      value: isActive,
                      activeThumbColor: BrandColors.primary,
                      onChanged: (val) => setSheetState(() => isActive = val),
                    ),
                  ],
                  const SizedBox(height: Spacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: isSaving
                            ? null
                            : () => Navigator.of(sheetCtx).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: Spacing.sm),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: BrandColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Radii.md),
                          ),
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                final fullName = nameCtrl.text.trim();
                                final userName = userNameCtrl.text.trim();
                                final email = emailCtrl.text.trim();
                                final phone = phoneCtrl.text.trim();
                                final password = passCtrl.text.trim();

                                String? nErr;
                                String? uErr;
                                String? pErr;

                                if (fullName.isEmpty) {
                                  nErr = 'Full name is required';
                                }
                                if (!isEdit && userName.isEmpty) {
                                  uErr = 'Username is required';
                                }
                                if (!isEdit && password.length < 6) {
                                  pErr =
                                      'Password must be at least 6 characters';
                                }
                                if (nErr != null ||
                                    uErr != null ||
                                    pErr != null) {
                                  setSheetState(() {
                                    nameError = nErr;
                                    userNameError = uErr;
                                    passError = pErr;
                                  });
                                  return;
                                }

                                setSheetState(() {
                                  isSaving = true;
                                  errorMsg = null;
                                });

                                final repo = ref.read(userRepositoryProvider);
                                if (isEdit) {
                                  final payload = <String, dynamic>{
                                    'fullName': fullName,
                                    if (email.isNotEmpty) 'email': email,
                                    if (phone.isNotEmpty) 'phone': phone,
                                    'roleId': selectedRoleId,
                                    'isActive': isActive,
                                  };
                                  final res =
                                      await repo.updateUser(userId, payload);
                                  if (res.isSuccess && sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text('User account updated'),
                                          backgroundColor:
                                              SemanticColors.success,
                                        ),
                                      );
                                      await _loadData();
                                    }
                                  } else if (sheetCtx.mounted) {
                                    setSheetState(() {
                                      isSaving = false;
                                      errorMsg = res.failureOrNull?.message ??
                                          'Failed to update user';
                                    });
                                  }
                                } else {
                                  final payload = <String, dynamic>{
                                    'userName': userName,
                                    'fullName': fullName,
                                    if (email.isNotEmpty) 'email': email,
                                    if (phone.isNotEmpty) 'phone': phone,
                                    'roleId': selectedRoleId,
                                    'passwordHash': password,
                                  };
                                  final res = await repo.createUser(payload);
                                  if (res.isSuccess && sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text('User account created'),
                                          backgroundColor:
                                              SemanticColors.success,
                                        ),
                                      );
                                      await _loadData();
                                    }
                                  } else if (sheetCtx.mounted) {
                                    setSheetState(() {
                                      isSaving = false;
                                      errorMsg = res.failureOrNull?.message ??
                                          'Failed to create user';
                                    });
                                  }
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(isEdit ? 'Save Changes' : 'Create User'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showChangePasswordDialog(int userId, String userName) {
    final oldPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reset Password for $userName'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oldPassCtrl,
              obscureText: true,
              style: _inputTextStyle,
              decoration: _fieldDecoration(label: 'Current Password'),
            ),
            const SizedBox(height: Spacing.md),
            TextField(
              controller: newPassCtrl,
              obscureText: true,
              style: _inputTextStyle,
              decoration: _fieldDecoration(
                label: 'New Password',
                hint: 'Minimum 6 characters',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BrandColors.primary),
            onPressed: () async {
              final oldP = oldPassCtrl.text.trim();
              final newP = newPassCtrl.text.trim();
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              if (newP.length < 6) {
                scaffoldMessenger.showSnackBar(
                  const SnackBar(
                    content: Text('New password must be at least 6 characters'),
                    backgroundColor: SemanticColors.danger,
                  ),
                );
                return;
              }
              Navigator.pop(ctx);
              final repo = ref.read(userRepositoryProvider);
              final res = await repo.changePassword(
                userId: userId,
                currentPassword: oldP,
                newPassword: newP,
              );
              if (!mounted) return;
              if (res is Success) {
                scaffoldMessenger.showSnackBar(
                  const SnackBar(
                    content: Text('Password changed'),
                    backgroundColor: SemanticColors.success,
                  ),
                );
              } else {
                scaffoldMessenger.showSnackBar(
                  SnackBar(
                    content: Text((res as Err).failure.message),
                    backgroundColor: SemanticColors.danger,
                  ),
                );
              }
            },
            child: const Text('Update Password'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(int userId, String userName) async {
    if (_deletingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete User Account?'),
        content: Text(
          'User "$userName" will be deactivated/deleted and their login access revoked.',
        ),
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

    setState(() => _deletingId = userId);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final res = await ref.read(userRepositoryProvider).deleteUser(userId);
    if (!mounted) return;
    setState(() => _deletingId = null);

    if (res is Success) {
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('User $userName deleted'),
          backgroundColor: SemanticColors.success,
        ),
      );
      await _loadData();
    } else {
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text((res as Err).failure.message),
          backgroundColor: SemanticColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredUsers;
    final activeCount = _users.where(_readActive).length;
    final inactiveCount = _users.length - activeCount;

    return Scaffold(
      appBar: AppTopBar(
        title: 'User Management',
        actions: [
          AppTopBarAddAction(
            tooltip: 'Create User',
            onPressed: () => _openUserSheet(),
          ),
        ],
      ),
      backgroundColor: SemanticColors.background,
      body: Column(
        children: [
          if (_deletingId != null)
            const LinearProgressIndicator(
              minHeight: 2,
              color: BrandColors.primary,
            ),
          Expanded(
            child: RefreshIndicator(
              color: BrandColors.primary,
              onRefresh: _loadData,
              child: _isLoading
                  ? const ShimmerList(itemCount: 6, cardHeight: 82)
                  : _errorMessage != null
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.55,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: Spacing.lg,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.cloud_off_outlined,
                                        color: SemanticColors.textMuted,
                                        size: 44,
                                      ),
                                      const SizedBox(height: Spacing.sm),
                                      const Text(
                                        'Unable to load users',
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
                                        onPressed: _loadData,
                                        icon: const Icon(Icons.refresh, size: 18),
                                        label: const Text('Retry'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: Spacing.xl),
                          children: [
                            // Unified Summary Strip
                            Container(
                              decoration: const BoxDecoration(
                                color: SemanticColors.surface,
                                border: Border(
                                  bottom:
                                      BorderSide(color: SemanticColors.border),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _SummaryCell(
                                      label: 'Total Users',
                                      value: '${_users.length}',
                                      color: SemanticColors.info,
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 48,
                                    color: SemanticColors.border,
                                  ),
                                  Expanded(
                                    child: _SummaryCell(
                                      label: 'Active',
                                      value: '$activeCount',
                                      color: SemanticColors.success,
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 48,
                                    color: SemanticColors.border,
                                  ),
                                  Expanded(
                                    child: _SummaryCell(
                                      label: 'Inactive',
                                      value: '$inactiveCount',
                                      color: inactiveCount > 0
                                          ? SemanticColors.danger
                                          : SemanticColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: Spacing.md),

                            // Search Input
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Spacing.md,
                              ),
                              child: TextField(
                                controller: _searchCtrl,
                                style: _inputTextStyle,
                                decoration: InputDecoration(
                                  hintText: 'Search by name, email, or role...',
                                  hintStyle: const TextStyle(
                                    fontSize: 13,
                                    color: SemanticColors.textMuted,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.search,
                                    size: 20,
                                    color: SemanticColors.textMuted,
                                  ),
                                  suffixIcon: _searchQuery.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(
                                            Icons.close,
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            _searchCtrl.clear();
                                            setState(() => _searchQuery = '');
                                          },
                                        )
                                      : null,
                                  filled: true,
                                  fillColor: SemanticColors.surface,
                                  border: OutlineInputBorder(
                                    borderRadius:
                                        BorderRadius.circular(Radii.md),
                                    borderSide: const BorderSide(
                                      color: SemanticColors.border,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius:
                                        BorderRadius.circular(Radii.md),
                                    borderSide: const BorderSide(
                                      color: SemanticColors.border,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius:
                                        BorderRadius.circular(Radii.md),
                                    borderSide: const BorderSide(
                                      color: BrandColors.primary,
                                      width: 1.5,
                                    ),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                ),
                                onChanged: (val) =>
                                    setState(() => _searchQuery = val),
                              ),
                            ),

                            if (_roles.isNotEmpty) ...[
                              const SizedBox(height: Spacing.sm),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Spacing.md,
                                ),
                                child: Row(
                                  children: [
                                    ChoiceChip(
                                      label: const Text('All Roles'),
                                      selected: _selectedRoleId == null,
                                      showCheckmark: false,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      selectedColor: BrandColors.primary,
                                      backgroundColor: SemanticColors.surface,
                                      side: BorderSide(
                                        color: _selectedRoleId == null
                                            ? BrandColors.primary
                                            : SemanticColors.border,
                                      ),
                                      labelStyle: TextStyle(
                                        color: _selectedRoleId == null
                                            ? Colors.white
                                            : SemanticColors.text,
                                        fontWeight: _selectedRoleId == null
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        fontSize: 12.5,
                                      ),
                                      onSelected: (_) => setState(
                                        () => _selectedRoleId = null,
                                      ),
                                    ),
                                    for (final r in _roles) ...[
                                      const SizedBox(width: 8),
                                      Builder(
                                        builder: (context) {
                                          final rId = _readId(
                                            r,
                                            ['roleId', 'RoleId', 'id', 'Id'],
                                          );
                                          final rName = _readStr(
                                            r,
                                            ['roleName', 'RoleName', 'name'],
                                          );
                                          final isSelected =
                                              _selectedRoleId == rId;
                                          return ChoiceChip(
                                            label: Text(rName),
                                            selected: isSelected,
                                            showCheckmark: false,
                                            materialTapTargetSize:
                                                MaterialTapTargetSize
                                                    .shrinkWrap,
                                            visualDensity:
                                                VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                            selectedColor: BrandColors.primary,
                                            backgroundColor:
                                                SemanticColors.surface,
                                            side: BorderSide(
                                              color: isSelected
                                                  ? BrandColors.primary
                                                  : SemanticColors.border,
                                            ),
                                            labelStyle: TextStyle(
                                              color: isSelected
                                                  ? Colors.white
                                                  : SemanticColors.text,
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.w500,
                                              fontSize: 12.5,
                                            ),
                                            onSelected: (_) => setState(
                                              () => _selectedRoleId = rId,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: Spacing.md),

                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Spacing.md,
                              ),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'User Accounts',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: SemanticColors.text,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${list.length} ${list.length == 1 ? 'user' : 'users'}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: SemanticColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: Spacing.sm),

                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Spacing.md,
                              ),
                              child: list.isEmpty
                                  ? Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: Spacing.lg,
                                        vertical: Spacing.xl,
                                      ),
                                      decoration: BoxDecoration(
                                        color: SemanticColors.surface,
                                        borderRadius:
                                            BorderRadius.circular(Radii.md),
                                        border: Border.all(
                                          color: SemanticColors.border,
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          const Icon(
                                            Icons.group_outlined,
                                            size: 42,
                                            color: SemanticColors.textMuted,
                                          ),
                                          const SizedBox(height: Spacing.sm),
                                          Text(
                                            _users.isEmpty
                                                ? 'No user accounts yet'
                                                : 'No matching users',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: SemanticColors.text,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _users.isEmpty
                                                ? 'Create user accounts and assign security roles.'
                                                : 'Try clearing your search or role filter.',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: SemanticColors.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: Spacing.md),
                                          if (_users.isEmpty)
                                            FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    BrandColors.primary,
                                                foregroundColor: Colors.white,
                                              ),
                                              onPressed: () => _openUserSheet(),
                                              icon: const Icon(
                                                Icons.add,
                                                size: 18,
                                              ),
                                              label: const Text('Create User'),
                                            )
                                          else
                                            OutlinedButton(
                                              onPressed: () {
                                                _searchCtrl.clear();
                                                setState(() {
                                                  _searchQuery = '';
                                                  _selectedRoleId = null;
                                                });
                                              },
                                              child:
                                                  const Text('Clear Filters'),
                                            ),
                                        ],
                                      ),
                                    )
                                  : ListView.separated(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: list.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(height: Spacing.sm),
                                      itemBuilder: (context, index) {
                                        final u = list[index];
                                        final userId = _readId(
                                          u,
                                          ['userId', 'UserId', 'id', 'Id'],
                                        );
                                        final name = _readStr(
                                          u,
                                          [
                                            'fullName',
                                            'FullName',
                                            'userName',
                                            'UserName',
                                          ],
                                        );
                                        final displayName = name.isNotEmpty
                                            ? name
                                            : 'User #$userId';
                                        final username = _readStr(
                                          u,
                                          ['userName', 'UserName'],
                                        );
                                        final email = _readStr(
                                          u,
                                          ['email', 'Email'],
                                        );
                                        final roleId = _readId(
                                          u,
                                          ['roleId', 'RoleId'],
                                        );
                                        final roleName = _roleNameForId(roleId);
                                        final isActive = _readActive(u);
                                        final isDeleting =
                                            _deletingId == userId;

                                        return Dismissible(
                                          key: ValueKey('user_${userId}_$index'),
                                          direction: isDeleting
                                              ? DismissDirection.none
                                              : DismissDirection.horizontal,
                                          background: Container(
                                            decoration: BoxDecoration(
                                              color: BrandColors.primary,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                Radii.md,
                                              ),
                                            ),
                                            alignment: Alignment.centerLeft,
                                            padding: const EdgeInsets.only(
                                              left: 20,
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.edit_outlined,
                                                  color: Colors.white,
                                                  size: 20,
                                                ),
                                                SizedBox(width: 6),
                                                Text(
                                                  'Edit',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          secondaryBackground: Container(
                                            decoration: BoxDecoration(
                                              color: SemanticColors.danger,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                Radii.md,
                                              ),
                                            ),
                                            alignment: Alignment.centerRight,
                                            padding: const EdgeInsets.only(
                                              right: 20,
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  'Delete',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                SizedBox(width: 6),
                                                Icon(
                                                  Icons.delete_outline,
                                                  color: Colors.white,
                                                  size: 20,
                                                ),
                                              ],
                                            ),
                                          ),
                                          confirmDismiss: (direction) async {
                                            if (direction ==
                                                DismissDirection.startToEnd) {
                                              await _openUserSheet(u);
                                              return false;
                                            }
                                            if (direction ==
                                                DismissDirection.endToStart) {
                                              await _confirmDelete(
                                                userId,
                                                displayName,
                                              );
                                              return false;
                                            }
                                            return false;
                                          },
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: SemanticColors.surface,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                Radii.md,
                                              ),
                                              border: Border.all(
                                                color: SemanticColors.border,
                                              ),
                                            ),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                Radii.md,
                                              ),
                                              onTap: isDeleting
                                                  ? null
                                                  : () => _openUserSheet(u),
                                              onLongPress: isDeleting
                                                  ? null
                                                  : () => _confirmDelete(
                                                        userId,
                                                        displayName,
                                                      ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 14,
                                                  vertical: 12,
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 40,
                                                      height: 40,
                                                      decoration: BoxDecoration(
                                                        color: isActive
                                                            ? BrandColors.primary
                                                                .withValues(
                                                                alpha: 0.1,
                                                              )
                                                            : SemanticColors
                                                                .border
                                                                .withValues(
                                                                alpha: 0.5,
                                                              ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                          Radii.sm,
                                                        ),
                                                      ),
                                                      child: Icon(
                                                        Icons.person_outline,
                                                        size: 20,
                                                        color: isActive
                                                            ? BrandColors
                                                                .primary
                                                            : SemanticColors
                                                                .textMuted,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Expanded(
                                                                child: Text(
                                                                  displayName,
                                                                  style:
                                                                      const TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    fontSize:
                                                                        15,
                                                                    color: SemanticColors
                                                                        .text,
                                                                  ),
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                width: 8,
                                                              ),
                                                              Container(
                                                                padding:
                                                                    const EdgeInsets
                                                                        .symmetric(
                                                                  horizontal: 8,
                                                                  vertical: 2,
                                                                ),
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color: isActive
                                                                      ? SemanticColors
                                                                          .success
                                                                          .withValues(
                                                                          alpha:
                                                                              0.12,
                                                                        )
                                                                      : SemanticColors
                                                                          .danger
                                                                          .withValues(
                                                                          alpha:
                                                                              0.12,
                                                                        ),
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                    Radii.sm,
                                                                  ),
                                                                ),
                                                                child: Text(
                                                                  isActive
                                                                      ? 'Active'
                                                                      : 'Inactive',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: isActive
                                                                        ? SemanticColors
                                                                            .success
                                                                        : SemanticColors
                                                                            .danger,
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          const SizedBox(
                                                            height: 4,
                                                          ),
                                                          Text(
                                                            email.isNotEmpty
                                                                ? '$username • $email'
                                                                : username,
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 12.5,
                                                              color: SemanticColors
                                                                  .textMuted,
                                                            ),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                          ),
                                                          const SizedBox(
                                                            height: 2,
                                                          ),
                                                          Text(
                                                            'Role: $roleName',
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                              color: BrandColors
                                                                  .primary,
                                                            ),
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
                                      },
                                    ),
                            ),
                          ],
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: SemanticColors.textMuted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
