import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_config.dart';
import 'auth_remote_data_source.dart';
import 'token_local_data_source.dart';

// Hanya kegagalan sementara yang boleh dicoba kembali.
bool isTemporaryNetworkError(DioException error) {
  final status = error.response?.statusCode;

  return error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.sendTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      error.type == DioExceptionType.connectionError ||
      status == 408 ||
      status == 500 ||
      status == 502 ||
      status == 503 ||
      status == 504;
}

Dio buildApiClient(
  TokenLocalDataSource store,
  AuthRemoteDataSource auth, {
  void Function()? onSessionExpired,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );

  const retryDelays = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 5),
  ];

  // Menghapus token ketika sesi tidak dapat diperbarui.
  Future<void> expireSession() async {
    try {
      await store.clear();
      onSessionExpired?.call();
    } catch (_) {
      // Tetap teruskan error agar request tidak menggantung.
    }
  }

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        try {
          final access = await store.readAccessToken();

          if (access != null) {
            options.headers['Authorization'] = 'Bearer $access';
          } else {
            options.headers.remove('Authorization');
          }

          options.extra['networkStopwatch'] = Stopwatch()..start();

          debugPrint('[API] ${options.method} ${options.uri.path}');

          handler.next(options);
        } catch (error) {
          handler.reject(
            DioException(
              requestOptions: options,
              error: error,
            ),
          );
        }
      },

      onResponse: (response, handler) {
        final timer =
            response.requestOptions.extra['networkStopwatch'];

        final elapsed = timer is Stopwatch
            ? '${timer.elapsedMilliseconds} ms'
            : '-';

        debugPrint(
          '[API] ${response.statusCode} '
          '${response.requestOptions.uri.path} ($elapsed)',
        );

        handler.next(response);
      },

      onError: (error, handler) async {
        final request = error.requestOptions;

        debugPrint(
          '[API ERROR] ${request.method} ${request.uri.path} '
          '${error.response?.statusCode ?? error.type.name}',
        );

        // Refresh token otomatis ketika mendapatkan HTTP 401.
        if (error.response?.statusCode == 401 &&
            request.extra['retried'] != true) {
          try {
            final refresh = await store.readRefreshToken();

            if (refresh == null) {
              return handler.next(error);
            }

            final renewed = await auth.refresh(refresh);

            await store.save(
              accessToken: renewed.accessToken,
              refreshToken: renewed.refreshToken,
            );

            request.extra['retried'] = true;

            request.headers['Authorization'] =
                'Bearer ${renewed.accessToken}';
          } on DioException catch (refreshError) {
            final status = refreshError.response?.statusCode;

            if (status == 400 ||
                status == 401 ||
                status == 403) {
              await expireSession();
            }

            return handler.next(refreshError);
          } catch (_) {
            // Menangani kegagalan refresh berupa exception biasa.
            await expireSession();

            return handler.next(error);
          }

          try {
            final response = await dio.fetch<dynamic>(request);

            return handler.resolve(response);
          } on DioException catch (retryError) {
            return handler.next(retryError);
          } catch (_) {
            return handler.next(error);
          }
        }

        // Retry hanya untuk GET profil.
        final attempt =
            (request.extra['networkRetryCount'] as int?) ?? 0;

        if (request.method.toUpperCase() == 'GET' &&
            request.uri.path == '/auth/me' &&
            isTemporaryNetworkError(error) &&
            attempt < retryDelays.length &&
            request.cancelToken?.isCancelled != true) {
          request.extra['networkRetryCount'] = attempt + 1;

          debugPrint(
            '[RETRY] ${attempt + 1}/${retryDelays.length} '
            '${request.uri.path}',
          );

          await Future<void>.delayed(retryDelays[attempt]);

          try {
            final response = await dio.fetch<dynamic>(request);

            return handler.resolve(response);
          } on DioException catch (retryError) {
            return handler.next(retryError);
          } catch (_) {
            return handler.next(error);
          }
        }

        handler.next(error);
      },
    ),
  );

  return dio;
}