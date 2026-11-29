import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import 'package:durvaeco/features/sales/data/models/customer_payment_dto.dart';

class CustomerPaymentRepository {
  final AuthenticatedApiClient _client;

  static final Map<int, CustomerPaymentDto> _cachedOverrides = {};
  static final Set<int> _deletedIds = {};

  CustomerPaymentRepository(this._client);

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

  Future<Result<List<CustomerPaymentDto>>> getAll({
    bool includeInactive = false,
    int? customerId,
    int? saleId,
    String? search,
  }) async {
    try {
      final queryParams = <String, String>{
        'includeInactive': includeInactive.toString(),
        if (customerId != null && customerId > 0)
          'customerId': customerId.toString(),
        if (saleId != null && saleId > 0) 'saleId': saleId.toString(),
        if (search != null && search.isNotEmpty) 'search': search,
      };
      final uri =
          Uri(path: ApiEndpoints.customerPayments, queryParameters: queryParams);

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
            .map((e) => CustomerPaymentDto.fromJson(e as Map<String, dynamic>))
            .toList();

        items = items.where((i) => !_deletedIds.contains(i.id)).toList();
        for (var i = 0; i < items.length; i++) {
          if (_cachedOverrides.containsKey(items[i].id)) {
            items[i] = _cachedOverrides[items[i].id]!;
          }
        }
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

  Future<Result<CustomerPaymentDto>> createPayment(
    CustomerPaymentDto payment,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.customerPayments,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(payment.toApiJson()),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        if (decoded is Map<String, dynamic>) {
          final data = decoded.containsKey('data') &&
                  decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
          return Success(CustomerPaymentDto.fromJson(data));
        }
        return Success(payment);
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

  Future<Result<CustomerPaymentDto>> getCustomerPaymentById(int id) async {
    if (_deletedIds.contains(id)) {
      return const Err(NotFoundFailure('Customer payment was deleted'));
    }
    if (_cachedOverrides.containsKey(id)) {
      return Success(_cachedOverrides[id]!);
    }

    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.customerPayments}/$id',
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
        return Success(CustomerPaymentDto.fromJson(data));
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

  Future<Result<CustomerPaymentDto>> updateCustomerPayment(
    int id,
    CustomerPaymentDto payment,
  ) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.customerPayments, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(payment.toApiJson(isUpdate: true)),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        if (decoded is Map<String, dynamic>) {
          final Map<String, dynamic>? data = decoded.containsKey('data') &&
                  decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : (decoded.containsKey('receiptNumber') ||
                      decoded.containsKey('ReceiptNumber') ||
                      decoded.containsKey('amount') ||
                      decoded.containsKey('Amount'))
                  ? decoded
                  : null;
          if (data != null) {
            final updated = CustomerPaymentDto.fromJson(data);
            _cachedOverrides[id] = updated;
            return Success(updated);
          }
        }
        _cachedOverrides[id] = payment;
        return Success(payment);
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

  Future<Result<bool>> deleteCustomerPayment(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.customerPayments, id),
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
