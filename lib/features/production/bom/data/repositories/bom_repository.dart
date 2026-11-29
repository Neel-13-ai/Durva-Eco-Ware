import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import '../models/bom_header_dto.dart';
import '../models/bom_detail_dto.dart';

class BomRepository {
  BomRepository(this._client);
  final AuthenticatedApiClient _client;
  final Map<int, BomHeaderDto> _cachedOverrides = {};
  final Set<int> _deletedIds = {};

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
    return body.trim().isNotEmpty && body.length < 200
        ? body.trim()
        : 'Request failed ($statusCode)';
  }

  Future<Result<List<BomHeaderDto>>> getAll({
    bool includeInactive = false,
    int? finishedProductId,
  }) async {
    try {
      final queryParams = <String, String>{
        'includeInactive': includeInactive.toString(),
        if (finishedProductId != null && finishedProductId > 0)
          'finishedProductId': finishedProductId.toString(),
      };

      final uri = Uri(path: ApiEndpoints.bomHeaders, queryParameters: queryParams);
      final response = await _client.invokeAPI(
        uri.toString(),
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final List<dynamic> list = decoded is List
            ? decoded
            : (decoded is Map<String, dynamic> && decoded['data'] is List)
                ? decoded['data'] as List<dynamic>
                : (decoded is Map<String, dynamic> && decoded['value'] is List)
                    ? decoded['value'] as List<dynamic>
                    : [];
        var items = list.map((e) => BomHeaderDto.fromJson(e as Map<String, dynamic>)).toList();

        // Remove locally deleted items
        items = items.where((b) => !_deletedIds.contains(b.id)).toList();

        // Apply locally edited overrides
        items = items.map((b) => _cachedOverrides[b.id] ?? b).toList();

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

  Future<Result<BomHeaderDto>> getById(int id) async {
    try {
      if (_deletedIds.contains(id)) {
        return const Err(ServerFailure(404, 'BOM recipe deleted'));
      }
      if (_cachedOverrides.containsKey(id)) {
        return Success(_cachedOverrides[id]!);
      }

      final uri = Uri(path: '${ApiEndpoints.bomHeaders}/$id');
      final response = await _client.invokeAPI(
        uri.toString(),
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final data = decoded is Map<String, dynamic>
            ? (decoded.containsKey('data') && decoded['data'] is Map<String, dynamic>
                ? decoded['data'] as Map<String, dynamic>
                : decoded)
            : <String, dynamic>{};

        // Fetch child components if not embedded
        var bom = BomHeaderDto.fromJson(data);
        if (bom.items.isEmpty) {
          final itemsRes = await getDetails(bom.id);
          if (itemsRes.isSuccess) {
            bom = bom.copyWith(items: itemsRes.dataOrNull ?? []);
          }
        }
        return Success(_cachedOverrides[id] ?? bom);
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

  Future<Result<List<BomDetailDto>>> getDetails(int bomId) async {
    try {
      final uri = Uri(path: ApiEndpoints.bomDetails, queryParameters: {'bomId': bomId.toString()});
      final response = await _client.invokeAPI(
        uri.toString(),
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final List<dynamic> list = decoded is List
            ? decoded
            : (decoded is Map<String, dynamic> && decoded['data'] is List)
                ? decoded['data'] as List<dynamic>
                : (decoded is Map<String, dynamic> && decoded['value'] is List)
                    ? decoded['value'] as List<dynamic>
                    : [];
        final items = list.map((e) => BomDetailDto.fromJson(e as Map<String, dynamic>)).toList();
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

  Future<Result<BomHeaderDto>> create(BomHeaderDto bom) async {
    try {
      final uri = Uri(path: ApiEndpoints.bomHeaders);
      final response = await _client.invokeAPI(
        uri.toString(),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(bom.toApiJson()),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        var created = bom;
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('id') && !decoded.containsKey('bomCode')) {
            created = bom.copyWith(id: decoded['id'] as int?);
          } else {
            final data = decoded.containsKey('data') && decoded['data'] is Map<String, dynamic>
                ? decoded['data'] as Map<String, dynamic>
                : decoded;
            created = BomHeaderDto.fromJson(data);
          }
        }

        // Post child raw material components via /api/bom-details
        if (created.items.isEmpty && bom.items.isNotEmpty && created.id > 0) {
          final createdItems = <BomDetailDto>[];
          for (final item in bom.items) {
            final detailPayload = item.copyWith(id: 0, bomId: created.id).toApiJson();
            final detailRes = await _client.invokeAPI(
              ApiEndpoints.bomDetails,
              'POST',
              {'Content-Type': 'application/json'},
              jsonEncode(detailPayload),
            );
            if (detailRes.statusCode >= 200 && detailRes.statusCode < 300) {
              if (detailRes.body.isNotEmpty) {
                final dynamic detailDecoded = jsonDecode(detailRes.body);
                if (detailDecoded is Map<String, dynamic>) {
                  final detailData = detailDecoded.containsKey('data') &&
                          detailDecoded['data'] is Map<String, dynamic>
                      ? detailDecoded['data'] as Map<String, dynamic>
                      : detailDecoded;
                  createdItems.add(BomDetailDto.fromJson(detailData));
                  continue;
                }
              }
              createdItems.add(item.copyWith(bomId: created.id));
            } else {
              return Err(
                ServerFailure(
                  detailRes.statusCode,
                  _extractErrorMessage(detailRes.body, detailRes.statusCode),
                ),
              );
            }
          }
          created = created.copyWith(items: createdItems);
        }

        if (created.id > 0) _cachedOverrides[created.id] = created;
        return Success(created);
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

  Future<Result<BomHeaderDto>> update(int id, BomHeaderDto bom) async {
    try {
      final endpoint = ApiEndpoints.update(ApiEndpoints.bomHeaders, id);
      final response = await _client.invokeAPI(
        endpoint,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(bom.toApiJson(isUpdate: true)),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        var updated = bom.copyWith(id: id);
        if (response.body.trim().isNotEmpty) {
          final dynamic decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final data = decoded.containsKey('data') && decoded['data'] is Map<String, dynamic>
                ? decoded['data'] as Map<String, dynamic>
                : (decoded.containsKey('bomCode') || decoded.containsKey('BOMCode'))
                    ? decoded
                    : null;
            if (data != null) {
              updated = BomHeaderDto.fromJson(data);
            }
          }
        }

        // Sync child components via /api/bom-details
        final existingRes = await getDetails(id);
        final existingIds = <int>{};
        if (existingRes.isSuccess) {
          for (final d in existingRes.dataOrNull ?? <BomDetailDto>[]) {
            if (d.id > 0) existingIds.add(d.id);
          }
        }
        final retainedIds = bom.items.where((i) => i.id > 0).map((i) => i.id).toSet();
        for (final removedId in existingIds.difference(retainedIds)) {
          final delRes = await _client.invokeAPI(
            ApiEndpoints.delete(ApiEndpoints.bomDetails, removedId),
            'POST',
            {'Content-Type': 'application/json'},
            '{}',
          );
          if (delRes.statusCode < 200 || delRes.statusCode >= 300) {
            return Err(
              ServerFailure(
                delRes.statusCode,
                _extractErrorMessage(delRes.body, delRes.statusCode),
              ),
            );
          }
        }

        final syncedItems = <BomDetailDto>[];
        for (final item in bom.items) {
          final payload = item.copyWith(bomId: id).toApiJson(isUpdate: item.id > 0);
          final detailRes = await _client.invokeAPI(
            item.id > 0
                ? ApiEndpoints.update(ApiEndpoints.bomDetails, item.id)
                : ApiEndpoints.bomDetails,
            'POST',
            {'Content-Type': 'application/json'},
            jsonEncode(payload),
          );
          if (detailRes.statusCode < 200 || detailRes.statusCode >= 300) {
            return Err(
              ServerFailure(
                detailRes.statusCode,
                _extractErrorMessage(detailRes.body, detailRes.statusCode),
              ),
            );
          }
          syncedItems.add(item.copyWith(bomId: id));
        }

        updated = updated.copyWith(items: syncedItems);
        _cachedOverrides[id] = updated;
        return Success(updated);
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

  Future<Result<bool>> delete(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.bomHeaders, id),
        'POST',
        {'Content-Type': 'application/json'},
        '{}',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        _deletedIds.add(id);
        _cachedOverrides.remove(id);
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
