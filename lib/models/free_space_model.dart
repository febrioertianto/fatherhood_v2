class FreeSpaceRequestModel {
  final String id;
  final String childId;
  final String childUsername;
  final String childName;
  final String parentUsername;
  final String parentEmail;
  final String otpCode; // 4-digit string
  final DateTime createdAt;
  final DateTime expiresAt; // 2 minutes from createdAt
  final int? durationMinutes; // Set by parent (e.g. 15, 30, 60 mins)
  final bool isApproved; // Approved by parent
  final bool isUsed; // Claimed by child

  FreeSpaceRequestModel({
    required this.id,
    required this.childId,
    required this.childUsername,
    required this.childName,
    required this.parentUsername,
    required this.parentEmail,
    required this.otpCode,
    required this.createdAt,
    required this.expiresAt,
    this.durationMinutes,
    this.isApproved = false,
    this.isUsed = false,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  String get statusDisplay {
    if (isUsed) return 'Sudah Digunakan';
    if (isExpired && !isApproved) return 'Kadaluarsa';
    if (isApproved) return 'Disetujui Orang Tua (${durationMinutes ?? 0} Menit)';
    return 'Menunggu Persetujuan Orang Tua';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'childId': childId,
      'childUsername': childUsername,
      'childName': childName,
      'parentUsername': parentUsername,
      'parentEmail': parentEmail,
      'otpCode': otpCode,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'durationMinutes': durationMinutes,
      'isApproved': isApproved,
      'isUsed': isUsed,
    };
  }

  factory FreeSpaceRequestModel.fromMap(Map<String, dynamic> map) {
    return FreeSpaceRequestModel(
      id: map['id'] ?? '',
      childId: map['childId'] ?? '',
      childUsername: map['childUsername'] ?? '',
      childName: map['childName'] ?? '',
      parentUsername: map['parentUsername'] ?? '',
      parentEmail: map['parentEmail'] ?? '',
      otpCode: map['otpCode'] ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] ?? '') ?? DateTime.now(),
      expiresAt: DateTime.tryParse(map['expiresAt'] ?? '') ??
          DateTime.now().add(const Duration(minutes: 2)),
      durationMinutes: (map['durationMinutes'] as num?)?.toInt(),
      isApproved: map['isApproved'] ?? false,
      isUsed: map['isUsed'] ?? false,
    );
  }

  FreeSpaceRequestModel copyWith({
    String? id,
    String? childId,
    String? childUsername,
    String? childName,
    String? parentUsername,
    String? parentEmail,
    String? otpCode,
    DateTime? createdAt,
    DateTime? expiresAt,
    int? durationMinutes,
    bool? isApproved,
    bool? isUsed,
  }) {
    return FreeSpaceRequestModel(
      id: id ?? this.id,
      childId: childId ?? this.childId,
      childUsername: childUsername ?? this.childUsername,
      childName: childName ?? this.childName,
      parentUsername: parentUsername ?? this.parentUsername,
      parentEmail: parentEmail ?? this.parentEmail,
      otpCode: otpCode ?? this.otpCode,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      isApproved: isApproved ?? this.isApproved,
      isUsed: isUsed ?? this.isUsed,
    );
  }

  factory FreeSpaceRequestModel.empty() {
    return FreeSpaceRequestModel(
      id: '',
      childId: '',
      childUsername: '',
      childName: '',
      parentUsername: '',
      parentEmail: '',
      otpCode: '',
      createdAt: DateTime.now(),
      expiresAt: DateTime.now(),
      isApproved: false,
      isUsed: false,
    );
  }
}
