import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// The user's account, stored only on this device.
///
/// The password itself is never saved: only a random salt and a hash, from
/// which the password cannot be read back.
class UserAccount {
  const UserAccount({required this.name, required this.email, required this.salt, required this.passwordHash});

  final String name;
  final String email;
  final String salt;
  final String passwordHash;

  factory UserAccount.create({required String name, required String email, required String password}) {
    final random = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => random.nextInt(256)));
    return UserAccount(
      name: name.trim(),
      email: normalizeEmail(email),
      salt: salt,
      passwordHash: _hash(password, salt),
    );
  }

  bool matches(String email, String password) =>
      normalizeEmail(email) == this.email && _hash(password, salt) == passwordHash;

  static String normalizeEmail(String email) => email.trim().toLowerCase();

  /// Salted SHA-256, repeated many times so guessing passwords is slow.
  static String _hash(String password, String salt) {
    final key = utf8.encode('$salt:$password');
    var digest = sha256.convert(key).bytes;
    for (var i = 0; i < 5000; i++) {
      digest = sha256.convert([...digest, ...key]).bytes;
    }
    return base64Encode(digest);
  }

  factory UserAccount.fromJson(Map<String, dynamic> json) => UserAccount(
    name: json['name'] as String,
    email: json['email'] as String,
    salt: json['salt'] as String,
    passwordHash: json['passwordHash'] as String,
  );

  Map<String, dynamic> toJson() => {'name': name, 'email': email, 'salt': salt, 'passwordHash': passwordHash};
}
