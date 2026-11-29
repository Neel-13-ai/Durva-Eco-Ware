import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/core/utils/json_reader.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import '../models/waste_reason_dto.dart';
import '../models/waste_entry_dto.dart';

class WasteRepository {
  WasteRepository(this._client);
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
    raw ??= body.trim().isNotEmpty ? body.trim() : null;
    if (raw == null) return 'Request failed ($statusCode)';

    final lower = raw.toLowerCase();
    if (lower.contains('delete statement conflicted') ||
        lower.contains('reference constraint')) {
      return 'This item cannot be deleted because it is used by other records.';
    }
    if (lower.contains('foreign key constraint') ||
        lower.contains('insert statement conflicted') ||
        lower.contains('update statement conflicted')) {
      return 'Selected option is no longer valid. Please refresh and try again.';
    }
    if (lower.contains('unique key constraint') ||
        lower.contains('cannot insert duplicate key') ||
        lower.contains('duplicate key')) {
      return 'A record with this name already exists. Please use a different name.';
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

  Future<Result<List<WasteReasonDto>>> listReasons({
    bool includeInactive = false,
  }) async {
    try {
      final uri = Uri(
        path: ApiEndpoints.wasteReasons,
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
        final items = list
            .whereType<Map<String, dynamic>>()
            .map((e) => WasteReasonDto.fromJson(e))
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

  Future<Result<WasteReasonDto>> createReason(WasteReasonDto reason) async {
    try {
      final uri = Uri(path: ApiEndpoints.wasteReasons);
      final response = await _client.invokeAPI(
        uri.toString(),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(reason.toApiJson()),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        final data = decoded != null
            ? JsonReader.extractObject(decoded)
            : <String, dynamic>{};
        return Success(data.isNotEmpty ? WasteReasonDto.fromJson(data) : reason);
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

  Future<Result<List<WasteEntryDto>>> listEntries({
    int? productId,
    int? reasonId,
    DisposalMethod? disposalMethod,
    int? warehouseId,
    DateTime? dateFrom,
    DateTime? dateTo,
    bool includeInactive = false,
  }) async {
    try {
      final queryParams = <String, String>{
        'includeInactive': includeInactive.toString(),
        if (productId != null && productId > 0)
          'productId': productId.toString(),
        if (reasonId != null && reasonId > 0) 'reasonId': reasonId.toString(),
        if (disposalMethod != null)
          'disposalMethod': disposalMethod.toApiValue(),
        if (warehouseId != null && warehouseId > 0)
          'warehouseId': warehouseId.toString(),
        if (dateFrom != null) 'dateFrom': dateFrom.toIso8601String(),
        if (dateTo != null) 'dateTo': dateTo.toIso8601String(),
      };

      final uri =
          Uri(path: ApiEndpoints.wasteEntries, queryParameters: queryParams);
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
            .map((e) => WasteEntryDto.fromJson(e))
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

  Future<Result<WasteEntryDto>> createEntry(WasteEntryDto entry) async {
    try {
      final uri = Uri(path: ApiEndpoints.wasteEntries);
      final response = await _client.invokeAPI(
        uri.toString(),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(entry.toApiJson()),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        final data = decoded != null
            ? JsonReader.extractObject(decoded)
            : <String, dynamic>{};
        return Success(data.isNotEmpty ? WasteEntryDto.fromJson(data) : entry);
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

  Future<Result<WasteReasonDto>> getReasonById(int id) async {
    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.wasteReasons}/$id',
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final data = JsonReader.extractObject(decoded);
        return Success(WasteReasonDto.fromJson(data));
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

  Future<Result<WasteReasonDto>> updateReason(
    int id,
    WasteReasonDto reason,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.wasteReasons, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(reason.toApiJson(isUpdate: true)),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        if (decoded is Map<String, dynamic>) {
          final Map<String, dynamic>? data = decoded.containsKey('data') &&
                  decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : (decoded.containsKey('reasonName') ||
                      decoded.containsKey('ReasonName'))
                  ? decoded
                  : null;
          if (data != null) {
            return Success(WasteReasonDto.fromJson(data));
          }
        }
        return Success(reason);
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

  Future<Result<bool>> deleteReason(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.wasteReasons, id),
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

  Future<Result<WasteEntryDto>> getEntryById(int id) async {
    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.wasteEntries}/$id',
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final data = JsonReader.extractObject(decoded);
        return Success(WasteEntryDto.fromJson(data));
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

  Future<Result<WasteEntryDto>> updateEntry(int id, WasteEntryDto entry) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.wasteEntries, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(entry.toApiJson(isUpdate: true)),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        if (decoded is Map<String, dynamic>) {
          final Map<String, dynamic>? data = decoded.containsKey('data') &&
                  decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : (decoded.containsKey('wasteNumber') ||
                      decoded.containsKey('WasteNumber'))
                  ? decoded
                  : null;
          if (data != null) {
            return Success(WasteEntryDto.fromJson(data));
          }
        }
        return Success(entry.copyWith(id: id));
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

  Future<Result<bool>> deleteEntry(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.wasteEntries, id),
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
