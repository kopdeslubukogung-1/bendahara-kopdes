import 'user_role.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.mustChangePassword,
    required this.hasPin,
  });

  final String id;
  final String username;
  final String fullName;
  final UserRole role;
  final bool mustChangePassword;
  final bool hasPin;

  bool get needsInitialPinSetup => role.requiresPin && !hasPin;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as String,
      username: json['username'] as String,
      fullName: json['fullName'] as String,
      role: UserRole.fromApi(json['role'] as String),
      mustChangePassword: json['mustChangePassword'] as bool? ?? false,
      hasPin: json['hasPin'] as bool? ?? false,
    );
  }

  AuthUser copyWith({
    String? fullName,
    bool? mustChangePassword,
    bool? hasPin,
  }) {
    return AuthUser(
      id: id,
      username: username,
      fullName: fullName ?? this.fullName,
      role: role,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      hasPin: hasPin ?? this.hasPin,
    );
  }
}

class UserSessionItem {
  const UserSessionItem({
    required this.id,
    required this.deviceName,
    required this.platform,
    required this.ipAddress,
    required this.lastUsedAt,
    required this.expiresAt,
    required this.createdAt,
    required this.isCurrent,
  });

  final String id;
  final String? deviceName;
  final String? platform;
  final String? ipAddress;
  final String lastUsedAt;
  final String expiresAt;
  final String createdAt;
  final bool isCurrent;

  factory UserSessionItem.fromJson(Map<String, dynamic> json) {
    return UserSessionItem(
      id: json['id'] as String,
      deviceName: json['deviceName'] as String?,
      platform: json['platform'] as String?,
      ipAddress: json['ipAddress'] as String?,
      lastUsedAt: json['lastUsedAt'] as String,
      expiresAt: json['expiresAt'] as String,
      createdAt: json['createdAt'] as String,
      isCurrent: json['isCurrent'] as bool? ?? false,
    );
  }
}
