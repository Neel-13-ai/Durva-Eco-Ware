import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import '../models/vendor_payment_dto.dart';

class VendorPaymentRepository {
  VendorPaymentRepository(this._client);

  final AuthenticatedApiClient _client;

  String _extractErrorMessage(int statusCode, String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['message'] ?? decoded['title'] ?? decoded['error'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          return msg.toString().trim();
        }
      }
    } catch (_) {}
    if (body.trim().isNotEmpty && body.length < 200) {
      return body.trim();
    }
    return 'Request failed ($statusCode)';
  }

  Future<Result<List<VendorPaymentDto>>> getAll({
    int? supplierId,
    int? purchaseId,
    bool includeInactive = false,
  }) async {
    try {
      final queryParams = <String, String>{
        'includeInactive': includeInactive.toString(),
        if (supplierId != null && supplierId > 0) 'supplierId': supplierId.toString(),
        if (purchaseId != null && purchaseId > 0) 'purchaseId': purchaseId.toString(),
      };
      final uri = Uri(path: ApiEndpoints.vendorPayments, queryParameters: queryParams);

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
            .map((e) => VendorPaymentDto.fromJson(e as Map<String, dynamic>))
            .where((p) => purchaseId == null || p.purchaseId == purchaseId)
            .toList();
        return Success(items);
      }
      return Err(ServerFailure(response.statusCode, _extractErrorMessage(response.statusCode, response.body)));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<VendorPaymentDto>> create(VendorPaymentDto payment) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.vendorPayments,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(payment.toApiJson()),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final data = decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>
            ? decoded['data'] as Map<String, dynamic>
            : (decoded is Map<String, dynamic> ? decoded : <String, dynamic>{});
        
        final assignedId = (data['id'] ?? data['vendorPaymentId'] ?? data['VendorPaymentId']) as int? ?? 0;
        final result = assignedId > 0 && data['purchaseId'] == null && data['PurchaseId'] == null
            ? payment.copyWith(id: assignedId)
            : VendorPaymentDto.fromJson(data);
        return Success(result);
      }
      return Err(ServerFailure(response.statusCode, _extractErrorMessage(response.statusCode, response.body)));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<VendorPaymentDto>> getById(int id) async {
    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.vendorPayments}/$id',
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final data = decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>
            ? decoded['data'] as Map<String, dynamic>
            : decoded as Map<String, dynamic>;
        return Success(VendorPaymentDto.fromJson(data));
      }
      return Err(ServerFailure(response.statusCode, _extractErrorMessage(response.statusCode, response.body)));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<VendorPaymentDto>> update(int id, VendorPaymentDto payment) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.vendorPayments, id), 'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(payment.toApiJson(isUpdate: true)),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        VendorPaymentDto updated = payment.copyWith(id: id);
        if (response.body.trim().isNotEmpty) {
          final dynamic decoded = jsonDecode(response.body);
          final data = decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : (decoded is Map<String, dynamic> ? decoded : <String, dynamic>{});
          if (data.containsKey('paymentNumber') || data.containsKey('purchaseId') || data.containsKey('PurchaseId')) {
            updated = VendorPaymentDto.fromJson(data);
          }
        }
        return Success(updated);
      }
      return Err(ServerFailure(response.statusCode, _extractErrorMessage(response.statusCode, response.body)));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<bool>> delete(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.vendorPayments, id), 'POST',
        {'Content-Type': 'application/json'},
        '{}',
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const Success(true);
      }
      return Err(ServerFailure(response.statusCode, _extractErrorMessage(response.statusCode, response.body)));
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }
}
