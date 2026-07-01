import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';

class DioClient {
  static final DioClient _instance = DioClient._internal();
  late final Dio dio;

  factory DioClient() => _instance;

  DioClient._internal() {
    BaseOptions options = BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'ngrok-skip-browser-warning': 'true', // Bypass ngrok warning page
      },
    );
    dio = Dio(options);

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final prefs = await SharedPreferences.getInstance();
          final token = prefs.getString('access_token');
          final isAuthPath = options.path == ApiConfig.loginUrl || options.path == ApiConfig.registerUrl;

          // Debug logging (only in debug mode) to verify payloads.
          assert(() {
            if (options.path == ApiConfig.loginUrl || options.path == ApiConfig.registerUrl) {
              // ignore: avoid_print
              print('DioClient request ${options.method} ${options.uri} data=${options.data}');
            }
            return true;
          }());
          
          
          if (token != null && !isAuthPath) {
            print('DioClient: Adding Authorization header for ${options.path}');
            print('DioClient: Token exists: ${token.substring(0, 20)}...');
            options.headers['Authorization'] = 'Bearer $token';
          } else if (token == null && !isAuthPath) {
            print('DioClient: WARNING - No token found for ${options.path}');
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          if (e.response?.statusCode == 401 &&
              e.requestOptions.path != ApiConfig.loginUrl &&
              e.requestOptions.path != ApiConfig.refreshTokenUrl) {
            
            try {
              final success = await _refreshToken();
              if (success) {
                final prefs2 = await SharedPreferences.getInstance();
                final token = prefs2.getString('access_token');
                e.requestOptions.headers['Authorization'] = 'Bearer $token';
                final opts = Options(
                  method: e.requestOptions.method,
                  headers: e.requestOptions.headers,
                );
                final response = await dio.request(
                  e.requestOptions.path,
                  options: opts,
                  data: e.requestOptions.data,
                  queryParameters: e.requestOptions.queryParameters,
                );
                return handler.resolve(response);
              }
            } catch (refreshError) {
              print('Token refresh failed: $refreshError');
              // Let the error propagate so the app can handle it
            }
          }
          return handler.next(e);
        },
      ),
    );
  }

  Future<bool> _refreshToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token');
      if (refreshToken == null) return false;

      final response = await Dio().post(
        '${ApiConfig.baseUrl}${ApiConfig.refreshTokenUrl}',
        data: {'refresh': refreshToken},
      );

      if (response.statusCode == 200) {
        final newAccessToken = response.data['access'];
        final newRefreshToken = response.data['refresh'];

        await prefs.setString('access_token', newAccessToken);
        if (newRefreshToken != null) {
          await prefs.setString('refresh_token', newRefreshToken);
        }
        return true;
      }
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('access_token');
      await prefs.remove('refresh_token');
    }
    return false;
  }
}
