import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stores Supabase's persisted session and the installation identity in the
/// operating system's secure storage rather than SharedPreferences.
class PaxiSecureStorage extends LocalStorage {
  PaxiSecureStorage() : _storage = const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _deviceIdentityKey = 'paxi.device.installation.v1';

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() =>
      _storage.read(key: supabasePersistSessionKey);

  @override
  Future<bool> hasAccessToken() =>
      _storage.containsKey(key: supabasePersistSessionKey);

  @override
  Future<void> persistSession(String persistSessionString) => _storage.write(
    key: supabasePersistSessionKey,
    value: persistSessionString,
  );

  @override
  Future<void> removePersistedSession() =>
      _storage.delete(key: supabasePersistSessionKey);

  Future<String> getOrCreateDeviceId() async {
    final existing = await _storage.read(key: _deviceIdentityKey);
    if (existing != null && existing.length >= 24) return existing;

    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    // RFC 4122 version 4 UUID bits.
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((value) => value.toRadixString(16).padLeft(2, '0'));
    final joined = hex.join();
    final deviceId =
        '${joined.substring(0, 8)}-'
        '${joined.substring(8, 12)}-'
        '${joined.substring(12, 16)}-'
        '${joined.substring(16, 20)}-'
        '${joined.substring(20)}';
    await _storage.write(key: _deviceIdentityKey, value: deviceId);
    return deviceId;
  }
}
