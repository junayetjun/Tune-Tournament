import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import '../utils/api/api_config.dart';
import '../utils/api/dio_client.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

class AuthService {
  final Dio _dio = DioClient().dio;

  Future<bool> login(String email, String password) async {
    try {
      final response = await _dio.post(
        ApiConfig.loginUrl,
        data: {
          // Django SimpleJWT uses the User.USERNAME_FIELD as the credential key.
          // In this backend USERNAME_FIELD = 'email', so we must send 'email'.
          'email': email,
          'password': password,
        },
      );

      if (response.statusCode == 200) {
        final accessToken = response.data['access'];
        final refreshToken = response.data['refresh'];
        if (accessToken == null || refreshToken == null) {
          throw Exception("Invalid token response from server");
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('access_token', accessToken);
        await prefs.setString('refresh_token', refreshToken);
        return true;
      }
    } catch (e) {
      print('AuthService.login error: $e');
      if (e is DioException) {
        final data = e.response?.data;
        print('Dio error detail: $data');
        
        if (data is Map && data.containsKey('detail')) {
          throw Exception(data['detail']);
        } else if (data is Map && data.containsKey('error')) {
          throw Exception(data['error']);
        } else if (data is Map && data.containsKey('non_field_errors')) {
          final errors = data['non_field_errors'];
          if (errors is List) {
            throw Exception(errors.join(', '));
          }
        }

        if (e.type == DioExceptionType.connectionError) {
          throw Exception("Cannot connect to server at ${ApiConfig.baseUrl}. Is the backend running?");
        }
      }
      rethrow;
    }
    return false;
  }

  Future<void> startSocialLogin(String provider, {Function? onSuccess, Function? onError}) async {
    const uuid = Uuid();
    final socketId = uuid.v4();
    
    // Construct Auth URL
    final authUrl = '${ApiConfig.baseUrl}/api/auth/social/login/${provider}/?next=${ApiConfig.socialAuthSuccessUrl}?socket_id=$socketId';
    
    if (await canLaunchUrl(Uri.parse(authUrl))) {
      await launchUrl(Uri.parse(authUrl), mode: LaunchMode.externalApplication);
      
      // Start polling
      _pollSocialLogin(socketId, onSuccess, onError);
    } else {
      if (onError != null) onError("Could not launch auth url");
    }
  }

  Future<void> _pollSocialLogin(String socketId, Function? onSuccess, Function? onError) async {
    int attempts = 0;
    const maxAttempts = 60; // 2 minutes (2s interval)
    
    while (attempts < maxAttempts) {
      await Future.delayed(const Duration(seconds: 2));
      try {
        final response = await _dio.get(
          ApiConfig.socialAuthPollUrl,
          queryParameters: {'socket_id': socketId},
        );
        
        if (response.statusCode == 200 && response.data.containsKey('access')) {
          // Success!
          final accessToken = response.data['access'];
          final refreshToken = response.data['refresh'];
          
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('access_token', accessToken);
          await prefs.setString('refresh_token', refreshToken);

          if (onSuccess != null) onSuccess();
          return;
        }
      } catch (e) {
        print("Polling error: $e");
      }
      attempts++;
    }
    
    if (onError != null) onError("Login timed out");
  }

  Future<bool> socialLogin({
    required String provider,
    required String accessToken,
    String? email,
  }) async {
      // Deprecated/Legacy method if needed, otherwise removing or keeping for backward compat
      // implementation...
      return false;
  }

  Future<bool> register({
    required String username,
    required String email,
    required String password,
    String? firstName,
    String? lastName,
  }) async {
    try {
      final response = await _dio.post(
        ApiConfig.registerUrl,
        data: {
          'email': email,
          'password': password,
          'password_confirm': password,
          'first_name': firstName,
          'last_name': lastName,
        },
      );
      print('Register response: \${response.statusCode} \${response.data}');
      return response.statusCode == 201 || response.statusCode == 200;
    } catch (e) {
      print('AuthService.register error: \$e');
      if (e is DioException) {
        final data = e.response?.data;
        print('Dio error detail: \$data');

        if (data is Map) {
          // Clean single-message keys first
          if (data.containsKey('error')) {
            throw Exception(data['error']);
          }
          if (data.containsKey('detail')) {
            throw Exception(data['detail']);
          }
          // Field-level validation errors (e.g. password, email)
          final messages = <String>[];
          data.forEach((key, value) {
            if (value is List) {
              messages.add(value.join(', '));
            } else {
              messages.add('\$value');
            }
          });
          if (messages.isNotEmpty) throw Exception(messages.join('\n'));
        }

        if (e.type == DioExceptionType.connectionError) {
          throw Exception('Cannot connect to server at \${ApiConfig.baseUrl}. Is the backend running?');
        }
      }
      rethrow;
    }
  }

  Future<bool> verifyRegistrationOtp(String email, String otp) async {
    try {
      final response = await _dio.post(
        ApiConfig.verifyRegistrationOtpUrl,
        data: {
          'email': email,
          'otp_code': otp,
        },
      );
      if (response.statusCode == 200) {
        final accessToken = response.data['access'];
        final refreshToken = response.data['refresh'];
        if (accessToken != null && refreshToken != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('access_token', accessToken);
          await prefs.setString('refresh_token', refreshToken);
        }
        return true;
      }
    } catch (e) {
      if (e is DioException) {
        final data = e.response?.data;
        if (data is Map && data.containsKey('error')) {
          throw Exception(data['error']);
        }
      }
      rethrow;
    }
    return false;
  }

  Future<void> forgotPassword(String email) async {
    try {
      await _dio.post(
        ApiConfig.forgotPasswordUrl,
        data: {'email': email},
      );
    } catch (e) {
      if (e is DioException) {
        final data = e.response?.data;
        if (data is Map && data.containsKey('error')) {
          throw Exception(data['error']);
        }
        if (e.type == DioExceptionType.connectionError) {
          throw Exception('Cannot connect to server. Is the backend running?');
        }
      }
      rethrow;
    }
  }

  Future<bool> verifyForgotPasswordOtp(String email, String otp) async {
    try {
      final response = await _dio.post(
        ApiConfig.verifyForgotPasswordOtpUrl,
        data: {
          'email': email,
          'otp_code': otp,
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      if (e is DioException) {
        final data = e.response?.data;
        if (data is Map && data.containsKey('error')) {
          throw Exception(data['error']);
        }
      }
      rethrow;
    }
  }

  Future<bool> resetPassword(String email, String otp, String newPassword) async {
    try {
      final response = await _dio.post(
        ApiConfig.resetPasswordUrl,
        data: {
          'email': email,
          'otp_code': otp,
          'new_password': newPassword,
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      if (e is DioException) {
        final data = e.response?.data;
        if (data is Map && data.containsKey('error')) {
          throw Exception(data['error']);
        }
      }
      rethrow;
    }
  }

  Future<User?> getProfile() async {
    try {
      print('AuthService: Fetching profile from ${ApiConfig.profileUrl}');
      final response = await _dio.get(ApiConfig.profileUrl);
      print('AuthService: Profile response status: ${response.statusCode}');
      print('AuthService: Profile response data: ${response.data}');

      if (response.statusCode == 200) {
        try {
          return User.fromJson(response.data);
        } catch (e) {
          print('AuthService: Error parsing User JSON: $e');
          rethrow;
        }
      } else {
        print('AuthService: Failed to fetch profile. Status code: ${response.statusCode}');
      }
    } catch (e) {
      print('AuthService: getProfile exception: $e');
      if (e is DioException) {
        print('AuthService: Dio Error Data: ${e.response?.data}');
      }
      rethrow;
    }
    return null;
  }

  Future<bool> updateProfile(dynamic data) async {
    try {
      final response = await _dio.put(ApiConfig.profileUrl, data: data);
      return response.statusCode == 200;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post(ApiConfig.logoutUrl);
    } finally {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('access_token');
      await prefs.remove('refresh_token');
    }
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token') != null;
  }

  Future<void> clearTokens() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
  }
}
