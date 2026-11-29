import 'dart:convert';
import 'dart:io';

import 'package:durvaeco/app/theme/app_theme.dart';
import 'package:durvaeco/core/config/app_config.dart';
import 'package:durvaeco/core/constants/api_endpoints.dart';
import 'package:durvaeco/core/error/failure.dart';
import 'package:durvaeco/core/providers.dart';
import 'package:durvaeco/features/auth/application/auth_providers.dart';
import 'package:durvaeco/features/auth/data/authenticated_api_client.dart';
import 'package:durvaeco/features/auth/data/session_manager.dart';
import 'package:durvaeco/features/sales/application/sales_form_controller.dart';
import 'package:durvaeco/features/sales/data/models/customer_payment_dto.dart';
import 'package:durvaeco/features/sales/data/models/sale_dto.dart';
import 'package:durvaeco/features/sales/data/repositories/sales_repository.dart';
import 'package:durvaeco/features/sales/presentation/screens/sales_detail_screen.dart';
import 'package:durvaeco/features/sales/presentation/screens/sales_form_screen.dart';
import 'package:durvaeco/features/sales/presentation/screens/sales_list_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/testing.dart';

import '../../support/fakes.dart';

void main() {
  group('SaleDetailDto & Line Item Calculations', () {
    test('computes line total with quantity, unit rate, discount and tax accurately', () {
      const item = SaleDetailDto(
        id: 1,
        saleId: 10,
        productId: 5,
        productName: 'Bagasse Plate 10-inch',
        quantity: 500,
        unitPrice: 4.50,
        discount: 50.0,
        tax: 110.0,
      );

      // (500 * 4.5) - 50 + 110 = 2250 - 50 + 110 = 2310
      expect(item.lineTotal, equals(2310.0));
      expect(item.productName, equals('Bagasse Plate 10-inch'));
    });

    test('serializes and deserializes line item correctly', () {
      final json = {
        'id': 101,
        'saleId': 50,
        'productId': 12,
        'productName': 'Eco Bowl 250ml',
        'quantity': 1000.0,
        'unitPrice': 3.20,
        'discount': 100.0,
        'tax': 155.0,
      };

      final item = SaleDetailDto.fromJson(json);
      expect(item.id, equals(101));
      expect(item.productId, equals(12));
      expect(item.quantity, equals(1000.0));
      expect(item.unitPrice, equals(3.20));

      final serialized = item.toJson();
      expect(serialized['id'], equals(101));
      expect(serialized['quantity'], equals(1000.0));
    });
  });

  group('SaleDto Lifecycle & Invoice Calculations', () {
    test('computes outstanding balance and detects overdue state correctly', () {
      final pastDate = DateTime.now().subtract(const Duration(days: 5));
      final sale = SaleDto(
        id: 1,
        invoiceNumber: 'INV-2026-001',
        customerId: 2,
        warehouseId: 1,
        saleDate: DateTime.now().subtract(const Duration(days: 35)),
        dueDate: pastDate,
        subtotal: 10000.0,
        discount: 500.0,
        tax: 1710.0,
        transportCharge: 300.0,
        totalAmount: 11510.0,
        paidAmount: 5000.0,
        status: 'CONFIRMED',
        paymentStatus: 'PARTIALLY_PAID',
      );

      expect(sale.outstandingBalance, equals(6510.0));
      expect(sale.isOverdue, isTrue);
    });

    test('paid invoice is not marked overdue even if due date has passed', () {
      final pastDate = DateTime.now().subtract(const Duration(days: 5));
      final paidSale = SaleDto(
        id: 2,
        invoiceNumber: 'INV-2026-002',
        customerId: 2,
        warehouseId: 1,
        saleDate: DateTime.now().subtract(const Duration(days: 35)),
        dueDate: pastDate,
        totalAmount: 10000.0,
        paidAmount: 10000.0,
        status: 'CONFIRMED',
        paymentStatus: 'PAID',
      );

      expect(paidSale.outstandingBalance, equals(0.0));
      expect(paidSale.isOverdue, isFalse);
    });
  });

  group('CustomerPaymentDto Model', () {
    test('converts from and to JSON accurately', () {
      final json = {
        'id': 7,
        'receiptNumber': 'REC-9001',
        'customerId': 4,
        'customerName': 'Green Bistro Ltd',
        'saleId': 12,
        'invoiceNumber': 'INV-1002',
        'paymentDate': '2026-09-01T10:00:00.000Z',
        'amount': 25000.0,
        'paymentMethodId': 2,
        'paymentMethodName': 'Bank NEFT',
        'referenceNo': 'NEFT-889977',
      };

      final payment = CustomerPaymentDto.fromJson(json);
      expect(payment.id, equals(7));
      expect(payment.receiptNumber, equals('REC-9001'));
      expect(payment.amount, equals(25000.0));
      expect(payment.customerName, equals('Green Bistro Ltd'));

      final outJson = payment.toJson();
      expect(outJson['receiptNumber'], equals('REC-9001'));
      expect(outJson['amount'], equals(25000.0));
    });
  });

  group('SalesFormState Rollup Calculations', () {
    test('aggregates items subtotal, total tax and grand total with transport charges', () {
      const state = SalesFormState(
        transportCharge: 450.0,
        items: [
          SaleDetailDto(
            id: 1,
            saleId: 0,
            productId: 1,
            quantity: 200,
            unitPrice: 5.0,
            discount: 50.0,
            tax: 95.0,
          ), // subtotal: 1000 - 50 = 950, tax: 95
          SaleDetailDto(
            id: 2,
            saleId: 0,
            productId: 2,
            quantity: 100,
            unitPrice: 10.0,
            discount: 0.0,
            tax: 100.0,
          ), // subtotal: 1000, tax: 100
        ],
      );

      // itemsSubtotal = 950 + 1000 = 1950
      // itemsTax = 95 + 100 = 195
      // grandTotal = 1950 + 195 + 450 = 2595
      expect(state.itemsSubtotal, equals(1950.0));
      expect(state.itemsTax, equals(195.0));
      expect(state.grandTotal, equals(2595.0));
    });
  });

  group('SaleDto.toApiJson & SalesRepository CRUD', () {
    const baseUrl = 'https://api-dev.durvaecoware.com';

    test('toApiJson omits id, createdBy, and productName', () {
      final sale = SaleDto(
        id: 5,
        invoiceNumber: 'INV-500',
        customerId: 2,
        warehouseId: 1,
        saleDate: DateTime(2026, 11, 28),
        subtotal: 1000,
        tax: 180,
        totalAmount: 1180,
        items: const [
          SaleDetailDto(
            id: 9,
            saleId: 5,
            productId: 3,
            productName: 'Eco Plate',
            quantity: 100,
            unitPrice: 10,
            tax: 180,
          ),
        ],
      );

      final createJson = sale.toApiJson(isUpdate: false);
      expect(createJson.containsKey('id'), isFalse);
      expect(createJson['createdBy'], 1);
      expect(createJson.containsKey('saleDetails'), isFalse);
      final detailJson = sale.items.first.toApiJson();
      expect(detailJson.containsKey('id'), isFalse);
      expect(detailJson.containsKey('productName'), isFalse);

      final updateJson = sale.toApiJson(isUpdate: true);
      expect(updateJson.containsKey('id'), isFalse);
      expect(updateJson.containsKey('createdBy'), isFalse);
      expect(updateJson.containsKey('saleDetails'), isFalse);
    });

    test('createSale, updateSale, deleteSale handle message-only update, {} delete body, and errors', () async {
      String? lastDeleteBody;
      var failWith404 = false;
      var throwSocket = false;

      final mockClient = MockClient((request) async {
        if (throwSocket) {
          throw const SocketException('Network unreachable');
        }
        if (failWith404) {
          return jsonResponse(404, {'message': 'Invoice not found'});
        }
        if (request.url.path == ApiEndpoints.sales && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          return jsonResponse(201, {
            'data': {
              'id': 21,
              'invoiceNumber': 'INV-021',
              'customerId': 2,
              'warehouseId': 1,
              'subtotal': 1000.0,
              'totalAmount': 1000.0,
            },
          });
        }
        if (request.url.path == ApiEndpoints.saleDetails && request.method == 'POST') {
          return jsonResponse(201, {
            'data': {
              'id': 31,
              'saleId': 21,
              'productId': 3,
              'quantity': 100.0,
              'unitPrice': 10.0,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.sales, 21)) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          return jsonResponse(200, {'message': 'Invoice updated'});
        }
        if (request.url.path == ApiEndpoints.delete(ApiEndpoints.sales, 21)) {
          lastDeleteBody = request.body;
          return jsonResponse(200, {'success': true});
        }
        return jsonResponse(404, {'message': 'Not found'});
      });

      final session = SessionManager(secureStore: InMemorySecureStore());
      final api = AuthenticatedApiClient(basePath: baseUrl, session: session)
        ..client = mockClient;
      final repo = SalesRepository(api);

      final sale = SaleDto(
        id: 0,
        invoiceNumber: 'INV-021',
        customerId: 2,
        warehouseId: 1,
        saleDate: DateTime(2026, 11, 28),
        subtotal: 1000,
        totalAmount: 1000,
        items: const [
          SaleDetailDto(id: 0, saleId: 0, productId: 3, quantity: 100, unitPrice: 10),
        ],
      );

      final createRes = await repo.createSale(sale);
      expect(createRes.isSuccess, isTrue);
      expect(createRes.dataOrNull?.id, 21);
      expect(createRes.dataOrNull?.items.length, 1);

      final updateRes = await repo.updateSale(
        21,
        SaleDto(
          id: 21,
          invoiceNumber: 'INV-021-REV',
          customerId: 2,
          warehouseId: 1,
          saleDate: DateTime(2026, 11, 28),
          totalAmount: 1200,
        ),
      );
      expect(updateRes.isSuccess, isTrue);
      expect(updateRes.dataOrNull?.invoiceNumber, 'INV-021-REV');

      final delRes = await repo.deleteSale(21);
      expect(delRes.isSuccess, isTrue);
      expect(lastDeleteBody, '{}');

      failWith404 = true;
      final notFound = await repo.deleteSale(99);
      expect(notFound.isSuccess, isFalse);
      expect(notFound.failureOrNull?.message, 'Invoice not found');

      throwSocket = true;
      final netErr = await repo.getAll();
      expect(netErr.isSuccess, isFalse);
      expect(netErr.failureOrNull, isA<NetworkFailure>());
    });
  });

  group('SalesListScreen, SalesDetailScreen & SalesFormScreen UI', () {
    const baseUrl = 'https://api-dev.durvaecoware.com';

    testWidgets('SalesListScreen uses AppTopBar, tap-to-view, swipe-to-edit, and hold-to-delete on mobile', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var deletedOnServer = false;
      final client = MockClient((request) async {
        if (request.url.path == ApiEndpoints.sales) {
          return jsonResponse(200, {
            'data': deletedOnServer
                ? <Map<String, dynamic>>[]
                : [
                    {
                      'id': 11,
                      'invoiceNumber': 'INV-011',
                      'customerId': 1,
                      'customerName': 'Green Mart',
                      'warehouseId': 1,
                      'saleDate': '2026-11-28T00:00:00.000Z',
                      'totalAmount': 2500.0,
                      'paidAmount': 0.0,
                      'paymentStatus': 'PENDING',
                    },
                  ],
          });
        }
        if (request.url.path == ApiEndpoints.customers) {
          return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
        }
        if (request.url.path == ApiEndpoints.delete(ApiEndpoints.sales, 11)) {
          deletedOnServer = true;
          return jsonResponse(200, {'success': true});
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, __) => const SalesListScreen()),
          GoRoute(
            path: '/sales/:id',
            builder: (_, state) =>
                Scaffold(body: Text('View ${state.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/sales/:id/edit',
            builder: (_, state) =>
                Scaffold(body: Text('Edit ${state.pathParameters['id']}')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(apiBaseUrl: baseUrl, environment: AppEnvironment.dev),
            ),
            httpClientProvider.overrideWithValue(client),
            secureStoreProvider.overrideWithValue(InMemorySecureStore()),
          ],
          child: MaterialApp.router(
            theme: buildAppTheme(),
            routerConfig: router,
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(AppTopBar), findsOneWidget);
      expect(find.byType(AppTopBarAddAction), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Sales & Invoicing'), findsOneWidget);
      expect(find.text('INV-011'), findsOneWidget);
      expect(find.text('Green Mart'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Swipe right opens Edit route without dismissing card
      await tester.drag(find.text('INV-011'), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Edit 11'), findsOneWidget);

      // Navigate back and tap card to open Detail route
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('INV-011'));
      await tester.pumpAndSettle();
      expect(find.text('View 11'), findsOneWidget);

      // Navigate back, long press and confirm void -> updates list immediately
      router.pop();
      await tester.pumpAndSettle();
      await tester.longPress(find.text('INV-011'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Invoice?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete Invoice'));
      await tester.pumpAndSettle();
      expect(find.text('INV-011'), findsNothing);
      expect(find.text('No sales invoices yet'), findsOneWidget);
    });

    testWidgets('SalesDetailScreen fetches invoice and shows AppTopBar Edit & bottom Delete Invoice', (tester) async {
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.sales}/11' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 11,
              'invoiceNumber': 'INV-011',
              'customerId': 1,
              'customerName': 'Green Mart',
              'warehouseId': 1,
              'warehouseName': 'Main Warehouse',
              'saleDate': '2026-11-28T00:00:00.000Z',
              'subtotal': 2000.0,
              'tax': 360.0,
              'totalAmount': 2360.0,
              'paidAmount': 0.0,
              'status': 'CONFIRMED',
              'paymentStatus': 'PENDING',
            },
          });
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(apiBaseUrl: baseUrl, environment: AppEnvironment.dev),
            ),
            httpClientProvider.overrideWithValue(client),
            secureStoreProvider.overrideWithValue(InMemorySecureStore()),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const SalesDetailScreen(saleId: 11),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('INV-011'), findsNWidgets(2));
      expect(find.text('Green Mart'), findsOneWidget);
      expect(find.byTooltip('Edit Invoice'), findsOneWidget);
      expect(find.text('Delete Invoice'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SalesFormScreen loads via saleId and submits cleanly without id', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Map<String, dynamic>? updatedPayload;
      final client = MockClient((request) async {
        if (request.url.path == ApiEndpoints.customers) {
          return jsonResponse(200, {
            'data': [
              {'id': 1, 'customerCode': 'C1', 'customerName': 'Green Mart', 'isActive': true},
            ],
          });
        }
        if (request.url.path == ApiEndpoints.warehouses) {
          return jsonResponse(200, {
            'data': [
              {'id': 1, 'name': 'Main Warehouse', 'code': 'WH-1', 'address': ''},
            ],
          });
        }
        if (request.url.path == ApiEndpoints.products) {
          return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
        }
        if (request.url.path == '${ApiEndpoints.sales}/11' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 11,
              'invoiceNumber': 'INV-011',
              'customerId': 1,
              'warehouseId': 1,
              'saleDate': '2026-11-28T00:00:00.000Z',
              'subtotal': 1000.0,
              'totalAmount': 1000.0,
              'items': [
                {
                  'id': 5,
                  'saleId': 11,
                  'productId': 1,
                  'productName': 'Eco Plate',
                  'quantity': 100.0,
                  'unitPrice': 10.0,
                },
              ],
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.sales, 11)) {
          updatedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(200, {'message': 'Updated'});
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(path: '/sales', builder: (_, __) => const Scaffold(body: Text('Sales'))),
          GoRoute(path: '/edit', builder: (_, __) => const SalesFormScreen(saleId: 11)),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(apiBaseUrl: baseUrl, environment: AppEnvironment.dev),
            ),
            httpClientProvider.overrideWithValue(client),
            secureStoreProvider.overrideWithValue(InMemorySecureStore()),
          ],
          child: MaterialApp.router(
            theme: buildAppTheme(),
            routerConfig: router,
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Edit Invoice'), findsOneWidget);
      expect(find.text('Update Invoice'), findsOneWidget);

      await tester.tap(find.text('Update Invoice'));
      await tester.pumpAndSettle();

      expect(updatedPayload, isNotNull);
      expect(updatedPayload!.containsKey('id'), isFalse);
      expect(updatedPayload!['invoiceNumber'], 'INV-011');
      expect(updatedPayload!['customerId'], 1);
    });
  });
}
