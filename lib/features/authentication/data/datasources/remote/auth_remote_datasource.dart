import 'dart:developer' as developer;

import 'package:skillverse_app/core/errors/app_exception.dart';
import 'package:skillverse_app/core/network/api_client.dart';
import 'package:skillverse_app/core/network/api_endpoints.dart';
import 'package:skillverse_app/core/network/dtos/auth_dtos.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'package:skillverse_app/core/storage/storage_keys.dart';
import '../../models/user_model.dart';
import '../auth_datasource.dart';

class AuthRemoteDatasource implements AuthDatasource {
  final ApiClient _apiClient;
  final LocalStorageService _storage;

  AuthRemoteDatasource({
    required ApiClient apiClient,
    required LocalStorageService storage,
  }) : _apiClient = apiClient,
       _storage = storage;

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    try {
      final requestDto = LoginRequestDto(email: email, password: password);
      final response = await _apiClient.post(
        ApiEndpoints.login,
        body: requestDto.toJson(),
      );

      if (response is Map<String, dynamic>) {
        return await _persistLoginResponse(response, fallbackEmail: email);
      }
    } on NetworkException catch (e) {
      developer.log('Backend unreachable ($e)', name: 'AuthRemote');
      rethrow;
    }

    throw const AuthException(
      'Invalid response from authentication server.',
      'invalid-response',
    );
  }

  @override
  Future<UserModel> loginWithGoogle({required String idToken}) async {
    try {
      final requestDto = GoogleLoginRequestDto(idToken: idToken);
      final response = await _apiClient.post(
        ApiEndpoints.oauthGoogle,
        body: requestDto.toJson(),
      );

      if (response is Map<String, dynamic>) {
        return await _persistLoginResponse(response);
      }
    } on NetworkException catch (e) {
      developer.log('Backend unreachable ($e)', name: 'AuthRemote');
      rethrow;
    }

    throw const AuthException(
      'Invalid response from authentication server.',
      'invalid-response',
    );
  }

  Future<UserModel> _persistLoginResponse(
    Map<String, dynamic> response, {
    String fallbackEmail = '',
  }) async {
    final resDto = LoginSuccessResponseDto.fromJson(response);

    if (resDto.accessToken.isEmpty) {
      throw const AuthException(
        'Authentication server did not return an access token.',
        'missing-access-token',
      );
    }
    await _storage.setString(StorageKeys.authToken, resDto.accessToken);
    if (resDto.refreshToken.isNotEmpty) {
      await _storage.setString(StorageKeys.refreshToken, resDto.refreshToken);
    }

    final clientId = resDto.client?.id.isNotEmpty == true
        ? resDto.client!.id
        : '1';
    final clientEmail = resDto.client?.email.isNotEmpty == true
        ? resDto.client!.email
        : fallbackEmail;
    final clientName = resDto.client?.username.isNotEmpty == true
        ? resDto.client!.username
        : (clientEmail.contains('@') ? clientEmail.split('@').first : 'Player');

    await _storage.setString(StorageKeys.currentUserId, clientId);

    return UserModel(
      id: clientId,
      email: clientEmail,
      displayName: clientName,
    );
  }

  @override
  Future<UserModel> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final requestDto = SignupRequestDto(
        displayName: displayName,
        email: email,
        password: password,
      );
      final response = await _apiClient.post(
        ApiEndpoints.signup,
        body: requestDto.toJson(),
      );

      if (response is Map<String, dynamic>) {
        return await _persistLoginResponse(response, fallbackEmail: email);
      }
    } on NetworkException catch (e) {
      developer.log('Backend unreachable ($e)', name: 'AuthRemote');
      rethrow;
    }

    throw const AuthException(
      'Invalid response from authentication server.',
      'invalid-response',
    );
  }

  @override
  Future<UserModel?> getUserById(String id) async {
    final token = _storage.getString(StorageKeys.authToken);
    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final response = await _apiClient.get(ApiEndpoints.session);
      if (response is Map<String, dynamic>) {
        final clientDto = AuthClientDto.fromJson(response);
        final clientId = clientDto.id.isNotEmpty ? clientDto.id : id;
        final clientEmail = clientDto.email;
        final clientName = clientDto.username.isNotEmpty
            ? clientDto.username
            : clientEmail.split('@').first;

        return UserModel(
          id: clientId,
          email: clientEmail,
          displayName: clientName,
        );
      }
    } on AuthException {
      await _storage.remove(StorageKeys.authToken);
      await _storage.remove(StorageKeys.refreshToken);
      await _storage.remove(StorageKeys.currentUserId);
      return null;
    } catch (e) {
      developer.log(
        'Failed to fetch user session from backend: $e',
        name: 'AuthRemote',
      );
      return null;
    }

    return null;
  }

  @override
  Future<void> logout() async {
    final refreshToken = _storage.getString(StorageKeys.refreshToken);
    await _apiClient.post(
      ApiEndpoints.logout,
      body: refreshToken == null ? null : {'refreshToken': refreshToken},
    );
  }

  @override
  Future<UserModel> updateDisplayName({
    required String userId,
    required String displayName,
  }) async {
    await _apiClient.put(
      ApiEndpoints.profile,
      body: {'name': displayName.trim()},
    );
    final user = await getUserById(userId);
    if (user == null) {
      throw const AuthException(
        'Unable to reload the updated user profile.',
        'profile-refresh-failed',
      );
    }
    return UserModel(
      id: user.id,
      email: user.email,
      displayName: displayName.trim(),
    );
  }
}
