import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/network_providers.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/auth_datasource.dart';
import '../../data/datasources/remote/auth_remote_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

const String _envGoogleWebClientId = String.fromEnvironment(
  'GOOGLE_WEB_CLIENT_ID',
);
const String _defaultGoogleWebClientId =
    '110012920462-qm18b0p97rghiifu14jmqp5go90jhtdv.apps.googleusercontent.com';

/// Abstraction over native Google Sign-In so tests can stub ID token retrieval.
abstract class GoogleOAuthClient {
  Future<String?> requestIdToken();
  Future<void> signOut();
}

class NativeGoogleOAuthClient implements GoogleOAuthClient {
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    final envId = _envGoogleWebClientId.trim();
    final webClientId = envId.isNotEmpty ? envId : _defaultGoogleWebClientId;
    await GoogleSignIn.instance.initialize(serverClientId: webClientId);
    _initialized = true;
  }

  @override
  Future<String?> requestIdToken() async {
    await _ensureInitialized();
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const AuthException(
        'Google Sign-In is not supported on this platform build.',
        'google-unsupported-platform',
      );
    }
    // Clear any stale/stuck Android Credential Manager state before prompting,
    // which prevents `[16] Account reauth failed` after backend logouts or restarts.
    await _signOutQuietly();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(
          'Google did not return an ID token. Check your Web Client ID.',
          'missing-google-id-token',
        );
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      await _signOutQuietly();
      final desc = (e.description ?? '').trim();
      final isPlainUserCancel =
          e.code == GoogleSignInExceptionCode.canceled &&
          (desc.isEmpty ||
              (desc.toLowerCase().contains('cancel') &&
                  !desc.contains('[') &&
                  !desc.toLowerCase().contains('developer') &&
                  !desc.toLowerCase().contains('config')));
      if (isPlainUserCancel) {
        return null;
      }
      throw AuthException(
        desc.isNotEmpty
            ? 'Google Sign-In failed (${e.code.name}): $desc'
            : 'Google Sign-In failed (${e.code.name}).',
        'google-sign-in-failed',
      );
    }
  }

  Future<void> _signOutQuietly() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Best effort: local session cleanup still proceeds.
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Best effort: local session cleanup still proceeds.
    }
  }
}

final googleOAuthClientProvider = Provider<GoogleOAuthClient>((ref) {
  return NativeGoogleOAuthClient();
});

final authDatasourceProvider = Provider<AuthDatasource>((ref) {
  return AuthRemoteDatasource(
    apiClient: ref.watch(apiClientProvider),
    storage: ref.watch(localStorageServiceProvider),
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    ref.watch(authDatasourceProvider),
    ref.watch(localStorageServiceProvider),
  );
});

class AuthController extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() {
    return ref.watch(authRepositoryProvider).getCurrentUser();
  }

  Future<void> login({required String email, required String password}) async {
    state = const AsyncValue<AppUser?>.loading().copyWithPrevious(state);
    state = await AsyncValue.guard(
      () => ref
          .read(authRepositoryProvider)
          .login(email: email, password: password),
    );
  }

  Future<void> loginWithGoogle() async {
    final previous = state;
    state = const AsyncValue<AppUser?>.loading().copyWithPrevious(state);
    try {
      final idToken = await ref
          .read(googleOAuthClientProvider)
          .requestIdToken();
      if (idToken == null) {
        state = previous.hasValue
            ? previous
            : const AsyncValue<AppUser?>.data(null);
        return;
      }
      final user = await ref
          .read(authRepositoryProvider)
          .loginWithGoogle(idToken: idToken);
      state = AsyncValue.data(user);
    } catch (error, stackTrace) {
      await ref.read(googleOAuthClientProvider).signOut();
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    state = const AsyncValue<AppUser?>.loading().copyWithPrevious(state);
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .signUp(
            email: email,
            password: password,
            displayName: displayName,
          );
      state = AsyncValue.data(user);
      return true;
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
      return false;
    }
  }

  Future<void> logout() async {
    await ref.read(googleOAuthClientProvider).signOut();
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncValue.data(null);
  }

  /// Changes the display name. If the server rejects it (e.g. the name is
  /// already taken) the signed-in user is left exactly as it was and the
  /// error is rethrown for the caller to show; it must never log the user out.
  Future<void> updateDisplayName(String displayName) async {
    final previous = state;
    state = const AsyncValue<AppUser?>.loading().copyWithPrevious(state);
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .updateDisplayName(displayName);
      state = AsyncValue.data(user);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }
}

final authControllerProvider = AsyncNotifierProvider<AuthController, AppUser?>(
  AuthController.new,
);
