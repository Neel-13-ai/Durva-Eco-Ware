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
import 'package:durvaeco/features/partners/data/models/customer_dto.dart';
import 'package:durvaeco/features/partners/data/repositories/customer_repository.dart';
import 'package:durvaeco/features/partners/presentation/screens/customers/customer_detail_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/customers/customer_form_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/customers/customer_list_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/testing.dart';

import '../../support/fakes.dart';

void main() {
  const baseUrl = 'https://api-dev.durvaecoware.com';

  group('CustomerDto & CustomerRepository CRUD', () {
    test('toApiJson omits id and isActive on create, includes isActive on update', () {
      const dto = CustomerDto(
        id: 0,
        customerCode: 'CUST-100',
        customerName: 'Green Horizon Retail',
        companyName: 'Green Horizon LLP',
        phone: '',
        email: null,
        state: 'Gujarat',
        zipCode: '395007',
        creditLimit: 50000,
        openingBalance: 1200,
        isActive: true,
      );

      final createPayload = dto.toApiJson(isUpdate: false);
      expect(createPayload.containsKey('id'), isFalse);
      expect(createPayload.containsKey('isActive'), isFalse);
      expect(createPayload.containsKey('phone'), isFalse);
      expect(createPayload.containsKey('email'), isFalse);
      expect(createPayload['customerCode'], 'CUST-100');
      expect(createPayload['companyName'], 'Green Horizon LLP');
      expect(createPayload['state'], 'Gujarat');
      expect(createPayload['zipCode'], '395007');
      expect(createPayload['creditLimit'], 50000);
      expect(createPayload['openingBalance'], 1200);

      final updatePayload = dto.copyWith(id: 5, isActive: false).toApiJson(isUpdate: true);
      expect(updatePayload.containsKey('id'), isFalse);
      expect(updatePayload['isActive'], false);
    });

    test('create, update, delete use expected endpoints, handle message-only update, and map errors', () async {
      String? lastDeleteBody;
      var failWith404 = false;
      var throwSocket = false;

      final mockClient = MockClient((request) async {
        if (throwSocket) {
          throw const SocketException('Network unreachable');
        }
        if (failWith404) {
          return jsonResponse(404, {'message': 'Customer not found'});
        }
        if (request.url.path == ApiEndpoints.customers && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body.containsKey('isActive'), isFalse);
          return jsonResponse(201, {
            'data': {
              'id': 12,
              'customerCode': 'CUST-12',
              'customerName': 'Eco Mart',
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.customers, 12)) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body['isActive'], false);
          return jsonResponse(200, {'message': 'Updated successfully'});
        }
        if (request.url.path == ApiEndpoints.delete(ApiEndpoints.customers, 12)) {
          lastDeleteBody = request.body;
          return jsonResponse(200, {'success': true});
        }
        return jsonResponse(404, {'message': 'Not found'});
      });

      final session = SessionManager(secureStore: InMemorySecureStore());
      final api = AuthenticatedApiClient(basePath: baseUrl, session: session)
        ..client = mockClient;
      final repo = CustomerRepository(api);

      final createRes = await repo.create(
        const CustomerDto(id: 0, customerCode: 'CUST-12', customerName: 'Eco Mart'),
      );
      expect(createRes.isSuccess, isTrue);
      expect(createRes.dataOrNull?.id, 12);

      final updateRes = await repo.update(
        12,
        const CustomerDto(
          id: 12,
          customerCode: 'CUST-12',
          customerName: 'Eco Mart Updated',
          isActive: false,
        ),
      );
      expect(updateRes.isSuccess, isTrue);
      expect(updateRes.dataOrNull?.customerName, 'Eco Mart Updated');
      expect(updateRes.dataOrNull?.isActive, false);

      final delRes = await repo.delete(12);
      expect(delRes.isSuccess, isTrue);
      expect(lastDeleteBody, '{}');

      failWith404 = true;
      final updateNotFound = await repo.update(
        99,
        const CustomerDto(id: 99, customerCode: 'C99', customerName: 'Missing'),
      );
      expect(updateNotFound.isSuccess, isFalse);
      expect(updateNotFound.failureOrNull?.message, 'Customer not found');

      final deleteNotFound = await repo.delete(99);
      expect(deleteNotFound.isSuccess, isFalse);
      expect(deleteNotFound.failureOrNull?.message, 'Customer not found');

      throwSocket = true;
      final netRes = await repo.getAll();
      expect(netRes.isSuccess, isFalse);
      expect(netRes.failureOrNull, isA<NetworkFailure>());
    });
  });

  group('CustomerListScreen, CustomerDetailScreen & CustomerFormScreen UI', () {
    testWidgets('CustomerListScreen uses AppTopBar, tap-to-view, swipe-to-edit, and hold-to-delete on mobile', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = MockClient((request) async {
        if (request.url.path == ApiEndpoints.customers) {
          return jsonResponse(200, {
            'data': [
              {
                'id': 1,
                'customerCode': 'CUST-001',
                'customerName': 'Green Horizon Retail',
                'companyName': 'Green Horizon LLP',
                'phone': '9876543210',
                'city': 'Surat',
                'creditLimit': 25000.0,
                'isActive': true,
              },
            ],
          });
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const CustomerListScreen(),
          ),
          GoRoute(
            path: '/partners/customers/:id',
            builder: (_, state) =>
                Scaffold(body: Text('View ${state.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/partners/customers/:id/edit',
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
      expect(find.text('Customers Master'), findsOneWidget);
      expect(find.text('Green Horizon Retail'), findsOneWidget);
      expect(find.text('CUST-001 · Green Horizon LLP'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(tester.takeException(), isNull);

      // Long press opens Delete Customer confirmation directly (no bottom sheet)
      await tester.longPress(find.text('Green Horizon Retail'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Customer'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Swipe right opens Edit route without dismissing the card
      await tester.drag(
        find.text('Green Horizon Retail'),
        const Offset(300, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit 1'), findsOneWidget);

      // Navigate back and tap card to open Detail route
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Green Horizon Retail'));
      await tester.pumpAndSettle();
      expect(find.text('View 1'), findsOneWidget);
    });

    testWidgets('CustomerDetailScreen fetches full details via GET /api/customers/{id} and shows Edit/Delete actions', (tester) async {
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.customers}/5' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 5,
              'customerCode': 'CUST-005',
              'customerName': 'Existing Customer',
              'companyName': 'Existing Co',
              'contactPerson': 'Neha Patel',
              'phone': '9876543210',
              'email': 'billing@example.com',
              'address': '44 Ring Road',
              'city': 'Surat',
              'state': 'Gujarat',
              'zipCode': '395002',
              'taxNumber': '24AABCU9603R1ZM',
              'creditLimit': 75000.0,
              'openingBalance': 1500.0,
              'isActive': true,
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
            home: const CustomerDetailScreen(customerId: 5),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Customer Details'), findsOneWidget);
      expect(find.text('Existing Customer'), findsOneWidget);
      expect(find.text('CUST-005'), findsOneWidget);
      expect(find.byTooltip('Edit Customer'), findsOneWidget);
      expect(find.text('Delete Customer'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('₹75000.00'), 150);
      expect(find.text('₹75000.00'), findsOneWidget);
      expect(find.text('₹1500.00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CustomerFormScreen validates email live, renders SwitchListTile cleanly, and saves all fields without id', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Map<String, dynamic>? updatedPayload;
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.customers}/5' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 5,
              'customerCode': 'CUST-005',
              'customerName': 'Existing Customer',
              'companyName': 'Existing Co',
              'phone': '9876543210',
              'email': 'valid@example.com',
              'state': 'Gujarat',
              'zipCode': '395002',
              'creditLimit': 50000.0,
              'openingBalance': 1500.0,
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.customers, 5)) {
          updatedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(200, {'message': 'Updated'});
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(
            path: '/partners/customers',
            builder: (_, __) => const Scaffold(body: Text('Customers List')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, __) => const CustomerFormScreen(customerId: 5),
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
      expect(tester.takeException(), isNull);
      expect(find.text('Edit Customer'), findsOneWidget);
      expect(find.text('Update Customer'), findsOneWidget);

      // Live email validation
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address'),
        'bad-email',
      );
      await tester.pump();
      expect(find.text('Enter a valid email address'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address'),
        'billing@existing.com',
      );
      await tester.pump();
      expect(find.text('Enter a valid email address'), findsNothing);

      // Update ZIP code and submit
      await tester.scrollUntilVisible(
        find.widgetWithText(TextFormField, 'ZIP / PIN Code'),
        150,
        scrollable: find.descendant(
          of: find.byType(Form),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'ZIP / PIN Code'),
        '395007',
      );
      await tester.tap(find.text('Update Customer'));
      await tester.pumpAndSettle();

      expect(updatedPayload, isNotNull);
      expect(updatedPayload!.containsKey('id'), isFalse);
      expect(updatedPayload!['email'], 'billing@existing.com');
      expect(updatedPayload!['zipCode'], '395007');
      expect(updatedPayload!['state'], 'Gujarat');
      expect(updatedPayload!['creditLimit'], 50000.0);
      expect(updatedPayload!['openingBalance'], 1500.0);
      expect(updatedPayload!['isActive'], true);
    });
  });
}
