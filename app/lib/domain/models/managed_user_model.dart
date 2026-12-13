import 'user_role.dart';

class ManagedUserModel {
  const ManagedUserModel({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.isActive,
    required this.mustChangePassword,
    required this.hasPin,
    required this.createdAt,
  });

  final String id;
  final String username;
  final String fullName;
  final UserRole role;
  final bool isActive;
  final bool mustChangePassword;
  final bool hasPin;
  final String createdAt;

  factory ManagedUserModel.fromJson(Map<String, dynamic> json) {
    return ManagedUserModel(
      id: json['id'] as String,
      username: json['username'] as String,
      fullName: json['fullName'] as String,
      role: UserRole.fromApi(json['role'] as String),
      isActive: json['isActive'] as bool? ?? true,
      mustChangePassword: json['mustChangePassword'] as bool? ?? false,
      hasPin: json['hasPin'] as bool? ?? false,
      createdAt: json['createdAt'] as String,
    );
  }
}
