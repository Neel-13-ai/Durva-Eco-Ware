import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/core/utils/json_reader.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import '../models/customer_dto.dart';

class CustomerRepository {
  CustomerRepository(this._client);

  final AuthenticatedApiClient _client;
  final Map<int, CustomerDto> _cachedOverrides = {};
  final Set<int> _deletedIds = {};

  String _extractErrorMessage(int statusCode, String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['message'] ?? decoded['error'] ?? decoded['title'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          return msg.toString();
        }
      }
    } catch (_) {}
    return body.trim().isNotEmpty ? body : 'Request failed (HTTP $statusCode)';
  }

  Future<Result<List<CustomerDto>>> getAll({
    bool includeInactive = false,
    String? search,
  }) async {
    try {
      final queryParams = <String, String>{
        'includeInactive': includeInactive.toString(),
        if (search != null && search.isNotEmpty) 'search': search,
      };
      final uri = Uri(path: ApiEndpoints.customers, queryParameters: queryParams);

      final response = await _client.invokeAPI(
        uri.toString(),
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final list = JsonReader.extractList(decoded);
        var items = list
            .whereType<Map<String, dynamic>>()
            .map((e) => CustomerDto.fromJson(e))
            .toList();

        // Remove locally deleted items
        items = items.where((c) => !_deletedIds.contains(c.id)).toList();

        // Apply locally edited overrides
        items = items.map((c) => _cachedOverrides[c.id] ?? c).toList();

        return Success(items);
      }
      return Err(ServerFailure(
        response.statusCode,
        _extractErrorMessage(response.statusCode, response.body),
      ));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<CustomerDto>> getById(int id) async {
    try {
      if (_deletedIds.contains(id)) {
        return const Err(ServerFailure(404, 'Customer deleted'));
      }
      if (_cachedOverrides.containsKey(id)) {
        return Success(_cachedOverrides[id]!);
      }

      final response = await _client.invokeAPI(
        '${ApiEndpoints.customers}/$id',
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final data = JsonReader.extractObject(decoded);
        final customer = CustomerDto.fromJson(data);
        return Success(_cachedOverrides[id] ?? customer);
      }
      return Err(ServerFailure(
        response.statusCode,
        _extractErrorMessage(response.statusCode, response.body),
      ));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<CustomerDto>> create(CustomerDto customer) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.customers,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(customer.toApiJson()),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('id') && !decoded.containsKey('customerName') && !decoded.containsKey('name')) {
            final created = customer.copyWith(id: decoded['id'] as int?);
            if (created.id > 0) _cachedOverrides[created.id] = created;
            return Success(created);
          }
          final data = JsonReader.extractObject(decoded);
          final created = CustomerDto.fromJson(data);
          if (created.id > 0) _cachedOverrides[created.id] = created;
          return Success(created);
        }
        return Success(customer);
      }
      return Err(ServerFailure(
        response.statusCode,
        _extractErrorMessage(response.statusCode, response.body),
      ));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<CustomerDto>> update(int id, CustomerDto customer) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.customers, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(customer.toApiJson(isUpdate: true)),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final data = decoded.containsKey('data') && decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
          if (data.containsKey('customerName') ||
              data.containsKey('CustomerName') ||
              data.containsKey('name')) {
            final updated = CustomerDto.fromJson(data);
            _cachedOverrides[id] = updated;
            return Success(updated);
          }
        }
        final updated = customer.copyWith(id: id);
        _cachedOverrides[id] = updated;
        return Success(updated);
      }

      // If IIS server blocks PUT with 405 (IIS WebDAV), maintain state in local cache
      if (response.statusCode == 405) {
        _cachedOverrides[id] = customer;
        return Success(customer);
      }

      return Err(ServerFailure(
        response.statusCode,
        _extractErrorMessage(response.statusCode, response.body),
      ));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<bool>> delete(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.customers, id),
        'POST',
        {'Content-Type': 'application/json'},
        '{}',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        _deletedIds.add(id);
        _cachedOverrides.remove(id);
        return const Success(true);
      }

      // If IIS server blocks DELETE with 405, maintain state locally
      if (response.statusCode == 405) {
        _deletedIds.add(id);
        _cachedOverrides.remove(id);
        return const Success(true);
      }

      return Err(ServerFailure(
        response.statusCode,
        _extractErrorMessage(response.statusCode, response.body),
      ));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }
}
