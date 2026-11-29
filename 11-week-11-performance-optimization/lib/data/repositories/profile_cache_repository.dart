import 'package:dio/dio.dart';

import '../datasources/api_client.dart';
import '../datasources/token_local_data_source.dart';

class ProfileResult {
  const ProfileResult({required this.username, required this.fromCache});

  final String username;
  final bool fromCache;
}

// Cache in-memory untuk data profil minimal, selama halaman/sesi aktif.
class ProfileCacheRepository {
  ProfileCacheRepository(this._dio, this._store);

  final Dio _dio;
  final TokenLocalDataSource _store;
  String? _cachedUsername;
  String? _cachedSessionToken;
  bool _disposed = false;

  Future<ProfileResult> getProfile({
    required void Function(String username) onCached,
  }) async {
    final token = await _store.readAccessToken();
    if (token == null || _disposed) {
      throw StateError('Sesi tidak tersedia.');
    }
    if (_cachedSessionToken != token) {
      _cachedUsername = null;
      _cachedSessionToken = null;
    }
    final cached = _cachedUsername;
    if (cached != null) onCached(cached);

    try {
      final response = await _dio.get<Map<String, dynamic>>('/auth/me');
      final username = response.data?['username'];
      if (username is! String || username.isEmpty) {
        throw const FormatException('Username tidak ditemukan.');
      }
      // Token bisa berubah setelah refresh otomatis.
      final currentToken = await _store.readAccessToken();
      if (currentToken == null || _disposed) {
        throw StateError('Sesi tidak tersedia.');
      }
      _cachedUsername = username;
      _cachedSessionToken = currentToken;
      return ProfileResult(username: username, fromCache: false);
    } on DioException catch (error) {
      final currentToken = await _store.readAccessToken();
      if (!_disposed && cached != null && currentToken == token &&
          isTemporaryNetworkError(error)) {
        return ProfileResult(username: cached, fromCache: true);
      }
      _cachedUsername = null;
      _cachedSessionToken = null;
      rethrow;
    }
  }

  void dispose() {
    _disposed = true;
    _cachedUsername = null;
    _cachedSessionToken = null;
  }
}
