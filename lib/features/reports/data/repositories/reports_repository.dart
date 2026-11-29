import 'dart:convert';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/result/result.dart';
import 'package:durvaeco/core/utils/json_reader.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import 'package:durvaeco/features/reports/data/models/report_summary_dto.dart';

class ReportsRepository {
  final AuthenticatedApiClient _client;

  ReportsRepository(this._client);

  Future<Result<List<StockSummaryRowDto>>> getStockSummary() async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.stockBalances,
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final list = JsonReader.extractList(decoded);
        final rows = list.whereType<Map<String, dynamic>>().map((m) {
          return StockSummaryRowDto(
            categoryName: (m['categoryName'] ??
                    m['CategoryName'] ??
                    m['productName'] ??
                    m['ProductName'] ??
                    'General')
                .toString(),
            itemCount: 1,
            totalQuantity: (m['currentQuantity'] as num? ??
                    m['CurrentQuantity'] as num? ??
                    0.0)
                .toDouble(),
            totalValuation:
                (m['totalValue'] as num? ?? m['TotalValue'] as num? ?? 0.0)
                    .toDouble(),
            lowStockCount:
                ((m['isLowStock'] as bool? ?? m['IsLowStock'] as bool?) == true)
                    ? 1
                    : 0,
          );
        }).toList();
        return Success(rows);
      }
      return Err(
        ServerFailure(
          response.statusCode,
          'Failed to load stock summary (${response.statusCode})',
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<List<ProductionSummaryRowDto>>> getProductionSummary() async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.productionOrders,
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final list = JsonReader.extractList(decoded);
        final rows = list.whereType<Map<String, dynamic>>().map((m) {
          return ProductionSummaryRowDto(
            orderNumber: (m['orderNumber'] ??
                    m['OrderNumber'] ??
                    m['productionNumber'] ??
                    m['ProductionNumber'] ??
                    m['orderCode'] ??
                    m['OrderCode'] ??
                    '')
                .toString(),
            productName: (m['productName'] ??
                    m['ProductName'] ??
                    (m['finishedProductId'] != null ||
                            m['FinishedProductId'] != null
                        ? 'Product #${m['finishedProductId'] ?? m['FinishedProductId']}'
                        : 'Finished Good'))
                .toString(),
            plannedQty: (m['plannedQuantity'] as num? ??
                    m['PlannedQuantity'] as num? ??
                    0.0)
                .toDouble(),
            producedQty: (m['producedQuantity'] as num? ??
                    m['ProducedQuantity'] as num? ??
                    0.0)
                .toDouble(),
            goodQty: (m['goodQuantity'] as num? ??
                    m['GoodQuantity'] as num? ??
                    0.0)
                .toDouble(),
            rejectQty: (m['rejectedQuantity'] as num? ??
                    m['RejectedQuantity'] as num? ??
                    0.0)
                .toDouble(),
            status: (m['status'] ?? m['Status'] ?? 'PLANNED').toString(),
          );
        }).toList();
        return Success(rows);
      }
      return Err(
        ServerFailure(
          response.statusCode,
          'Failed to load production summary (${response.statusCode})',
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }

  Future<Result<List<SalesSummaryRowDto>>> getSalesSummary() async {
    try {
      final response = await _client.invokeAPI(
        ApiEndpoints.sales,
        'GET',
        {'Content-Type': 'application/json'},
        null,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        final list = JsonReader.extractList(decoded);
        final rows = list.whereType<Map<String, dynamic>>().map((m) {
          final subtotal =
              (m['subtotal'] as num? ?? m['Subtotal'] as num? ?? 0.0)
                  .toDouble();
          final discount =
              (m['discount'] as num? ?? m['Discount'] as num? ?? 0.0)
                  .toDouble();
          final tax = (m['tax'] as num? ?? m['Tax'] as num? ?? 0.0).toDouble();
          final total =
              (m['totalAmount'] as num? ?? m['TotalAmount'] as num? ?? 0.0)
                  .toDouble();
          final paymentStatus =
              (m['paymentStatus'] ?? m['PaymentStatus'] ?? '')
                  .toString()
                  .toUpperCase();
          final rawPaid =
              (m['paidAmount'] as num? ?? m['PaidAmount'] as num?)?.toDouble();
          final paid = rawPaid ?? (paymentStatus == 'PAID' ? total : 0.0);
          return SalesSummaryRowDto(
            periodOrCustomer: (m['customerName'] ??
                    m['CustomerName'] ??
                    m['invoiceNumber'] ??
                    m['InvoiceNumber'] ??
                    'Customer')
                .toString(),
            invoiceCount: 1,
            subtotal: subtotal > 0 ? subtotal : total,
            discount: discount,
            tax: tax,
            grandTotal: total,
            paidAmount: paid,
            outstandingBalance: (total - paid).clamp(0.0, double.infinity),
          );
        }).toList();
        return Success(rows);
      }
      return Err(
        ServerFailure(
          response.statusCode,
          'Failed to load sales summary (${response.statusCode})',
        ),
      );
    } catch (e) {
      return Err(Failure.fromException(e));
    }
  }
}
