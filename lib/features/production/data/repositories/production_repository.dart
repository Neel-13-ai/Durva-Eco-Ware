import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import '../models/production_order_dto.dart';
import '../models/production_stage_dto.dart';
import '../models/production_stage_entry_dto.dart';
import '../models/production_material_issue_dto.dart';
import '../models/production_output_dto.dart';

class ProductionRepository {
  ProductionRepository(this._client);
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
    return body.trim().isNotEmpty ? body.trim() : 'Request failed ($statusCode)';
  }

  Future<Result<List<ProductionOrderDto>>> getAll({
    bool includeInactive = false,
    ProductionStatus? status,
    int? productId,
  }) async {
    try {
      final queryParams = <String, String>{
        'includeInactive': includeInactive.toString(),
        if (status != null) 'status': status.toApiValue(),
        if (productId != null && productId > 0)
          'productId': productId.toString(),
      };

      final uri =
          Uri(path: ApiEndpoints.productionOrders, queryParameters: queryParams);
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
        final items = list
            .map((e) => ProductionOrderDto.fromJson(e as Map<String, dynamic>))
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

  Future<Result<ProductionOrderDto>> getById(int id) async {
    try {
      final uri = Uri(path: '${ApiEndpoints.productionOrders}/$id');
      final response = await _client.invokeAPI(
        uri.toString(),
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final data = decoded is Map<String, dynamic>
            ? (decoded.containsKey('data') &&
                    decoded['data'] is Map<String, dynamic>
                ? decoded['data'] as Map<String, dynamic>
                : decoded)
            : <String, dynamic>{};
        var order = ProductionOrderDto.fromJson(data);
        if (order.outputs.isEmpty) {
          try {
            final outRes = await _client.invokeAPI(
              '${ApiEndpoints.productionOutputs}?productionOrderId=$id',
              'GET',
              {'Content-Type': 'application/json'},
              null,
            );
            if (outRes.statusCode >= 200 && outRes.statusCode < 300) {
              final dynamic outDecoded = jsonDecode(outRes.body);
              final List<dynamic> outList = outDecoded is List
                  ? outDecoded
                  : (outDecoded is Map<String, dynamic> && outDecoded['data'] is List)
                      ? outDecoded['data'] as List<dynamic>
                      : [];
              final matchedOutputs = outList
                  .whereType<Map<String, dynamic>>()
                  .map(ProductionOutputDto.fromJson)
                  .where((o) => o.productionOrderId == id)
                  .toList();
              if (matchedOutputs.isNotEmpty) {
                order = order.copyWith(outputs: matchedOutputs);
              }
            }
          } catch (_) {}
        }
        return Success(order);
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

  Future<Result<ProductionOrderDto>> create(ProductionOrderDto order) async {
    try {
      final uri = Uri(path: ApiEndpoints.productionOrders);
      final response = await _client.invokeAPI(
        uri.toString(),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(order.toApiJson()),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('id') &&
              !decoded.containsKey('productionNumber') &&
              decoded['data'] is! Map<String, dynamic>) {
            return Success(order.copyWith(id: decoded['id'] as int?));
          }
          final data = decoded.containsKey('data') &&
                  decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
          return Success(ProductionOrderDto.fromJson(data));
        }
        return Success(order);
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

  Future<Result<ProductionOrderDto>> updateStatus(
    int id,
    ProductionStatus status,
  ) async {
    try {
      final body = jsonEncode({'status': status.toApiValue()});
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.productionOrders, id),
        'POST',
        {'Content-Type': 'application/json'},
        body,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.trim().isEmpty) {
          return getById(id);
        }
        final dynamic decoded = jsonDecode(response.body);
        final data = decoded is Map<String, dynamic>
            ? (decoded.containsKey('data') &&
                    decoded['data'] is Map<String, dynamic>
                ? decoded['data'] as Map<String, dynamic>
                : (decoded.containsKey('productionNumber') ||
                        decoded.containsKey('ProductionNumber'))
                    ? decoded
                    : <String, dynamic>{})
            : <String, dynamic>{};
        if (data.isEmpty) {
          return getById(id);
        }
        return Success(ProductionOrderDto.fromJson(data));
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

  Future<Result<List<ProductionStageDto>>> listStages() async {
    try {
      final uri = Uri(path: ApiEndpoints.productionStages);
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
                : [];
        final items = list
            .map((e) => ProductionStageDto.fromJson(e as Map<String, dynamic>))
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

  Future<Result<bool>> issueMaterial(ProductionMaterialIssueDto issue) async {
    try {
      final uri = Uri(path: ApiEndpoints.productionMaterialIssues);
      final response = await _client.invokeAPI(
        uri.toString(),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(issue.toJson()),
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

  Future<Result<bool>> updateStageEntry(ProductionStageEntryDto entry) async {
    try {
      final path = entry.id > 0
          ? ApiEndpoints.update(ApiEndpoints.productionStageEntries, entry.id)
          : ApiEndpoints.productionStageEntries;
      final response = await _client.invokeAPI(
        path,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(entry.toJson()),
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

  Future<Result<bool>> recordOutput(ProductionOutputDto output) async {
    try {
      final uri = Uri(path: ApiEndpoints.productionOutputs);
      final response = await _client.invokeAPI(
        uri.toString(),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(output.toJson()),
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

  Future<Result<List<ProductionMaterialIssueDto>>> getMaterialIssues(
    int orderId,
  ) async {
    try {
      final queryParams = <String, String>{
        'productionOrderId': orderId.toString(),
      };
      final uri = Uri(
        path: ApiEndpoints.productionMaterialIssues,
        queryParameters: queryParams,
      );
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
                : [];
        final items = list
            .map(
              (e) => ProductionMaterialIssueDto.fromJson(
                e as Map<String, dynamic>,
              ),
            )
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

  Future<Result<bool>> _postDelete(String path) async {
    try {
      final response = await _client.invokeAPI(
        path,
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

  Future<Result<bool>> deleteProductionOrder(int id) =>
      _postDelete(ApiEndpoints.delete(ApiEndpoints.productionOrders, id));

  Future<Result<bool>> deleteProductionStage(int id) =>
      _postDelete(ApiEndpoints.delete(ApiEndpoints.productionStages, id));

  Future<Result<bool>> deleteProductionStageEntry(int id) =>
      _postDelete(ApiEndpoints.delete(ApiEndpoints.productionStageEntries, id));

  Future<Result<bool>> deleteProductionMaterialIssue(int id) => _postDelete(
        ApiEndpoints.delete(ApiEndpoints.productionMaterialIssues, id),
      );

  Future<Result<bool>> deleteProductionOutput(int id) =>
      _postDelete(ApiEndpoints.delete(ApiEndpoints.productionOutputs, id));
}
