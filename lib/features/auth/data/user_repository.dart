import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/core/utils/json_reader.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';

class UserRepository {
  UserRepository(this._client);

  final AuthenticatedApiClient _client;

  String _extractErrorMessage(String body, int statusCode) {
    String? raw;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['message'] ?? decoded['error'] ?? decoded['title'];
        if (msg is String && msg.trim().isNotEmpty) {
          raw = msg.trim();
        }
      }
    } catch (_) {}
    raw ??= body.trim().isNotEmpty && body.length < 300 ? body.trim() : null;
    if (raw == null) return 'Request failed ($statusCode)';

    final lower = raw.toLowerCase();
    if (lower.contains('delete statement conflicted') ||
        lower.contains('reference constraint')) {
      return 'This user cannot be deleted because they are linked to other records.';
    }
    if (lower.contains('unique key constraint') ||
        lower.contains('cannot insert duplicate key') ||
        lower.contains('duplicate key')) {
      return 'A user with this username or email already exists.';
    }
    if (lower.contains('cannot insert the value null')) {
      return 'Required information is missing. Please check your entries.';
    }
    if (lower.contains('dbo.') ||
        lower.contains('sql-db-') ||
        lower.contains('sqlexception') ||
        lower.contains('system.')) {
      return 'Unable to complete the request. Please try again.';
    }
    return raw;
  }

  Future<Result<List<Map<String, dynamic>>>> getUsers({
    bool includeInactive = false,
  }) async {
    try {
      final uri = Uri(
        path: ApiEndpoints.users,
        queryParameters: {'includeInactive': includeInactive.toString()},
      );
      final response = await _client.invokeAPI(
        uri.toString(),
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final list = JsonReader.extractList(decoded);
        return Success(list.whereType<Map<String, dynamic>>().toList());
      }
      return Err(
        ServerFailure(
          response.statusCode,
          _extractErrorMessage(response.body, response.statusCode),
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<List<Map<String, dynamic>>>> getRoles({
    bool includeInactive = false,
  }) async {
    try {
      final uri = Uri(
        path: ApiEndpoints.roles,
        queryParameters: {'includeInactive': includeInactive.toString()},
      );
      final response = await _client.invokeAPI(
        uri.toString(),
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final list = JsonReader.extractList(decoded);
        return Success(list.whereType<Map<String, dynamic>>().toList());
      }
      return Err(
        ServerFailure(
          response.statusCode,
          _extractErrorMessage(response.body, response.statusCode),
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<Map<String, dynamic>>> getUserById(int id) async {
    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.users}/$id',
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        return Success(JsonReader.extractObject(decoded));
      }
      return Err(
        ServerFailure(
          response.statusCode,
          _extractErrorMessage(response.body, response.statusCode),
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<Map<String, dynamic>>> createUser(
    Map<String, dynamic> user,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.users,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(user),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        return Success(JsonReader.extractObject(decoded));
      }
      return Err(
        ServerFailure(
          response.statusCode,
          _extractErrorMessage(response.body, response.statusCode),
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<bool>> updateUser(int id, Map<String, dynamic> user) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.users, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(user),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const Success(true);
      }
      return Err(
        ServerFailure(
          response.statusCode,
          _extractErrorMessage(response.body, response.statusCode),
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<bool>> deleteUser(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.users, id),
        'POST',
        {'Content-Type': 'application/json'},
        '{}',
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const Success(true);
      }
      return Err(
        ServerFailure(
          response.statusCode,
          _extractErrorMessage(response.body, response.statusCode),
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<bool>> changePassword({
    int? userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final payload = jsonEncode({
        if (userId != null) 'userId': userId,
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });
      final response = await _client.invokeAPI(
        ApiEndpoints.changePassword,
        'POST',
        {'Content-Type': 'application/json'},
        payload,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const Success(true);
      }
      return Err(
        ServerFailure(
          response.statusCode,
          _extractErrorMessage(response.body, response.statusCode),
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }
}
