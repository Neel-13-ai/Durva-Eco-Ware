import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/core/utils/json_reader.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';

class SettingsRepository {
  SettingsRepository(this._client);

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
      return 'This item cannot be deleted because it is used by other records.';
    }
    if (lower.contains('unique key constraint') ||
        lower.contains('cannot insert duplicate key') ||
        lower.contains('duplicate key')) {
      return 'A record with this key or name already exists.';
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

  // ── App Settings ──────────────────────────────────────────────

  Future<Result<List<Map<String, dynamic>>>> getAppSettings({
    bool includeInactive = false,
  }) async {
    try {
      final uri = Uri(
        path: ApiEndpoints.appSettings,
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

  Future<Result<Map<String, dynamic>>> getAppSettingById(int id) async {
    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.appSettings}/$id',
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

  Future<Result<Map<String, dynamic>>> createAppSetting(
    Map<String, dynamic> setting,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.appSettings,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(setting),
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

  Future<Result<bool>> updateAppSetting(
    int id,
    Map<String, dynamic> setting,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.appSettings, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(setting),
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

  Future<Result<bool>> deleteAppSetting(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.appSettings, id),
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

  // ── Company Settings ──────────────────────────────────────────

  Future<Result<List<Map<String, dynamic>>>> getCompanySettings({
    bool includeInactive = false,
  }) async {
    try {
      final uri = Uri(
        path: ApiEndpoints.companySettings,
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
        if (decoded is Map<String, dynamic> &&
            decoded['data'] is! List &&
            decoded.isNotEmpty) {
          return Success([decoded]);
        }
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

  Future<Result<Map<String, dynamic>>> getCompanySettingById(int id) async {
    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.companySettings}/$id',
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

  Future<Result<Map<String, dynamic>>> createCompanySetting(
    Map<String, dynamic> setting,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.companySettings,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(setting),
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

  Future<Result<bool>> updateCompanySetting(
    int id,
    Map<String, dynamic> setting,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.companySettings, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(setting),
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

  Future<Result<bool>> deleteCompanySetting(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.companySettings, id),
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

  // ── Roles ─────────────────────────────────────────────────────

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

  Future<Result<Map<String, dynamic>>> getRoleById(int id) async {
    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.roles}/$id',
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

  Future<Result<Map<String, dynamic>>> createRole(
    Map<String, dynamic> role,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.roles,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(role),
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

  Future<Result<bool>> updateRole(int id, Map<String, dynamic> role) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.roles, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(role),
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

  Future<Result<bool>> deleteRole(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.roles, id),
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
}
