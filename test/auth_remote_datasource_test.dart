import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skillverse_app/core/errors/app_exception.dart';
import 'package:skillverse_app/core/network/api_client.dart';
import 'package:skillverse_app/core/network/api_config.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'package:skillverse_app/core/storage/storage_keys.dart';
import 'package:skillverse_app/features/authentication/data/datasources/remote/auth_remote_datasource.dart';

void main() {
  test(
    'login and session use exact backend routes /auth/login and /session',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.create();
      final requests = <http.Request>[];
      final client = ApiClient(
        config: const ApiConfig(baseUrl: 'https://example.test/api/v1'),
        storage: storage,
        httpClient: MockClient((request) async {
          requests.add(request);
          final path = request.url.path;
          if (path.endsWith('/auth/login')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'access-token',
                  'refreshToken': 'refresh-token',
                  'tokenType': 'Bearer',
                  'expiresIn': 2592000,
                  'client': {
                    'id': 42,
                    'email': 'ada@example.com',
                    'username': 'Ada',
                  },
                },
              }),
              200,
            );
          }
          if (path.endsWith('/session')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 42,
                  'email': 'ada@example.com',
                  'username': 'Ada',
                },
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'data': <String, dynamic>{}}), 200);
        }),
      );
      final datasource = AuthRemoteDatasource(
        apiClient: client,
        storage: storage,
      );

      final user = await datasource.login(
        email: ' ada@example.com ',
        password: 'password123',
      );
      final sessionUser = await datasource.getUserById(user.id);

      expect(requests.map((request) => request.url.path), [
        '/api/v1/auth/login',
        '/api/v1/session',
      ]);
      expect(jsonDecode(requests[0].body), {
        'email': 'ada@example.com',
        'password': 'password123',
      });
      expect(user.id, '42');
      expect(user.displayName, 'Ada');
      expect(sessionUser?.id, '42');
      expect(storage.getString(StorageKeys.authToken), 'access-token');
      expect(storage.getString(StorageKeys.refreshToken), 'refresh-token');

      client.close();
    },
  );

  test(
    'loginWithGoogle posts idToken to /auth/google and persists tokens',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.create();
      final requests = <http.Request>[];
      final client = ApiClient(
        config: const ApiConfig(baseUrl: 'https://example.test/api/v1'),
        storage: storage,
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/auth/google')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'google-access-token',
                  'refreshToken': 'google-refresh-token',
                  'tokenType': 'Bearer',
                  'expiresIn': 2592000,
                  'client': {
                    'id': 99,
                    'email': 'student@gmail.com',
                    'username': 'Student Name',
                  },
                },
              }),
              201,
            );
          }
          return http.Response(jsonEncode({'data': <String, dynamic>{}}), 200);
        }),
      );
      final datasource = AuthRemoteDatasource(
        apiClient: client,
        storage: storage,
      );

      final user = await datasource.loginWithGoogle(idToken: ' google-id-tok ');

      expect(requests.map((r) => r.url.path), ['/api/v1/auth/google']);
      expect(jsonDecode(requests[0].body), {'idToken': 'google-id-tok'});
      expect(user.id, '99');
      expect(user.email, 'student@gmail.com');
      expect(user.displayName, 'Student Name');
      expect(storage.getString(StorageKeys.authToken), 'google-access-token');
      expect(
        storage.getString(StorageKeys.refreshToken),
        'google-refresh-token',
      );

      client.close();
    },
  );

  test(
    'loginWithGoogle 401 does not trigger /auth/refresh even with stale refresh token',
    () async {
      SharedPreferences.setMockInitialValues({
        StorageKeys.refreshToken: 'stale-refresh-token',
      });
      final storage = await LocalStorageService.create();
      final requests = <http.Request>[];
      final client = ApiClient(
        config: const ApiConfig(baseUrl: 'https://example.test/api/v1'),
        storage: storage,
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'invalid or expired google id token',
            }),
            401,
          );
        }),
      );
      final datasource = AuthRemoteDatasource(
        apiClient: client,
        storage: storage,
      );

      await expectLater(
        () => datasource.loginWithGoogle(idToken: 'bad-token'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'invalid or expired google id token',
          ),
        ),
      );
      expect(requests.map((r) => r.url.path), ['/api/v1/auth/google']);

      client.close();
    },
  );

  test(
    'signUp posts displayName, email, password to /auth/signup and persists tokens',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.create();
      final requests = <http.Request>[];
      final client = ApiClient(
        config: const ApiConfig(baseUrl: 'https://example.test/api/v1'),
        storage: storage,
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/auth/signup')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'signup-access-token',
                  'refreshToken': 'signup-refresh-token',
                  'tokenType': 'Bearer',
                  'expiresIn': 2592000,
                  'client': {
                    'id': 101,
                    'email': 'new@example.com',
                    'username': 'New Learner',
                  },
                },
              }),
              201,
            );
          }
          return http.Response(jsonEncode({'data': <String, dynamic>{}}), 200);
        }),
      );
      final datasource = AuthRemoteDatasource(
        apiClient: client,
        storage: storage,
      );

      final user = await datasource.signUp(
        displayName: ' New Learner ',
        email: ' new@example.com ',
        password: 'password123',
      );

      expect(requests.map((r) => r.url.path), ['/api/v1/auth/signup']);
      expect(jsonDecode(requests[0].body), {
        'displayName': 'New Learner',
        'email': 'new@example.com',
        'password': 'password123',
      });
      expect(user.id, '101');
      expect(user.email, 'new@example.com');
      expect(user.displayName, 'New Learner');
      expect(storage.getString(StorageKeys.authToken), 'signup-access-token');
      expect(
        storage.getString(StorageKeys.refreshToken),
        'signup-refresh-token',
      );

      client.close();
    },
  );
}
