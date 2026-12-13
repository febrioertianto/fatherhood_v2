import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/storage_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/custom_button.dart';

class MasterUserScreen extends StatefulWidget {
  final UserModel currentUser;

  const MasterUserScreen({super.key, required this.currentUser});

  @override
  State<MasterUserScreen> createState() => _MasterUserScreenState();
}

class _MasterUserScreenState extends State<MasterUserScreen> {
  final _storage = StorageService();
  final _firestore = FirestoreService();
  List<UserModel> _users = [];
  String _selectedRoleFilter = 'Semua';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    List<UserModel> list = await _storage.getUsers();

    try {
      final children =
          await _firestore.getChildrenByParent(widget.currentUser.id);
      list = [widget.currentUser, ...children];
      await _storage.saveUsers(list);
    } catch (e) {
      debugPrint('[MasterUser] Firestore load fallback to local: $e');
    }

    if (!mounted) return;
    setState(() {
      _users = list;
      _isLoading = false;
    });
  }

  List<UserModel> get _filteredUsers {
    if (_selectedRoleFilter == 'Semua') return _users;
    return _users
        .where((u) => u.role.toLowerCase() == _selectedRoleFilter.toLowerCase())
        .toList();
  }

  void _showAddEditUserDialog([UserModel? userToEdit]) {
    final isEditing = userToEdit != null;
    final idController = TextEditingController(
        text: userToEdit?.id ?? 'CHILD_${DateTime.now().millisecondsSinceEpoch}');
    final namaController = TextEditingController(text: userToEdit?.nama ?? '');
    final usernameController = TextEditingController(text: userToEdit?.username ?? '');
    final emailController = TextEditingController(text: userToEdit?.email ?? '');
    final passController = TextEditingController(text: userToEdit?.password ?? '');
    final idOrtu1Controller =
        TextEditingController(text: userToEdit?.idOrtu1 ?? widget.currentUser.id);
    final idOrtu2Controller = TextEditingController(text: userToEdit?.idOrtu2 ?? '');
    final usiaController = TextEditingController(text: userToEdit?.usia?.toString() ?? '6');
    String selectedRole = userToEdit?.role ?? 'Anak';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isAnak = selectedRole.toLowerCase() == 'anak';

            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing ? 'Edit Data Pengguna' : 'Tambah Pengguna Baru',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 8),

                    // Role Selector
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Role: Anak')),
                            selected: selectedRole == 'Anak',
                            onSelected: (val) {
                              if (val) setModalState(() => selectedRole = 'Anak');
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Role: Orang Tua')),
                            selected: selectedRole == 'Orang Tua',
                            onSelected: (val) {
                              if (val) setModalState(() => selectedRole = 'Orang Tua');
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // ID & Nama
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: idController,
                            decoration: const InputDecoration(labelText: 'ID User'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 4,
                          child: TextField(
                            controller: namaController,
                            decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Username & Password
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: usernameController,
                            decoration: const InputDecoration(labelText: 'Username'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: passController,
                            decoration: const InputDecoration(labelText: 'Password'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Email
                    TextField(
                      controller: emailController,
                      decoration: const InputDecoration(labelText: 'Email Pengguna'),
                    ),
                    const SizedBox(height: 12),

                    if (isAnak) ...[
                      // Usia
                      TextField(
                        controller: usiaController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Usia Anak (Tahun)',
                          hintText: 'Contoh: 6 atau 8',
                        ),
                      ),
                      const SizedBox(height: 12),

                      // ID Ortu 1 & 2
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: idOrtu1Controller,
                              decoration: const InputDecoration(
                                labelText: 'ID Ortu 1',
                                hintText: 'F0003',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: idOrtu2Controller,
                              decoration: const InputDecoration(
                                labelText: 'ID Ortu 2',
                                hintText: 'F0004',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],

                    const SizedBox(height: 16),
                    CustomGradientButton(
                      text: isEditing ? 'Simpan Perubahan' : 'Tambah Pengguna',
                      icon: Icons.save_rounded,
                      onPressed: () async {
                        final newUser = UserModel(
                          id: idController.text.trim(),
                          nama: namaController.text.trim(),
                          username: usernameController.text.trim(),
                          email: emailController.text.trim(),
                          password: passController.text.trim(),
                          role: selectedRole,
                          usia: isAnak ? int.tryParse(usiaController.text.trim()) : null,
                          idOrtu1: isAnak && idOrtu1Controller.text.isNotEmpty
                              ? idOrtu1Controller.text.trim()
                              : null,
                          idOrtu2: isAnak && idOrtu2Controller.text.isNotEmpty
                              ? idOrtu2Controller.text.trim()
                              : null,
                        );

                        try {
                          if (newUser.isAnak) {
                            await _firestore.saveChildProfile(
                              newUser,
                              parentUid: newUser.idOrtu1 ?? widget.currentUser.id,
                            );
                          } else {
                            await _firestore.saveUserProfile(newUser);
                          }
                        } catch (e) {
                          debugPrint('[MasterUser] Firestore save error: $e');
                        }

                        if (isEditing) {
                          await _storage.updateUser(newUser);
                        } else {
                          await _storage.addUser(newUser);
                        }

                        if (!mounted) return;
                        Navigator.pop(ctx);
                        _loadUsers();
                      },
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

  void _deleteUserConfirm(UserModel user) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Pengguna?'),
        content: Text('Apakah Anda yakin ingin menghapus user ${user.nama} (@${user.username})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.gradePoor),
            onPressed: () async {
              try {
                await _firestore.deleteUserProfile(user.id);
              } catch (e) {
                debugPrint('[MasterUser] Firestore delete error: $e');
              }
              await _storage.deleteUser(user.id);
              if (!mounted) return;
              Navigator.pop(ctx);
              _loadUsers();
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: () => _showAddEditUserDialog(),
        icon: const Icon(Icons.person_add_rounded, color: Colors.white),
        label: const Text('Tambah User', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(
              children: [
                // Filter Tabs Bar
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    children: [
                      const Text(
                        'Filter Role:',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(width: 12),
                      Wrap(
                        spacing: 8,
                        children: ['Semua', 'Anak', 'Orang Tua'].map((role) {
                          final isSelected = _selectedRoleFilter == role;
                          return ChoiceChip(
                            label: Text(role),
                            selected: isSelected,
                            selectedColor: AppColors.primaryLight,
                            labelStyle: TextStyle(
                              color: isSelected ? AppColors.primary : AppColors.textSecondary,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 12,
                            ),
                            onSelected: (val) {
                              if (val) setState(() => _selectedRoleFilter = role);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),

                // Users List
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    itemCount: _filteredUsers.length,
                    itemBuilder: (context, index) {
                      final u = _filteredUsers[index];
                      final isAnak = u.isAnak;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: isAnak
                                      ? AppColors.accentYellow.withOpacity(0.18)
                                      : AppColors.primary.withOpacity(0.15),
                                  child: Text(
                                    isAnak ? '👦' : '👨',
                                    style: const TextStyle(fontSize: 22),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            u.nama,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.primaryLight,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              u.id,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        '@${u.username} • ${u.email}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isAnak
                                        ? AppColors.accentYellow.withOpacity(0.2)
                                        : AppColors.primary.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    u.role,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isAnak ? const Color(0xFFB45309) : AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (isAnak)
                                      Text(
                                        'Usia: ${u.usia ?? '-'} Tahun • Id Ortu: ${u.idOrtu1 ?? '-'} / ${u.idOrtu2 ?? '-'}',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                      )
                                    else
                                      const Text(
                                        'Role: Administrator Orang Tua',
                                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                      ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Password: ${u.password}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textMuted,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primary),
                                      tooltip: 'Edit',
                                      onPressed: () => _showAddEditUserDialog(u),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.gradePoor),
                                      tooltip: 'Hapus',
                                      onPressed: () => _deleteUserConfirm(u),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (isAnak) ...[
                              const Divider(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          '🔒 Kunci Anti-Uninstall (HP Anak)',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          u.antiUninstallLocked
                                              ? 'Aktif — Aplikasi tidak bisa dihapus oleh anak'
                                              : 'Nonaktif — Aplikasi diizinkan untuk dihapus',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: u.antiUninstallLocked,
                                    activeColor: AppColors.primary,
                                    onChanged: (val) async {
                                      final updated = u.copyWith(antiUninstallLocked: val);
                                      setState(() {
                                        final idx = _users.indexWhere((x) => x.id == u.id);
                                        if (idx != -1) _users[idx] = updated;
                                      });
                                      try {
                                        await _firestore.setChildAntiUninstallLock(u.id, val);
                                      } catch (e) {
                                        debugPrint('[MasterUser] Toggle antiUninstall error: $e');
                                      }
                                      await _storage.updateUser(updated);
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(val
                                              ? '🔒 Kunci Anti-Uninstall diaktifkan untuk ${u.nama}'
                                              : '🔓 Kunci Anti-Uninstall dibuka — Fatherhood di HP ${u.nama} kini bisa di-uninstall'),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
