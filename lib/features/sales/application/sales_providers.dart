import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:durvaeco/features/auth/application/auth_providers.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import 'package:durvaeco/features/sales/data/models/customer_payment_dto.dart';
import 'package:durvaeco/features/sales/data/models/sale_dto.dart';
import 'package:durvaeco/features/sales/data/repositories/customer_payment_repository.dart';
import 'package:durvaeco/features/sales/data/repositories/sales_repository.dart';

final salesRepositoryProvider = Provider<SalesRepository>((ref) {
  final client = ref.watch(authenticatedApiClientProvider) as AuthenticatedApiClient;
  return SalesRepository(client);
});

final customerPaymentRepositoryProvider = Provider<CustomerPaymentRepository>((ref) {
  final client = ref.watch(authenticatedApiClientProvider) as AuthenticatedApiClient;
  return CustomerPaymentRepository(client);
});

SaleDto _reconcileSalePayments(SaleDto sale, List<CustomerPaymentDto> payments) {
  final paidFromReceipts = payments
      .where((p) => p.saleId == sale.id)
      .fold<double>(0.0, (sum, p) => sum + p.amount);
  final effectivePaid = paidFromReceipts > sale.paidAmount ? paidFromReceipts : sale.paidAmount;
  if (effectivePaid <= 0) return sale;

  final effectiveStatus = (sale.totalAmount > 0 && effectivePaid >= sale.totalAmount - 0.01)
      ? 'PAID'
      : 'PARTIALLY_PAID';

  return SaleDto(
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
    totalAmount: sale.totalAmount,
    paidAmount: effectivePaid,
    status: sale.status,
    paymentStatus: effectiveStatus,
    notes: sale.notes,
    items: sale.items,
  );
}

final salesListProvider = FutureProvider.autoDispose<List<SaleDto>>((ref) async {
  final repo = ref.watch(salesRepositoryProvider);
  final payRepo = ref.watch(customerPaymentRepositoryProvider);
  final result = await repo.getAll();
  final payResult = await payRepo.getAll();
  final payments = payResult.dataOrNull ?? const <CustomerPaymentDto>[];

  return result.when(
    success: (sales) => sales.map((s) => _reconcileSalePayments(s, payments)).toList(),
    failure: (failure) => throw Exception(failure.message),
  );
});

final saleDetailProvider = FutureProvider.autoDispose.family<SaleDto, int>((ref, id) async {
  final repo = ref.watch(salesRepositoryProvider);
  final payRepo = ref.watch(customerPaymentRepositoryProvider);
  final result = await repo.getById(id);
  final payResult = await payRepo.getAll(saleId: id);
  final payments = (payResult.dataOrNull ?? const <CustomerPaymentDto>[])
      .where((p) => p.saleId == id)
      .toList();

  return result.when(
    success: (sale) => _reconcileSalePayments(sale, payments),
    failure: (failure) => throw Exception(failure.message),
  );
});

final customerPaymentsProvider = FutureProvider.autoDispose.family<List<CustomerPaymentDto>, int?>((ref, customerId) async {
  final repo = ref.watch(customerPaymentRepositoryProvider);
  final result = await repo.getAll(customerId: customerId);
  return result.when(
    success: (payments) => payments,
    failure: (failure) => throw Exception(failure.message),
  );
});

final salePaymentsProvider = FutureProvider.autoDispose.family<List<CustomerPaymentDto>, int>((ref, saleId) async {
  final repo = ref.watch(customerPaymentRepositoryProvider);
  final result = await repo.getAll(saleId: saleId);
  return result.when(
    success: (payments) => payments,
    failure: (failure) => throw Exception(failure.message),
  );
});

final allCustomerPaymentsProvider = FutureProvider.autoDispose<List<CustomerPaymentDto>>((ref) async {
  final repo = ref.watch(customerPaymentRepositoryProvider);
  final result = await repo.getAll();
  return result.when(
    success: (payments) => payments,
    failure: (failure) => throw Exception(failure.message),
  );
});

final customerPaymentDetailProvider = FutureProvider.autoDispose.family<CustomerPaymentDto, int>((ref, id) async {
  final repo = ref.watch(customerPaymentRepositoryProvider);
  final result = await repo.getCustomerPaymentById(id);
  return result.when(
    success: (payment) => payment,
    failure: (failure) => throw Exception(failure.message),
  );
});

