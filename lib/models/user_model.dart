class UserModel {
  final String id;
  final String nama;
  final String username;
  final String? idOrtu1;
  final String? idOrtu2;
  final String email;
  final String role; // "Anak" or "Orang Tua"
  final String password;
  final int? usia; // For role "Anak"
  final bool antiUninstallLocked; // Controlled by parent via Firestore

  UserModel({
    required this.id,
    required this.nama,
    required this.username,
    this.idOrtu1,
    this.idOrtu2,
    required this.email,
    required this.role,
    required this.password,
    this.usia,
    this.antiUninstallLocked = true,
  });

  bool get isAnak => role.toLowerCase() == 'anak';
  bool get isOrangTua => role.toLowerCase() == 'orang tua';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nama': nama,
      'username': username,
      'idOrtu1': idOrtu1,
      'idOrtu2': idOrtu2,
      'email': email,
      'role': role,
      'password': password,
      'usia': usia,
      'antiUninstallLocked': antiUninstallLocked,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] ?? '',
      nama: map['nama'] ?? '',
      username: map['username'] ?? '',
      idOrtu1: map['idOrtu1'],
      idOrtu2: map['idOrtu2'],
      email: map['email'] ?? '',
      role: map['role'] ?? 'Anak',
      password: map['password'] ?? '',
      usia: map['usia'] != null ? (map['usia'] as num).toInt() : null,
      antiUninstallLocked: map['antiUninstallLocked'] ?? true,
    );
  }

  UserModel copyWith({
    String? id,
    String? nama,
    String? username,
    String? idOrtu1,
    String? idOrtu2,
    String? email,
    String? role,
    String? password,
    int? usia,
    bool? antiUninstallLocked,
  }) {
    return UserModel(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      username: username ?? this.username,
      idOrtu1: idOrtu1 ?? this.idOrtu1,
      idOrtu2: idOrtu2 ?? this.idOrtu2,
      email: email ?? this.email,
      role: role ?? this.role,
      password: password ?? this.password,
      usia: usia ?? this.usia,
      antiUninstallLocked: antiUninstallLocked ?? this.antiUninstallLocked,
    );
  }
}
