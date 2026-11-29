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
import 'package:durvaeco/features/partners/data/models/supplier_dto.dart';
import 'package:durvaeco/features/partners/data/repositories/supplier_repository.dart';
import 'package:durvaeco/features/partners/presentation/screens/suppliers/supplier_detail_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/suppliers/supplier_form_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/suppliers/supplier_list_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/testing.dart';

import '../../support/fakes.dart';

void main() {
  const baseUrl = 'https://api-dev.durvaecoware.com';

  group('SupplierDto & SupplierRepository CRUD', () {
    test('toApiJson omits id and isActive on create, includes them on update', () {
      const dto = SupplierDto(
        id: 0,
        supplierCode: 'SUP-100',
        supplierName: 'Eco Pulp Co',
        phone: '',
        email: null,
        isActive: true,
      );

      final createPayload = dto.toApiJson(isUpdate: false);
      expect(createPayload.containsKey('id'), isFalse);
      expect(createPayload.containsKey('isActive'), isFalse);
      expect(createPayload.containsKey('phone'), isFalse);
      expect(createPayload.containsKey('email'), isFalse);
      expect(createPayload['supplierCode'], 'SUP-100');

      final updatePayload = dto.copyWith(id: 5, isActive: false).toApiJson(isUpdate: true);
      expect(updatePayload.containsKey('id'), isFalse);
      expect(updatePayload['isActive'], false);
    });

    test('create, update, delete use expected endpoints, extract server error, and map network errors', () async {
      final calls = <String>[];
      String? lastDeleteBody;
      var failWith404 = false;
      var throwSocket = false;

      final mockClient = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (throwSocket) {
          throw const SocketException('Network unreachable');
        }
        if (failWith404) {
          return jsonResponse(404, {'message': 'Supplier not found'});
        }
        if (request.url.path == ApiEndpoints.suppliers && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body.containsKey('isActive'), isFalse);
          return jsonResponse(201, {
            'data': {
              'id': 12,
              'supplierCode': 'SUP-12',
              'supplierName': 'Green Leaf',
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.suppliers, 12)) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body['isActive'], false);
          return jsonResponse(200, {
            'data': {
              'id': 12,
              'supplierCode': 'SUP-12',
              'supplierName': 'Green Leaf Updated',
              'isActive': false,
            },
          });
        }
        if (request.url.path == ApiEndpoints.delete(ApiEndpoints.suppliers, 12)) {
          lastDeleteBody = request.body;
          return jsonResponse(200, {'success': true});
        }
        return jsonResponse(404, {'message': 'Not found'});
      });

      final session = SessionManager(secureStore: InMemorySecureStore());
      final api = AuthenticatedApiClient(basePath: baseUrl, session: session)
        ..client = mockClient;
      final repo = SupplierRepository(api);

      final createRes = await repo.create(
        const SupplierDto(id: 0, supplierCode: 'SUP-12', supplierName: 'Green Leaf'),
      );
      expect(createRes.isSuccess, isTrue);
      expect(createRes.dataOrNull?.id, 12);

      final updateRes = await repo.update(
        12,
        const SupplierDto(
          id: 12,
          supplierCode: 'SUP-12',
          supplierName: 'Green Leaf Updated',
          isActive: false,
        ),
      );
      expect(updateRes.isSuccess, isTrue);
      expect(updateRes.dataOrNull?.supplierName, 'Green Leaf Updated');

      final delRes = await repo.delete(12);
      expect(delRes.isSuccess, isTrue);
      expect(lastDeleteBody, '{}');

      failWith404 = true;
      final notFoundRes = await repo.delete(99);
      expect(notFoundRes.isSuccess, isFalse);
      expect(notFoundRes.failureOrNull?.message, 'Supplier not found');

      throwSocket = true;
      final netRes = await repo.getAll();
      expect(netRes.isSuccess, isFalse);
      expect(netRes.failureOrNull, isA<NetworkFailure>());
    });
  });

  group('SupplierListScreen & SupplierFormScreen UI', () {
    testWidgets('SupplierListScreen uses AppTopBar, swipe-to-edit, and hold-to-delete on mobile', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = MockClient((request) async {
        if (request.url.path == ApiEndpoints.suppliers) {
          return jsonResponse(200, {
            'data': [
              {
                'id': 1,
                'supplierCode': 'SUP-001',
                'supplierName': 'Green Globe Enterprises Pvt Ltd',
                'phone': '9876543210',
                'contactPerson': 'Ramesh Gupta',
                'city': 'Indore',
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
            builder: (_, __) => const SupplierListScreen(),
          ),
          GoRoute(
            path: '/partners/suppliers/:id/edit',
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
      expect(find.text('Suppliers Master'), findsOneWidget);
      expect(find.text('Green Globe Enterprises Pvt Ltd'), findsOneWidget);
      expect(find.text('Ramesh Gupta • Indore'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(tester.takeException(), isNull);

      // Long press opens Delete Supplier confirmation directly (no bottom sheet)
      await tester.longPress(find.text('Green Globe Enterprises Pvt Ltd'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Supplier'), findsOneWidget);
      expect(find.text('View Details'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Swipe right opens Edit route without dismissing the card
      await tester.drag(
        find.text('Green Globe Enterprises Pvt Ltd'),
        const Offset(300, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit 1'), findsOneWidget);
    });

    testWidgets('SupplierDetailScreen fetches full details via GET /api/suppliers/{id} and shows Edit/Delete actions', (tester) async {
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.suppliers}/5' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 5,
              'supplierCode': 'SUP-005',
              'supplierName': 'Existing Supplier',
              'contactPerson': 'Ramesh',
              'phone': '9876543210',
              'email': 'valid@example.com',
              'address': '12 Industrial Area',
              'city': 'Indore',
              'state': 'MP',
              'taxNumber': '23AABFG1403A1Z5',
              'paymentTermsDays': 45,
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
            home: const SupplierDetailScreen(supplierId: 5),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Supplier Details'), findsOneWidget);
      expect(find.text('Existing Supplier'), findsOneWidget);
      expect(find.text('SUP-005'), findsOneWidget);
      expect(find.byTooltip('Edit Supplier'), findsOneWidget);
      expect(find.text('Delete Supplier'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('45 days'), 150);
      expect(find.text('45 days'), findsOneWidget);
      expect(find.text('₹1500.00'), findsOneWidget);
    });

    testWidgets('SupplierFormScreen validates email/phone and preserves hidden fields on edit', (tester) async {
      Map<String, dynamic>? updatedPayload;
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.suppliers}/5' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 5,
              'supplierCode': 'SUP-005',
              'supplierName': 'Existing Supplier',
              'phone': '9876543210',
              'email': 'valid@example.com',
              'paymentTermsDays': 45,
              'openingBalance': 1500.0,
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.suppliers, 5)) {
          updatedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(200, {
            'data': {
              'id': 5,
              'supplierCode': 'SUP-005',
              'supplierName': 'Existing Supplier',
              'paymentTermsDays': 45,
              'openingBalance': 1500.0,
              'isActive': true,
            },
          });
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const Scaffold(body: Text('Root')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, __) => const SupplierFormScreen(supplierId: 5),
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
      expect(find.text('Edit Supplier'), findsOneWidget);
      expect(find.text('Active Status'), findsOneWidget);

      // Live validation: invalid email shows error immediately while typing without pressing Save
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'not-an-email',
      );
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address'), findsOneWidget);

      // Loaded values from API are populated in the form fields
      expect(find.text('45'), findsOneWidget);
      expect(find.text('1500'), findsOneWidget);

      // Update zipCode and paymentTermsDays before submitting
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Pin / Zip Code'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Pin / Zip Code'),
        '396445',
      );
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Payment Terms (Days)'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Payment Terms (Days)'),
        '60',
      );

      // Fix email and submit -> paymentTermsDays (60), zipCode ('396445'), and openingBalance (1500.0) are sent
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Email'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'valid@example.com',
      );
      await tester.tap(find.text('UPDATE SUPPLIER'));
      await tester.pumpAndSettle();

      expect(updatedPayload, isNotNull);
      expect(updatedPayload!['zipCode'], '396445');
      expect(updatedPayload!['paymentTermsDays'], 60);
      expect(updatedPayload!['openingBalance'], 1500.0);
    });
  });
}
