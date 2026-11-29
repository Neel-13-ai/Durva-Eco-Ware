import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/core/utils/json_reader.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import '../models/audit_log_dto.dart';

class AuditLogRepository {
  AuditLogRepository(this._client);
  final AuthenticatedApiClient _client;

  String _extractErrorMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['message'] ?? decoded['error'] ?? decoded['title'];
        if (msg is String && msg.trim().isNotEmpty) {
          return msg.trim();
        }
      }
    } catch (_) {}
    if (body.trim().isNotEmpty && body.length < 200) {
      return body.trim();
    }
    return 'Request failed ($statusCode)';
  }

  Future<Result<List<AuditLogDto>>> listAuditLogs({
    String? tableName,
    int? recordId,
    bool includeInactive = false,
  }) async {
    try {
      final queryParams = <String, String>{
        'includeInactive': includeInactive.toString(),
        if (tableName != null && tableName.isNotEmpty) 'tableName': tableName,
        if (recordId != null) 'recordId': recordId.toString(),
      };

      final uri =
          Uri(path: ApiEndpoints.auditLogs, queryParameters: queryParams);
      final response = await _client.invokeAPI(
        uri.toString(),
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final list = JsonReader.extractList(decoded);
        final items = list
            .whereType<Map<String, dynamic>>()
            .map(AuditLogDto.fromJson)
            .toList();
        return Success(items);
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

  Future<Result<AuditLogDto>> createAuditLog(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.auditLogs,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(payload),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        return Success(AuditLogDto.fromJson(JsonReader.extractObject(decoded)));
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

  Future<Result<AuditLogDto>> getAuditLogById(int id) async {
    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.auditLogs}/$id',
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        return Success(AuditLogDto.fromJson(JsonReader.extractObject(decoded)));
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

  Future<Result<AuditLogDto>> updateAuditLog(
    int id,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.auditLogs, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(payload),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        return Success(AuditLogDto.fromJson(JsonReader.extractObject(decoded)));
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

  Future<Result<bool>> deleteAuditLog(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.auditLogs, id),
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
