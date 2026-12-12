class PaxiProfile {
  const PaxiProfile({
    required this.id,
    required this.userId,
    required this.role,
    this.displayName,
    this.avatarUrl,
    this.phone,
    this.phoneVerified = false,
  });

  final String id;
  final String userId;
  final String role;
  final String? displayName;
  final String? avatarUrl;
  final String? phone;
  final bool phoneVerified;

  factory PaxiProfile.fromJson(Map<String, dynamic> json) {
    return PaxiProfile(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      role: (json['role'] as String?) ?? 'user',
      displayName: json['display_name'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      phone: json['phone'] as String?,
      phoneVerified: json['phone_verified'] == true,
    );
  }
}
