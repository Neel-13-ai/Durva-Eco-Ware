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
import 'package:durvaeco/features/partners/data/models/transporter_dto.dart';
import 'package:durvaeco/features/partners/data/repositories/transporter_repository.dart';
import 'package:durvaeco/features/partners/presentation/screens/transporters/transporter_detail_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/transporters/transporter_form_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/transporters/transporter_list_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/testing.dart';

import '../../support/fakes.dart';

void main() {
  const baseUrl = 'https://api-dev.durvaecoware.com';

  group('TransporterDto & TransporterRepository CRUD', () {
    test('toApiJson omits id and isActive on create, includes isActive on update', () {
      const dto = TransporterDto(
        id: 0,
        transporterCode: 'TR-100',
        transporterName: 'Purohit Roadways',
        contactPerson: 'Guman Bhai',
        phone: '',
        email: null,
        address: 'Bilimora',
        gstNumber: '24AACFA0123A1Z5',
        isActive: true,
      );

      final createPayload = dto.toApiJson(isUpdate: false);
      expect(createPayload.containsKey('id'), isFalse);
      expect(createPayload.containsKey('isActive'), isFalse);
      expect(createPayload.containsKey('phone'), isFalse);
      expect(createPayload.containsKey('email'), isFalse);
      expect(createPayload.containsKey('gstNumber'), isFalse);
      expect(createPayload['transporterCode'], 'TR-100');
      expect(createPayload['transporterName'], 'Purohit Roadways');

      final updatePayload = dto.copyWith(id: 10, isActive: false).toApiJson(isUpdate: true);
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
          return jsonResponse(404, {'message': 'Transporter not found'});
        }
        if (request.url.path == ApiEndpoints.transporters && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body.containsKey('isActive'), isFalse);
          return jsonResponse(201, {
            'data': {
              'id': 10,
              'transporterCode': 'TR-001',
              'transporterName': 'Purohit Roadways',
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.transporters, 10)) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body['isActive'], false);
          return jsonResponse(200, {'message': 'Updated successfully'});
        }
        if (request.url.path == ApiEndpoints.delete(ApiEndpoints.transporters, 10)) {
          lastDeleteBody = request.body;
          return jsonResponse(200, {'success': true});
        }
        return jsonResponse(404, {'message': 'Not found'});
      });

      final session = SessionManager(secureStore: InMemorySecureStore());
      final api = AuthenticatedApiClient(basePath: baseUrl, session: session)
        ..client = mockClient;
      final repo = TransporterRepository(api);

      final createRes = await repo.create(
        const TransporterDto(
          id: 0,
          transporterCode: 'TR-001',
          transporterName: 'Purohit Roadways',
        ),
      );
      expect(createRes.isSuccess, isTrue);
      expect(createRes.dataOrNull?.id, 10);

      final updateRes = await repo.update(
        10,
        const TransporterDto(
          id: 10,
          transporterCode: 'TR-001',
          transporterName: 'Purohit Roadways Updated',
          isActive: false,
        ),
      );
      expect(updateRes.isSuccess, isTrue);
      expect(updateRes.dataOrNull?.transporterName, 'Purohit Roadways Updated');
      expect(updateRes.dataOrNull?.isActive, false);

      final delRes = await repo.delete(10);
      expect(delRes.isSuccess, isTrue);
      expect(lastDeleteBody, '{}');

      failWith404 = true;
      final updateNotFound = await repo.update(
        99,
        const TransporterDto(id: 99, transporterCode: 'T99', transporterName: 'Missing'),
      );
      expect(updateNotFound.isSuccess, isFalse);
      expect(updateNotFound.failureOrNull?.message, 'Transporter not found');

      final deleteNotFound = await repo.delete(99);
      expect(deleteNotFound.isSuccess, isFalse);
      expect(deleteNotFound.failureOrNull?.message, 'Transporter not found');

      throwSocket = true;
      final netRes = await repo.getAll();
      expect(netRes.isSuccess, isFalse);
      expect(netRes.failureOrNull, isA<NetworkFailure>());
    });
  });

  group('TransporterListScreen, TransporterDetailScreen & TransporterFormScreen UI', () {
    testWidgets('TransporterListScreen uses AppTopBar, tap-to-view, swipe-to-edit, and hold-to-delete on mobile', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = MockClient((request) async {
        if (request.url.path == ApiEndpoints.transporters) {
          return jsonResponse(200, {
            'data': [
              {
                'id': 10,
                'transporterCode': 'TR-001',
                'transporterName': 'Purohit Roadways',
                'contactPerson': 'Guman Bhai',
                'phone': '9426117715',
                'gstNumber': '24AACFA0123A1Z5',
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
            builder: (_, __) => const TransporterListScreen(),
          ),
          GoRoute(
            path: '/partners/transporters/:id',
            builder: (_, state) =>
                Scaffold(body: Text('View ${state.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/partners/transporters/:id/edit',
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
      expect(find.byIcon(Icons.local_shipping_outlined), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Transporters & Logistics'), findsOneWidget);
      expect(find.text('Purohit Roadways'), findsOneWidget);
      expect(find.text('TR-001 · Guman Bhai'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(tester.takeException(), isNull);

      // Long press opens Delete Transporter confirmation directly
      await tester.longPress(find.text('Purohit Roadways'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Transporter'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Swipe right opens Edit route without dismissing card
      await tester.drag(find.text('Purohit Roadways'), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Edit 10'), findsOneWidget);

      // Navigate back and tap card to open Detail route
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Purohit Roadways'));
      await tester.pumpAndSettle();
      expect(find.text('View 10'), findsOneWidget);
    });

    testWidgets('TransporterDetailScreen fetches via GET /api/transporters/{id} and shows Edit/Delete actions', (tester) async {
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.transporters}/10' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 10,
              'transporterCode': 'TR-001',
              'transporterName': 'Purohit Roadways',
              'contactPerson': 'Guman Bhai',
              'phone': '9426117715',
              'email': 'dispatch@purohit.com',
              'address': 'Opp ITI Bilimora',
              'gstNumber': '24AACFA0123A1Z5',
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
            home: const TransporterDetailScreen(transporterId: 10),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Transporter Details'), findsOneWidget);
      expect(find.text('Purohit Roadways'), findsOneWidget);
      expect(find.text('TR-001'), findsOneWidget);
      expect(find.text('Guman Bhai'), findsOneWidget);
      expect(find.text('Opp ITI Bilimora'), findsOneWidget);
      expect(find.byTooltip('Edit Transporter'), findsOneWidget);
      expect(find.text('Delete Transporter'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TransporterFormScreen loads via getById, validates email live, renders SwitchListTile cleanly, and updates without id', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Map<String, dynamic>? updatedPayload;
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.transporters}/10' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 10,
              'transporterCode': 'TR-001',
              'transporterName': 'Purohit Roadways',
              'contactPerson': 'Guman Bhai',
              'phone': '9426117715',
              'email': 'valid@purohit.com',
              'address': 'Opp ITI Bilimora',
              'gstNumber': '24AACFA0123A1Z5',
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.transporters, 10)) {
          updatedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(200, {'message': 'Updated'});
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(
            path: '/partners/transporters',
            builder: (_, __) => const Scaffold(body: Text('Transporters List')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, __) => const TransporterFormScreen(transporterId: 10),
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
      expect(find.text('Edit Transporter'), findsOneWidget);
      expect(find.text('Update Transporter'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address'),
        'invalid-email',
      );
      await tester.pump();
      expect(find.text('Enter a valid email address'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address'),
        'fleet@purohit.com',
      );
      await tester.pump();
      expect(find.text('Enter a valid email address'), findsNothing);

      await tester.tap(find.text('Update Transporter'));
      await tester.pumpAndSettle();

      expect(updatedPayload, isNotNull);
      expect(updatedPayload!.containsKey('id'), isFalse);
      expect(updatedPayload!['email'], 'fleet@purohit.com');
      expect(updatedPayload!['isActive'], true);
    });
  });
}
