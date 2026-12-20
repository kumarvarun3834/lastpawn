import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../core/config/api_config.dart';
import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';

class _BackendHealthResult {
  final String url;
  final bool isUp;
  final bool stockfishAvailable;
  final int activeRooms;
  final int latencyMs;
  final String version;
  final String? error;

  const _BackendHealthResult({
    required this.url,
    required this.isUp,
    this.stockfishAvailable = false,
    this.activeRooms = 0,
    required this.latencyMs,
    this.version = '-',
    this.error,
  });
}

class _AdminAccess {
  final Map<String, dynamic>? data;
  final String uid;
  final String name;
  final bool isActive;
  final List<String> permissions;

  _AdminAccess({required this.uid, required this.data})
    : name = _resolveName(data),
      isActive = (data?['active'] as bool?) ?? true,
      permissions = FirebaseHelper.extractAdminPermissions(data);

  static String _resolveName(Map<String, dynamic>? data) {
    final raw = (data?['name'] as String?)?.trim();
    return (raw != null && raw.isNotEmpty) ? raw : 'Admin';
  }

  bool has(String permission) =>
      FirebaseHelper.hasAdminPermission(data, permission);

  bool get isWildcard => has(AdminPermissions.allAccess);
  bool get canReadAdmins => has(AdminPermissions.adminsRead);
  bool get canWriteAdmins => has(AdminPermissions.adminsWrite);
  bool get canToggleAdmins => has(AdminPermissions.adminsToggle);
  bool get canDeleteAdmins => has(AdminPermissions.adminsDelete);
  bool get canManagePermissions => has(AdminPermissions.permissionsManage);
  bool get canReadBackends => has(AdminPermissions.backendsRead);
  bool get canReadUsers => has(AdminPermissions.usersRead);
  bool get canReadMatches => has(AdminPermissions.matchesRead);
}

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  final _firebase = FirebaseHelper();
  List<_BackendHealthResult> _healthResults = [];
  bool _checkingBackends = false;
  bool _didInitialBackendCheck = false;

  Future<void> _checkAllBackends() async {
    if (_checkingBackends) return;
    setState(() => _checkingBackends = true);

    final urls = ApiConfig.backendBaseUrls;
    final results = await Future.wait(urls.map(_probeBackend));

    if (!mounted) return;
    setState(() {
      _healthResults = results;
      _checkingBackends = false;
    });
  }

  void _ensureBackendCheckTriggered() {
    if (_didInitialBackendCheck) return;
    _didInitialBackendCheck = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkAllBackends();
    });
  }

  Future<_BackendHealthResult> _probeBackend(String baseUrl) async {
    final sw = Stopwatch()..start();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl${ApiConfig.healthEndpoint}'))
          .timeout(const Duration(seconds: 8));
      sw.stop();

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return _BackendHealthResult(
          url: baseUrl,
          isUp: data['status'] == 'UP',
          stockfishAvailable: data['stockfishAvailable'] == true,
          activeRooms: (data['activeRooms'] as num?)?.toInt() ?? 0,
          latencyMs: sw.elapsedMilliseconds,
          version: (data['version'] ?? '-').toString(),
        );
      }
      return _BackendHealthResult(
        url: baseUrl,
        isUp: false,
        latencyMs: sw.elapsedMilliseconds,
        error: 'HTTP ${response.statusCode}',
      );
    } catch (e) {
      sw.stop();
      return _BackendHealthResult(
        url: baseUrl,
        isUp: false,
        latencyMs: sw.elapsedMilliseconds,
        error: e.toString(),
      );
    }
  }

  String _backendTierLabel(String url) {
    if (url == ApiConfig.primaryBackendUrl) return 'PRIMARY (Fly.io)';
    if (url == ApiConfig.fallbackBackendUrl) return 'SECONDARY (Railway)';
    if (url == ApiConfig.backupBackendUrl) return 'BACKUP (Render)';
    return 'BACKEND';
  }

  void _copyText(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label copied to clipboard.')));
  }

  bool _samePermissionSet(List<String> a, List<String> b) {
    final setA = a.toSet();
    final setB = b.toSet();
    return setA.length == setB.length && setA.containsAll(setB);
  }

  Widget _buildPermissionEditor({
    required Set<String> selected,
    required bool callerIsWildcard,
    required void Function(void Function()) setDialogState,
  }) {
    final hasWildcard = selected.contains(AdminPermissions.allAccess);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        const Text(
          'PRESETS',
          style: TextStyle(
            color: AppColors.gold,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ...AdminPermissions.presets.entries
                .where(
                  (entry) =>
                      callerIsWildcard ||
                      (!entry.value.contains(AdminPermissions.allAccess) &&
                          !entry.value.contains(
                            AdminPermissions.permissionsManage,
                          )),
                )
                .map(
                  (entry) => ActionChip(
                    backgroundColor: AppColors.backgroundDark,
                    side: const BorderSide(color: AppColors.gold, width: 0.7),
                    label: Text(
                      entry.key,
                      style: const TextStyle(
                        color: AppColors.ivory,
                        fontSize: 11,
                      ),
                    ),
                    onPressed: () {
                      setDialogState(() {
                        selected
                          ..clear()
                          ..addAll(entry.value);
                      });
                    },
                  ),
                ),
            ActionChip(
              backgroundColor: AppColors.backgroundDark,
              side: const BorderSide(color: AppColors.ivoryMuted, width: 0.7),
              label: const Text(
                'Clear',
                style: TextStyle(color: AppColors.ivoryMuted, fontSize: 11),
              ),
              onPressed: () {
                setDialogState(() => selected.clear());
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'PERMISSIONS',
          style: TextStyle(
            color: AppColors.gold,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        if (!callerIsWildcard)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Only wildcard (*) admins can grant * or permissions.manage.',
              style: TextStyle(color: AppColors.ivoryMuted, fontSize: 11),
            ),
          ),
        if (hasWildcard)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Wildcard (*) grants all current and future permissions.',
              style: TextStyle(color: AppColors.gold, fontSize: 11),
            ),
          ),
        const SizedBox(height: 4),
        ...AdminPermissions.all.map((perm) {
          final isRestrictedKey =
              perm == AdminPermissions.allAccess ||
              perm == AdminPermissions.permissionsManage;
          final enabled =
              (callerIsWildcard || !isRestrictedKey) &&
              (perm == AdminPermissions.allAccess || !hasWildcard);
          final checked =
              selected.contains(perm) ||
              (hasWildcard && perm != AdminPermissions.allAccess);

          return CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: AppColors.gold,
            checkColor: AppColors.backgroundDark,
            value: checked,
            onChanged: enabled
                ? (val) {
                    setDialogState(() {
                      if (perm == AdminPermissions.allAccess) {
                        selected.clear();
                        if (val == true) {
                          selected.add(AdminPermissions.allAccess);
                        }
                      } else if (val == true) {
                        selected.add(perm);
                      } else {
                        selected.remove(perm);
                      }
                    });
                  }
                : null,
            title: Text(
              AdminPermissions.labels[perm] ?? perm,
              style: TextStyle(
                color: enabled ? AppColors.ivory : AppColors.ivoryMuted,
                fontSize: 12,
                fontWeight: perm == AdminPermissions.allAccess
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
            subtitle: Text(
              perm,
              style: const TextStyle(color: AppColors.ivoryMuted, fontSize: 10),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _showRegisterAdminDialog({
    required _AdminAccess actor,
    String initialUid = '',
    String initialName = '',
  }) async {
    final uidController = TextEditingController(text: initialUid);
    final nameController = TextEditingController(text: initialName);
    bool isActive = true;
    final selectedPermissions = <String>{};
    String? errorText;
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppColors.gold, width: 1.2),
          ),
          title: const Text(
            'Register Admin (admin/uid)',
            style: TextStyle(
              color: AppColors.gold,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: uidController,
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 13,
                    ),
                    decoration: _inputDecoration(
                      label: 'Firebase Auth UID / UUID',
                      hint: 'Paste user UID',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameController,
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 13,
                    ),
                    decoration: _inputDecoration(
                      label: 'Registered Admin Name (optional)',
                      hint: 'e.g. Varun',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.gold,
                    title: const Text(
                      'Active Admin',
                      style: TextStyle(color: AppColors.ivory, fontSize: 13),
                    ),
                    subtitle: Text(
                      isActive ? 'Can access Admin Panel' : 'Access disabled',
                      style: const TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 11,
                      ),
                    ),
                    value: isActive,
                    onChanged: (val) => setDialogState(() => isActive = val),
                  ),
                  if (actor.canManagePermissions)
                    _buildPermissionEditor(
                      selected: selectedPermissions,
                      callerIsWildcard: actor.isWildcard,
                      setDialogState: setDialogState,
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'New admins start with no permissions ([]) until assigned by an admin with permissions.manage.',
                        style: TextStyle(
                          color: AppColors.ivoryMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  if (errorText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorText!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogContext),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.ivoryMuted),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.backgroundDark,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      setDialogState(() {
                        submitting = true;
                        errorText = null;
                      });
                      final err = await _firebase.registerAdmin(
                        uid: uidController.text,
                        name: nameController.text,
                        active: isActive,
                        permissions: actor.canManagePermissions
                            ? selectedPermissions.toList()
                            : const [],
                      );
                      if (!dialogContext.mounted) return;
                      if (err != null) {
                        setDialogState(() {
                          submitting = false;
                          errorText = err;
                        });
                      } else {
                        Navigator.pop(dialogContext);
                        if (!mounted) return;
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Registered admin/${uidController.text.trim()}',
                            ),
                          ),
                        );
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.backgroundDark,
                      ),
                    )
                  : const Text(
                      'Register',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
    uidController.dispose();
    nameController.dispose();
  }

  Future<void> _showEditAdminDialog({
    required _AdminAccess actor,
    required String uid,
    required String currentName,
    required bool currentActive,
    required List<String> currentPermissions,
  }) async {
    final nameController = TextEditingController(text: currentName);
    bool isActive = currentActive;
    final selectedPermissions = currentPermissions.toSet();
    final isSelf = uid == actor.uid;
    final targetIsWildcard = currentPermissions.contains(
      AdminPermissions.allAccess,
    );
    final canEditName =
        actor.canWriteAdmins && (!targetIsWildcard || actor.isWildcard);
    final canEditActive =
        actor.canToggleAdmins &&
        !isSelf &&
        (!targetIsWildcard || actor.isWildcard);
    final canEditPerms =
        actor.canManagePermissions &&
        (!isSelf || actor.isWildcard) &&
        (!targetIsWildcard || actor.isWildcard);

    String? errorText;
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppColors.gold, width: 1.2),
          ),
          title: const Text(
            'Edit Admin',
            style: TextStyle(
              color: AppColors.gold,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'admin/$uid',
                    style: const TextStyle(
                      color: AppColors.ivoryMuted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameController,
                    enabled: canEditName,
                    style: TextStyle(
                      color: canEditName
                          ? AppColors.ivory
                          : AppColors.ivoryMuted,
                      fontSize: 13,
                    ),
                    decoration: _inputDecoration(
                      label: 'Registered Admin Name',
                      hint: 'e.g. Varun',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.gold,
                    title: const Text(
                      'Active Admin',
                      style: TextStyle(color: AppColors.ivory, fontSize: 13),
                    ),
                    subtitle: Text(
                      isSelf
                          ? 'You cannot deactivate your own account'
                          : (isActive
                                ? 'Admin access enabled'
                                : 'Admin access disabled'),
                      style: const TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 11,
                      ),
                    ),
                    value: isActive,
                    onChanged: canEditActive
                        ? (val) => setDialogState(() => isActive = val)
                        : null,
                  ),
                  if (canEditPerms)
                    _buildPermissionEditor(
                      selected: selectedPermissions,
                      callerIsWildcard: actor.isWildcard,
                      setDialogState: setDialogState,
                    )
                  else if (isSelf && !actor.isWildcard)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Only wildcard (*) admins can edit their own permissions.',
                        style: TextStyle(
                          color: AppColors.ivoryMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  if (errorText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorText!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogContext),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.ivoryMuted),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.backgroundDark,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      final trimmedName = nameController.text.trim();
                      final String? nameUpdate =
                          (canEditName && trimmedName != currentName.trim())
                          ? trimmedName
                          : null;
                      final bool? activeUpdate =
                          (canEditActive && isActive != currentActive)
                          ? isActive
                          : null;
                      final nextPerms = selectedPermissions.toList();
                      final List<String>? permsUpdate =
                          (canEditPerms &&
                              !_samePermissionSet(
                                nextPerms,
                                currentPermissions,
                              ))
                          ? nextPerms
                          : null;

                      if (nameUpdate == null &&
                          activeUpdate == null &&
                          permsUpdate == null) {
                        Navigator.pop(dialogContext);
                        return;
                      }

                      setDialogState(() {
                        submitting = true;
                        errorText = null;
                      });
                      final err = await _firebase.updateAdmin(
                        uid: uid,
                        name: nameUpdate,
                        active: activeUpdate,
                        permissions: permsUpdate,
                      );
                      if (!dialogContext.mounted) return;
                      if (err != null) {
                        setDialogState(() {
                          submitting = false;
                          errorText = err;
                        });
                      } else {
                        Navigator.pop(dialogContext);
                        if (!mounted) return;
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(content: Text('Updated admin/$uid')),
                        );
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.backgroundDark,
                      ),
                    )
                  : const Text(
                      'Save',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
  }

  Future<void> _toggleAdminActive({
    required String uid,
    required String name,
    required bool nextActive,
  }) async {
    final err = await _firebase.setAdminActive(uid: uid, active: nextActive);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ??
              (nextActive
                  ? 'Activated "$name" (admin/$uid).'
                  : 'Deactivated "$name" (admin/$uid).'),
        ),
        backgroundColor: err != null ? AppColors.error : null,
      ),
    );
  }

  Future<void> _confirmRemoveAdmin(String uid, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        title: const Text(
          'Remove Admin?',
          style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Remove "$name" (admin/$uid) from the admin registry?',
          style: const TextStyle(color: AppColors.ivory),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.ivoryMuted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final err = await _firebase.removeAdmin(uid);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Removed "$name" from admin registry.'),
        backgroundColor: err != null ? AppColors.error : null,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
      hintStyle: const TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
      filled: true,
      fillColor: AppColors.backgroundDark,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.surfaceDark),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.surfaceDark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.gold),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = _firebase.currentUserId;

    if (currentUid == null || _firebase.isAnonymous) {
      return _buildDeniedScaffold(
        message:
            'Sign in with a registered admin account to open the Admin Panel.',
        uid: currentUid,
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _firebase.streamAdminDoc(currentUid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            backgroundColor: AppColors.backgroundDark,
            appBar: _buildAppBar(),
            body: const Center(
              child: CircularProgressIndicator(color: AppColors.gold),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData || !snapshot.data!.exists) {
          return _buildDeniedScaffold(
            message:
                'Your account is not registered under admin/$currentUid.\nAdd this UID as a document ID under the `admin` collection in Firestore.',
            uid: currentUid,
          );
        }

        final actor = _AdminAccess(
          uid: currentUid,
          data: snapshot.data!.data(),
        );

        if (!actor.isActive) {
          return _buildDeniedScaffold(
            title: 'ADMIN DEACTIVATED',
            message:
                'Your admin account (admin/$currentUid) is currently deactivated.\nAsk an active admin with toggle access to re-enable it.',
            uid: currentUid,
          );
        }

        if (actor.canReadBackends) {
          _ensureBackendCheckTriggered();
        }

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            backgroundColor: AppColors.backgroundDark,
            appBar: AppBar(
              toolbarHeight: 48,
              backgroundColor: AppColors.surfaceDark,
              iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
              title: const Text(
                'ADMIN PANEL',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.4,
                ),
              ),
              actions: [
                if (actor.canReadBackends)
                  IconButton(
                    tooltip: 'Refresh Backend Health',
                    icon: const Icon(Icons.refresh, color: AppColors.gold),
                    onPressed: _checkAllBackends,
                  ),
              ],
              bottom: const TabBar(
                indicatorColor: AppColors.gold,
                labelColor: AppColors.gold,
                unselectedLabelColor: AppColors.ivoryMuted,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
                tabs: [
                  Tab(icon: Icon(Icons.dashboard, size: 18), text: 'Overview'),
                  Tab(icon: Icon(Icons.shield, size: 18), text: 'Registry'),
                  Tab(icon: Icon(Icons.people, size: 18), text: 'Activity'),
                ],
              ),
            ),
            body: SafeArea(
              child: TabBarView(
                children: [
                  _buildOverviewTab(actor),
                  _buildRegistryTab(actor),
                  _buildActivityTab(actor),
                ],
              ),
            ),
            floatingActionButton: actor.canWriteAdmins
                ? FloatingActionButton.extended(
                    backgroundColor: AppColors.gold,
                    foregroundColor: AppColors.backgroundDark,
                    icon: const Icon(Icons.person_add),
                    label: const Text(
                      'Register Admin',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: () => _showRegisterAdminDialog(actor: actor),
                  )
                : null,
          ),
        );
      },
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      toolbarHeight: 48,
      backgroundColor: AppColors.surfaceDark,
      iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
      title: const Text(
        'ADMIN PANEL',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: AppColors.gold,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  Widget _buildDeniedScaffold({
    String title = 'ACCESS RESTRICTED',
    required String message,
    String? uid,
  }) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: _buildAppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            color: AppColors.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.error),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    color: AppColors.error,
                    size: 40,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.ivoryMuted,
                      fontSize: 12,
                    ),
                  ),
                  if (uid != null && uid.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.gold,
                        side: const BorderSide(color: AppColors.gold),
                      ),
                      icon: const Icon(Icons.copy, size: 16),
                      label: Text(
                        'Copy UID: ${uid.length > 16 ? '${uid.substring(0, 16)}...' : uid}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _copyText(uid, 'UID'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPermissionNoticeCard(String permission) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          color: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.surfaceDark),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.gpp_maybe_outlined,
                  color: AppColors.ivoryMuted,
                  size: 36,
                ),
                const SizedBox(height: 10),
                const Text(
                  'PERMISSION REQUIRED',
                  style: TextStyle(
                    color: AppColors.ivory,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Missing permission: $permission',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.ivoryMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewTab(_AdminAccess actor) {
    final metricWidgets = <Widget>[];
    if (actor.canReadAdmins) {
      metricWidgets.add(
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _firebase.streamAdmins(),
            builder: (context, snap) => _metricCard(
              label: 'Admins',
              value: snap.hasData ? '${snap.data!.docs.length}' : '...',
              icon: Icons.shield,
            ),
          ),
        ),
      );
    }
    if (actor.canReadUsers) {
      if (metricWidgets.isNotEmpty) {
        metricWidgets.add(const SizedBox(width: 10));
      }
      metricWidgets.add(
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _firebase.streamAllUsers(limit: 100),
            builder: (context, snap) => _metricCard(
              label: 'Users',
              value: snap.hasData ? '${snap.data!.docs.length}' : '...',
              icon: Icons.people,
            ),
          ),
        ),
      );
    }
    if (actor.canReadMatches) {
      if (metricWidgets.isNotEmpty) {
        metricWidgets.add(const SizedBox(width: 10));
      }
      metricWidgets.add(
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _firebase.streamRecentMatches(limit: 100),
            builder: (context, snap) => _metricCard(
              label: 'Matches',
              value: snap.hasData ? '${snap.data!.docs.length}' : '...',
              icon: Icons.sports_esports,
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        Card(
          color: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.gold, width: 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _copyText(actor.uid, 'Admin UID'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: AppColors.backgroundDark,
                        child: Icon(
                          Icons.admin_panel_settings,
                          color: AppColors.gold,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              actor.name,
                              style: const TextStyle(
                                color: AppColors.ivory,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'admin/${actor.uid}',
                              style: const TextStyle(
                                color: AppColors.ivoryMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _statusBadge(isActive: actor.isActive),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (actor.permissions.isEmpty)
                    const Text(
                      'No permissions assigned yet.',
                      style: TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 11,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: actor.permissions
                          .map((p) => _permissionChip(p))
                          .toList(),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (actor.permissions.isEmpty) ...[
          const SizedBox(height: 12),
          Card(
            color: AppColors.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.gold, width: 0.6),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Your admin/${actor.uid} document has no permissions assigned yet. '
                'Add permissions (or ["*"] for full access) in Firestore or via an admin with permissions.manage.',
                style: const TextStyle(
                  color: AppColors.ivoryMuted,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
        if (metricWidgets.isNotEmpty) ...[
          const SizedBox(height: 20),
          _sectionHeader('COLLECTION COUNTS'),
          const SizedBox(height: 8),
          Row(children: metricWidgets),
        ],
        if (actor.canReadBackends) ...[
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionHeader('3-TIER BACKEND HEALTH'),
              if (_checkingBackends)
                const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.gold,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ..._healthResults.map(
            (res) => Card(
              color: AppColors.surfaceCard,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: res.isUp ? AppColors.success : AppColors.error,
                  width: 0.8,
                ),
              ),
              child: ListTile(
                leading: Icon(
                  res.isUp ? Icons.check_circle : Icons.error_outline,
                  color: res.isUp ? AppColors.success : AppColors.error,
                ),
                title: Text(
                  _backendTierLabel(res.url),
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  res.isUp
                      ? '${res.url}\nStockfish: ${res.stockfishAvailable ? "UP" : "NO"} • Rooms: ${res.activeRooms} • v${res.version}'
                      : '${res.url}\n${res.error ?? "Offline"}',
                  style: const TextStyle(
                    color: AppColors.ivoryMuted,
                    fontSize: 11,
                  ),
                ),
                isThreeLine: true,
                trailing: Text(
                  '${res.latencyMs}ms',
                  style: TextStyle(
                    color: res.isUp ? AppColors.gold : AppColors.error,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRegistryTab(_AdminAccess actor) {
    if (!actor.canReadAdmins) {
      return _buildPermissionNoticeCard(AdminPermissions.adminsRead);
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firebase.streamAdmins(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.gold),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error loading admin registry: ${snapshot.error}',
              style: const TextStyle(color: AppColors.error),
            ),
          );
        }

        final docs = [...(snapshot.data?.docs ?? [])];
        docs.sort((a, b) {
          final nameA = ((a.data()['name'] as String?) ?? a.id).toLowerCase();
          final nameB = ((b.data()['name'] as String?) ?? b.id).toLowerCase();
          return nameA.compareTo(nameB);
        });

        if (docs.isEmpty) {
          return const Center(
            child: Text(
              'No admins registered under admin/{uid}.',
              style: TextStyle(color: AppColors.ivoryMuted),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data();
            final rawName = (data['name'] as String?)?.trim();
            final uid = doc.id;
            final name = (rawName != null && rawName.isNotEmpty)
                ? rawName
                : 'Admin';
            final targetActive = (data['active'] as bool?) ?? true;
            final targetPerms = FirebaseHelper.extractAdminPermissions(data);
            final targetIsWildcard = targetPerms.contains(
              AdminPermissions.allAccess,
            );
            final isSelf = uid == actor.uid;

            final canToggleTarget =
                actor.canToggleAdmins &&
                !isSelf &&
                (!targetIsWildcard || actor.isWildcard);
            final canEditTarget =
                (actor.canWriteAdmins || actor.canManagePermissions) &&
                (!targetIsWildcard || actor.isWildcard);
            final canDeleteTarget =
                actor.canDeleteAdmins &&
                !isSelf &&
                (!targetIsWildcard || actor.isWildcard);

            final previewPerms = targetPerms.take(3).toList();
            final overflowCount = targetPerms.length - previewPerms.length;

            return Card(
              color: AppColors.surfaceCard,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: targetActive
                      ? AppColors.surfaceDark
                      : AppColors.error.withAlpha(110),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.backgroundDark,
                          child: Icon(
                            Icons.shield_outlined,
                            color: targetActive
                                ? AppColors.gold
                                : AppColors.ivoryMuted,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    name,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: targetActive
                                          ? AppColors.ivory
                                          : AppColors.ivoryMuted,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (isSelf) _adminBadge(label: 'YOU'),
                                  _statusBadge(isActive: targetActive),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'admin/$uid',
                                style: const TextStyle(
                                  color: AppColors.ivoryMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Transform.scale(
                          scale: 0.85,
                          child: Switch(
                            activeThumbColor: AppColors.gold,
                            value: targetActive,
                            onChanged: canToggleTarget
                                ? (val) => _toggleAdminActive(
                                    uid: uid,
                                    name: name,
                                    nextActive: val,
                                  )
                                : null,
                          ),
                        ),
                        PopupMenuButton<String>(
                          color: AppColors.surfaceDark,
                          icon: const Icon(
                            Icons.more_vert,
                            color: AppColors.gold,
                          ),
                          onSelected: (value) {
                            if (value == 'copy') {
                              _copyText(uid, 'Admin UID');
                            } else if (value == 'edit') {
                              _showEditAdminDialog(
                                actor: actor,
                                uid: uid,
                                currentName: rawName ?? '',
                                currentActive: targetActive,
                                currentPermissions: targetPerms,
                              );
                            } else if (value == 'delete') {
                              _confirmRemoveAdmin(uid, name);
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'copy',
                              child: Text(
                                'Copy UID',
                                style: TextStyle(color: AppColors.ivory),
                              ),
                            ),
                            if (canEditTarget)
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text(
                                  'Edit Admin',
                                  style: TextStyle(color: AppColors.ivory),
                                ),
                              ),
                            if (canDeleteTarget)
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text(
                                  'Remove Admin',
                                  style: TextStyle(color: AppColors.error),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(left: 50, right: 8),
                      child: targetPerms.isEmpty
                          ? const Text(
                              'Permissions: none ([])',
                              style: TextStyle(
                                color: AppColors.ivoryMuted,
                                fontSize: 10,
                              ),
                            )
                          : Wrap(
                              spacing: 5,
                              runSpacing: 5,
                              children: [
                                ...previewPerms.map(_permissionChip),
                                if (overflowCount > 0)
                                  _permissionChip('+$overflowCount more'),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildActivityTab(_AdminAccess actor) {
    if (!actor.canReadUsers && !actor.canReadMatches) {
      return _buildPermissionNoticeCard(
        '${AdminPermissions.usersRead} or ${AdminPermissions.matchesRead}',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        if (actor.canReadUsers) ...[
          _sectionHeader('REGISTERED USERS'),
          const SizedBox(height: 8),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _firebase.streamAllUsers(limit: 30),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(color: AppColors.gold),
                  ),
                );
              }
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No users found.',
                    style: TextStyle(color: AppColors.ivoryMuted),
                  ),
                );
              }
              return Column(
                children: docs.map((doc) {
                  final data = doc.data();
                  final uid = (data['uid'] ?? doc.id).toString();
                  final name = (data['name'] ?? 'Player').toString();
                  final username = (data['username'] ?? '-').toString();
                  return Card(
                    color: AppColors.surfaceCard,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.person_outline,
                        color: AppColors.gold,
                      ),
                      title: Text(
                        '$name (${username.contains('@') ? username : '@$username'})',
                        style: const TextStyle(
                          color: AppColors.ivory,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        uid,
                        style: const TextStyle(
                          color: AppColors.ivoryMuted,
                          fontSize: 11,
                        ),
                      ),
                      trailing: actor.canWriteAdmins
                          ? IconButton(
                              tooltip: 'Register as Admin',
                              icon: const Icon(
                                Icons.shield_outlined,
                                color: AppColors.gold,
                                size: 20,
                              ),
                              onPressed: () => _showRegisterAdminDialog(
                                actor: actor,
                                initialUid: uid,
                                initialName: name,
                              ),
                            )
                          : null,
                      onTap: () => _copyText(uid, 'User UID'),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 20),
        ],
        if (actor.canReadMatches) ...[
          _sectionHeader('RECENT MATCHES'),
          const SizedBox(height: 8),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _firebase.streamRecentMatches(limit: 20),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(color: AppColors.gold),
                  ),
                );
              }
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No matches recorded yet.',
                    style: TextStyle(color: AppColors.ivoryMuted),
                  ),
                );
              }
              return Column(
                children: docs.map((doc) {
                  final data = doc.data();
                  final white = (data['whitePlayer'] ?? 'White').toString();
                  final black = (data['blackPlayer'] ?? 'Black').toString();
                  final winner = (data['winner'] ?? '-').toString();
                  final reason = (data['reason'] ?? '-').toString();
                  final totalMoves = (data['totalMoves'] ?? 0).toString();
                  final tc = (data['timeControl'] ?? '-').toString();
                  return Card(
                    color: AppColors.surfaceCard,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.sports_esports,
                        color: AppColors.gold,
                      ),
                      title: Text(
                        '$white vs $black',
                        style: const TextStyle(
                          color: AppColors.ivory,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Winner: $winner ($reason) • $totalMoves moves • $tc',
                        style: const TextStyle(
                          color: AppColors.ivoryMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.gold,
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.4,
      ),
    );
  }

  Widget _metricCard({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Card(
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.surfaceDark),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Column(
          children: [
            Icon(icon, color: AppColors.gold, size: 20),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                color: AppColors.ivory,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(color: AppColors.ivoryMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _adminBadge({String label = 'ADMIN'}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.gold.withAlpha(45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.gold),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.gold,
          fontSize: 9,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _statusBadge({required bool isActive}) {
    final color = isActive ? AppColors.success : AppColors.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(38),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color),
      ),
      child: Text(
        isActive ? 'ACTIVE' : 'INACTIVE',
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _permissionChip(String permission) {
    final isWildcard = permission == AdminPermissions.allAccess;
    final color = isWildcard ? AppColors.gold : AppColors.ivoryMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: (isWildcard ? AppColors.gold : AppColors.surfaceDark).withAlpha(
          isWildcard ? 40 : 220,
        ),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isWildcard
              ? AppColors.gold
              : AppColors.ivoryMuted.withAlpha(90),
          width: 0.7,
        ),
      ),
      child: Text(
        isWildcard ? 'FULL (*)' : permission,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: isWildcard ? FontWeight.bold : FontWeight.w500,
        ),
      ),
    );
  }
}
