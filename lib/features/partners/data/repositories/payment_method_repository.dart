import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import '../models/payment_method_dto.dart';

class PaymentMethodRepository {
  PaymentMethodRepository(this._client);

  final AuthenticatedApiClient _client;
  final Map<int, PaymentMethodDto> _cachedOverrides = {};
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
    return body.trim().isNotEmpty ? body.trim() : 'Request failed ($statusCode)';
  }

  Future<Result<List<PaymentMethodDto>>> getAll({
    bool includeInactive = false,
  }) async {
    try {
      final queryParams = <String, String>{
        'includeInactive': includeInactive.toString(),
      };
      final uri = Uri(path: ApiEndpoints.paymentMethods, queryParameters: queryParams);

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
        var items = list
            .map((e) => PaymentMethodDto.fromJson(e as Map<String, dynamic>))
            .toList();

        items = items.where((m) => !_deletedIds.contains(m.id)).toList();
        items = items.map((m) => _cachedOverrides[m.id] ?? m).toList();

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

  Future<Result<PaymentMethodDto>> getById(int id) async {
    try {
      if (_deletedIds.contains(id)) {
        return const Err(ServerFailure(404, 'Payment method deleted'));
      }
      if (_cachedOverrides.containsKey(id)) {
        return Success(_cachedOverrides[id]!);
      }

      final response = await _client.invokeAPI(
        '${ApiEndpoints.paymentMethods}/$id',
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final data = decoded is Map<String, dynamic> &&
                decoded['data'] is Map<String, dynamic>
            ? decoded['data'] as Map<String, dynamic>
            : decoded as Map<String, dynamic>;
        final method = PaymentMethodDto.fromJson(data);
        return Success(_cachedOverrides[id] ?? method);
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

  Future<Result<PaymentMethodDto>> create(PaymentMethodDto method) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.paymentMethods,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(method.toApiJson()),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        if (decoded is Map<String, dynamic>) {
          final rawId = decoded['id'] ??
              decoded['paymentMethodId'] ??
              decoded['PaymentMethodId'] ??
              decoded['Id'];
          if (rawId is int &&
              !decoded.containsKey('methodName') &&
              !decoded.containsKey('MethodName') &&
              !decoded.containsKey('name') &&
              decoded['data'] is! Map<String, dynamic>) {
            final created = method.copyWith(id: rawId);
            if (created.id > 0) _cachedOverrides[created.id] = created;
            return Success(created);
          }
          final data = decoded.containsKey('data') &&
                  decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
          final created = PaymentMethodDto.fromJson(data);
          if (created.id > 0) _cachedOverrides[created.id] = created;
          return Success(created);
        }
        return Success(method);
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

  Future<Result<PaymentMethodDto>> update(int id, PaymentMethodDto method) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.paymentMethods, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(method.toApiJson(isUpdate: true)),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        if (decoded is Map<String, dynamic>) {
          final Map<String, dynamic>? data = decoded.containsKey('data') &&
                  decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : (decoded.containsKey('methodName') ||
                      decoded.containsKey('MethodName') ||
                      decoded.containsKey('name'))
                  ? decoded
                  : null;
          if (data != null) {
            final updated = PaymentMethodDto.fromJson(data);
            _cachedOverrides[id] = updated;
            return Success(updated);
          }
        }
        final fallback = method.copyWith(id: id);
        _cachedOverrides[id] = fallback;
        return Success(fallback);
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
        ApiEndpoints.delete(ApiEndpoints.paymentMethods, id),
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
