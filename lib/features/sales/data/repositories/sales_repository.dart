import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import 'package:durvaeco/features/sales/data/models/sale_dto.dart';

class SalesRepository {
  final AuthenticatedApiClient _client;

  SalesRepository(this._client);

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

  Future<Result<List<SaleDto>>> getAll({
    bool includeInactive = false,
    String? status,
    String? paymentStatus,
    int? customerId,
    String? search,
  }) async {
    try {
      final queryParams = <String, String>{
        'includeInactive': includeInactive.toString(),
        if (status != null && status.isNotEmpty) 'status': status,
        if (paymentStatus != null && paymentStatus.isNotEmpty)
          'paymentStatus': paymentStatus,
        if (customerId != null && customerId > 0)
          'customerId': customerId.toString(),
        if (search != null && search.isNotEmpty) 'search': search,
      };
      final uri = Uri(path: ApiEndpoints.sales, queryParameters: queryParams);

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
            .map((e) => SaleDto.fromJson(e as Map<String, dynamic>))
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

  Future<Result<SaleDto>> getById(int id) async {
    try {
      final response = await _client.invokeAPI(
        '${ApiEndpoints.sales}/$id',
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final Map<String, dynamic> data = decoded is Map<String, dynamic>
            ? (decoded.containsKey('data') &&
                    decoded['data'] is Map<String, dynamic>
                ? decoded['data'] as Map<String, dynamic>
                : decoded)
            : {};
        var sale = SaleDto.fromJson(data);

        if (sale.items.isEmpty) {
          try {
            final detailsRes = await _client.invokeAPI(
              '${ApiEndpoints.saleDetails}?saleId=$id',
              'GET',
              {'Content-Type': 'application/json'},
              null,
            );
            if (detailsRes.statusCode >= 200 && detailsRes.statusCode < 300) {
              final dynamic dDecoded = jsonDecode(detailsRes.body);
              final List<dynamic> dList = dDecoded is List
                  ? dDecoded
                  : (dDecoded is Map<String, dynamic> &&
                          dDecoded['data'] is List)
                      ? dDecoded['data'] as List<dynamic>
                      : (dDecoded is Map<String, dynamic> &&
                              dDecoded['value'] is List)
                          ? dDecoded['value'] as List<dynamic>
                          : [];
              if (dList.isNotEmpty) {
                final fetchedItems = dList
                    .whereType<Map<String, dynamic>>()
                    .map((e) => SaleDetailDto.fromJson(e))
                    .where((d) => d.saleId == id || d.saleId == 0)
                    .toList();
                sale = SaleDto(
                  id: sale.id,
                  invoiceNumber: sale.invoiceNumber,
                  customerId: sale.customerId,
                  customerName: sale.customerName,
                  warehouseId: sale.warehouseId,
                  warehouseName: sale.warehouseName,
                  saleDate: sale.saleDate,
                  dueDate: sale.dueDate,
                  subtotal: sale.subtotal,
                  discount: sale.discount,
                  tax: sale.tax,
                  transportCharge: sale.transportCharge,
                  totalAmount: sale.totalAmount > 0
                      ? sale.totalAmount
                      : fetchedItems.fold(0.0, (s, i) => s + i.lineTotal),
                  paidAmount: sale.paidAmount,
                  status: sale.status,
                  paymentStatus: sale.paymentStatus,
                  notes: sale.notes,
                  items: fetchedItems,
                );
              }
            }
          } catch (_) {}
        }

        return Success(sale);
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

  Future<Result<SaleDto>> createSale(SaleDto sale) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.sales,
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(sale.toApiJson()),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        final Map<String, dynamic> data = decoded is Map<String, dynamic>
            ? (decoded.containsKey('data') &&
                    decoded['data'] is Map<String, dynamic>
                ? decoded['data'] as Map<String, dynamic>
                : decoded)
            : {};
        var createdSale = data.isNotEmpty
            ? SaleDto.fromJson(data)
            : sale;

        if (createdSale.items.isEmpty &&
            sale.items.isNotEmpty &&
            createdSale.id > 0) {
          final createdItems = <SaleDetailDto>[];
          for (final item in sale.items) {
            final detailPayload =
                SaleDetailDto(
                  id: 0,
                  saleId: createdSale.id,
                  productId: item.productId,
                  quantity: item.quantity,
                  unitPrice: item.unitPrice,
                  discount: item.discount,
                  tax: item.tax,
                  notes: item.notes,
                ).toApiJson();
            final detailRes = await _client.invokeAPI(
              ApiEndpoints.saleDetails,
              'POST',
              {'Content-Type': 'application/json'},
              jsonEncode(detailPayload),
            );
            if (detailRes.statusCode >= 200 && detailRes.statusCode < 300) {
              final dynamic detailDecoded = detailRes.body.isNotEmpty
                  ? jsonDecode(detailRes.body)
                  : null;
              if (detailDecoded is Map<String, dynamic>) {
                final detailData = detailDecoded.containsKey('data') &&
                        detailDecoded['data'] is Map<String, dynamic>
                    ? detailDecoded['data'] as Map<String, dynamic>
                    : detailDecoded;
                createdItems.add(SaleDetailDto.fromJson(detailData));
              }
            } else {
              return Err(
                ServerFailure(
                  detailRes.statusCode,
                  _extractErrorMessage(detailRes.body, detailRes.statusCode),
                ),
              );
            }
          }
          if (createdItems.isNotEmpty) {
            createdSale = SaleDto(
              id: createdSale.id,
              invoiceNumber: createdSale.invoiceNumber,
              customerId: createdSale.customerId,
              customerName: createdSale.customerName ?? sale.customerName,
              warehouseId: createdSale.warehouseId,
              warehouseName: createdSale.warehouseName,
              saleDate: createdSale.saleDate,
              dueDate: createdSale.dueDate,
              subtotal:
                  createdSale.subtotal > 0 ? createdSale.subtotal : sale.subtotal,
              discount: createdSale.discount,
              tax: createdSale.tax,
              transportCharge: createdSale.transportCharge,
              totalAmount: createdSale.totalAmount > 0
                  ? createdSale.totalAmount
                  : sale.totalAmount,
              paidAmount: createdSale.paidAmount,
              status: createdSale.status,
              paymentStatus: createdSale.paymentStatus,
              notes: createdSale.notes,
              items: createdItems,
            );
          }
        }
        return Success(createdSale);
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

  Future<Result<SaleDto>> updateSale(int id, SaleDto sale) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.sales, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode(sale.toApiJson(isUpdate: true)),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded =
            response.body.isNotEmpty ? jsonDecode(response.body) : null;
        var updatedSale = sale;
        if (decoded is Map<String, dynamic>) {
          final Map<String, dynamic>? data = decoded.containsKey('data') &&
                  decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : (decoded.containsKey('invoiceNumber') ||
                      decoded.containsKey('InvoiceNumber') ||
                      decoded.containsKey('customerId') ||
                      decoded.containsKey('CustomerId'))
                  ? decoded
                  : null;
          if (data != null) {
            updatedSale = SaleDto.fromJson(data);
          }
        }

        // Sync line items via /api/sales-details when editing an existing sale.
        final existingRes = await _client.invokeAPI(
          '${ApiEndpoints.saleDetails}?saleId=$id',
          'GET',
          {'Content-Type': 'application/json'},
          null,
        );
        final existingIds = <int>{};
        if (existingRes.statusCode >= 200 && existingRes.statusCode < 300 && existingRes.body.isNotEmpty) {
          final dynamic existingDecoded = jsonDecode(existingRes.body);
          final List<dynamic> existingList = existingDecoded is List<dynamic>
              ? existingDecoded
              : (existingDecoded is Map<String, dynamic> && existingDecoded['data'] is List<dynamic>)
                  ? existingDecoded['data'] as List<dynamic>
                  : (existingDecoded is Map<String, dynamic> && existingDecoded['value'] is List<dynamic>)
                      ? existingDecoded['value'] as List<dynamic>
                      : <dynamic>[];
          for (final raw in existingList.whereType<Map<String, dynamic>>()) {
            final detail = SaleDetailDto.fromJson(raw);
            if (detail.id > 0) existingIds.add(detail.id);
          }
        }

        final retainedIds = sale.items.where((i) => i.id > 0).map((i) => i.id).toSet();
        for (final removedId in existingIds.difference(retainedIds)) {
          final delRes = await _client.invokeAPI(
            ApiEndpoints.delete(ApiEndpoints.saleDetails, removedId),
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

        final syncedItems = <SaleDetailDto>[];
        for (final item in sale.items) {
          final payload = SaleDetailDto(
            id: item.id,
            saleId: id,
            productId: item.productId,
            productName: item.productName,
            quantity: item.quantity,
            unitPrice: item.unitPrice,
            discount: item.discount,
            tax: item.tax,
            notes: item.notes,
          ).toApiJson(isUpdate: item.id > 0);

          final detailRes = await _client.invokeAPI(
            item.id > 0
                ? ApiEndpoints.update(ApiEndpoints.saleDetails, item.id)
                : ApiEndpoints.saleDetails,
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

          if (detailRes.body.isNotEmpty) {
            final dynamic detailDecoded = jsonDecode(detailRes.body);
            if (detailDecoded is Map<String, dynamic>) {
              final detailData = detailDecoded.containsKey('data') &&
                      detailDecoded['data'] is Map<String, dynamic>
                  ? detailDecoded['data'] as Map<String, dynamic>
                  : detailDecoded;
              if (detailData.containsKey('productId') ||
                  detailData.containsKey('ProductId') ||
                  detailData.containsKey('id') ||
                  detailData.containsKey('saleDetailId')) {
                syncedItems.add(SaleDetailDto.fromJson(detailData));
                continue;
              }
            }
          }
          syncedItems.add(item);
        }

        return Success(
          SaleDto(
            id: updatedSale.id > 0 ? updatedSale.id : id,
            invoiceNumber: updatedSale.invoiceNumber,
            customerId: updatedSale.customerId,
            customerName: updatedSale.customerName ?? sale.customerName,
            warehouseId: updatedSale.warehouseId,
            warehouseName: updatedSale.warehouseName ?? sale.warehouseName,
            saleDate: updatedSale.saleDate,
            dueDate: updatedSale.dueDate,
            subtotal: updatedSale.subtotal > 0 ? updatedSale.subtotal : sale.subtotal,
            discount: updatedSale.discount,
            tax: updatedSale.tax,
            transportCharge: updatedSale.transportCharge,
            totalAmount: updatedSale.totalAmount > 0 ? updatedSale.totalAmount : sale.totalAmount,
            paidAmount: updatedSale.paidAmount,
            status: updatedSale.status,
            paymentStatus: updatedSale.paymentStatus,
            notes: updatedSale.notes,
            items: syncedItems,
          ),
        );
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

  Future<Result<bool>> updatePaymentStatus(int id, String paymentStatus) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.update(ApiEndpoints.sales, id),
        'POST',
        {'Content-Type': 'application/json'},
        jsonEncode({'paymentStatus': paymentStatus}),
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

  Future<Result<bool>> deleteSale(int id) async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.delete(ApiEndpoints.sales, id),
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
