import 'dart:convert';

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.expiresAt,
    required this.userId,
    required this.shopId,
    required this.displayName,
    required this.phone,
    this.shopName = 'Grocery Shop',
  });

  final String accessToken;
  final DateTime expiresAt;
  final String userId;
  final String shopId;
  final String displayName;
  final String phone;
  final String shopName;

  bool get isExpired => !expiresAt.isAfter(DateTime.now());

  String toJson() => jsonEncode({
    'accessToken': accessToken,
    'expiresAt': expiresAt.toIso8601String(),
    'userId': userId,
    'shopId': shopId,
    'displayName': displayName,
    'phone': phone,
    'shopName': shopName,
  });

  factory AuthSession.fromJson(String value) {
    final decoded = jsonDecode(value);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Saved sign-in data is invalid.');
    }

    final expiry = decoded['expiresAt'];
    final expiresAt = expiry is String ? DateTime.tryParse(expiry) : null;
    final fields = [
      decoded['accessToken'],
      decoded['userId'],
      decoded['shopId'],
      decoded['displayName'],
      decoded['phone'],
    ];
    if (expiresAt == null ||
        fields.any((field) => field is! String || field.isEmpty)) {
      throw const FormatException('Saved sign-in data is invalid.');
    }

    return AuthSession(
      accessToken: fields[0] as String,
      expiresAt: expiresAt,
      userId: fields[1] as String,
      shopId: fields[2] as String,
      displayName: fields[3] as String,
      phone: fields[4] as String,
      shopName: decoded['shopName'] is String
          ? decoded['shopName'] as String
          : 'Grocery Shop',
    );
  }
}
