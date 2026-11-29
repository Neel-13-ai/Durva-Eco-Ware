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
import 'package:durvaeco/features/partners/data/models/vehicle_dto.dart';
import 'package:durvaeco/features/partners/data/repositories/vehicle_repository.dart';
import 'package:durvaeco/features/partners/presentation/screens/vehicles/vehicle_detail_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/vehicles/vehicle_form_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/vehicles/vehicle_list_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/testing.dart';

import '../../support/fakes.dart';

void main() {
  const baseUrl = 'https://api-dev.durvaecoware.com';

  group('VehicleDto & VehicleRepository CRUD', () {
    test('toApiJson omits id and isActive on create, includes isActive on update', () {
      const dto = VehicleDto(
        id: 0,
        transporterId: 3,
        vehicleNumber: 'GJ-05-AB-1234',
        driverName: '',
        driverPhone: null,
        vehicleType: 'Truck (10 Ton)',
        capacity: '10 Ton',
        isActive: true,
      );

      final createPayload = dto.toApiJson(isUpdate: false);
      expect(createPayload.containsKey('id'), isFalse);
      expect(createPayload.containsKey('isActive'), isFalse);
      expect(createPayload.containsKey('driverName'), isFalse);
      expect(createPayload.containsKey('driverPhone'), isFalse);
      expect(createPayload['transporterId'], 3);
      expect(createPayload['vehicleNumber'], 'GJ-05-AB-1234');
      expect(createPayload.containsKey('capacity'), isFalse);

      final updatePayload = dto.copyWith(id: 8, isActive: false).toApiJson(isUpdate: true);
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
          return jsonResponse(404, {'message': 'Vehicle not found'});
        }
        if (request.url.path == ApiEndpoints.vehicles && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body.containsKey('isActive'), isFalse);
          return jsonResponse(201, {
            'data': {
              'id': 15,
              'transporterId': 3,
              'vehicleNumber': 'GJ-05-AB-1234',
              'vehicleType': 'Truck (10 Ton)',
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.vehicles, 15)) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body['isActive'], false);
          return jsonResponse(200, {'message': 'Vehicle updated'});
        }
        if (request.url.path == ApiEndpoints.delete(ApiEndpoints.vehicles, 15)) {
          lastDeleteBody = request.body;
          return jsonResponse(200, {'success': true});
        }
        return jsonResponse(404, {'message': 'Not found'});
      });

      final session = SessionManager(secureStore: InMemorySecureStore());
      final api = AuthenticatedApiClient(basePath: baseUrl, session: session)
        ..client = mockClient;
      final repo = VehicleRepository(api);

      final createRes = await repo.create(
        const VehicleDto(
          id: 0,
          transporterId: 3,
          vehicleNumber: 'GJ-05-AB-1234',
        ),
      );
      expect(createRes.isSuccess, isTrue);
      expect(createRes.dataOrNull?.id, 15);

      final updateRes = await repo.update(
        15,
        const VehicleDto(
          id: 15,
          transporterId: 3,
          vehicleNumber: 'GJ-05-AB-9999',
          isActive: false,
        ),
      );
      expect(updateRes.isSuccess, isTrue);
      expect(updateRes.dataOrNull?.vehicleNumber, 'GJ-05-AB-9999');
      expect(updateRes.dataOrNull?.isActive, false);

      final delRes = await repo.delete(15);
      expect(delRes.isSuccess, isTrue);
      expect(lastDeleteBody, '{}');

      failWith404 = true;
      final updateNotFound = await repo.update(
        99,
        const VehicleDto(id: 99, transporterId: 1, vehicleNumber: 'XX-00'),
      );
      expect(updateNotFound.isSuccess, isFalse);
      expect(updateNotFound.failureOrNull?.message, 'Vehicle not found');

      final deleteNotFound = await repo.delete(99);
      expect(deleteNotFound.isSuccess, isFalse);
      expect(deleteNotFound.failureOrNull?.message, 'Vehicle not found');

      throwSocket = true;
      final netRes = await repo.getAll();
      expect(netRes.isSuccess, isFalse);
      expect(netRes.failureOrNull, isA<NetworkFailure>());
    });
  });

  group('VehicleListScreen, VehicleDetailScreen & VehicleFormScreen UI', () {
    testWidgets('VehicleListScreen uses AppTopBar, tap-to-view, swipe-to-edit, and hold-to-delete on mobile', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = MockClient((request) async {
        if (request.url.path == ApiEndpoints.vehicles) {
          return jsonResponse(200, {
            'data': [
              {
                'id': 1,
                'transporterId': 2,
                'transporterName': 'Swift Logistics',
                'vehicleNumber': 'GJ-05-AB-1234',
                'vehicleType': 'Truck (10 Ton)',
                'driverName': 'Raju Bhai',
                'driverPhone': '9876543210',
                'capacity': '10 Ton',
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
            builder: (_, __) => const VehicleListScreen(),
          ),
          GoRoute(
            path: '/partners/vehicles/:id',
            builder: (_, state) =>
                Scaffold(body: Text('View ${state.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/partners/vehicles/:id/edit',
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
      expect(find.text('Fleet & Vehicles Master'), findsOneWidget);
      expect(find.text('GJ-05-AB-1234'), findsOneWidget);
      expect(find.text('Truck (10 Ton) · Swift Logistics'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(tester.takeException(), isNull);

      // Long press opens Delete Vehicle confirmation directly
      await tester.longPress(find.text('GJ-05-AB-1234'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Vehicle'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Swipe right opens Edit route without dismissing card
      await tester.drag(find.text('GJ-05-AB-1234'), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Edit 1'), findsOneWidget);

      // Navigate back and tap card to open Detail route
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('GJ-05-AB-1234'));
      await tester.pumpAndSettle();
      expect(find.text('View 1'), findsOneWidget);
    });

    testWidgets('VehicleDetailScreen fetches via GET /api/vehicles/{id} and shows Edit/Delete actions', (tester) async {
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.vehicles}/5' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 5,
              'transporterId': 2,
              'transporterName': 'Swift Logistics',
              'vehicleNumber': 'GJ-05-CD-5555',
              'vehicleType': 'Container (20 Ft)',
              'driverName': 'Mahesh Patel',
              'driverPhone': '9988776655',
              'capacity': '18 Ton',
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
            home: const VehicleDetailScreen(vehicleId: 5),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Vehicle Details'), findsOneWidget);
      expect(find.text('GJ-05-CD-5555'), findsOneWidget);
      expect(find.text('Swift Logistics'), findsOneWidget);
      expect(find.text('Mahesh Patel'), findsOneWidget);
      expect(find.text('9988776655'), findsOneWidget);
      expect(find.byTooltip('Edit Vehicle'), findsOneWidget);
      expect(find.text('Delete Vehicle'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('VehicleFormScreen loads via getById, renders SwitchListTile cleanly, and updates without id', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Map<String, dynamic>? updatedPayload;
      final client = MockClient((request) async {
        if (request.url.path == ApiEndpoints.transporters) {
          return jsonResponse(200, {
            'data': [
              {
                'id': 2,
                'transporterCode': 'TR-02',
                'transporterName': 'Swift Logistics',
                'isActive': true,
              },
            ],
          });
        }
        if (request.url.path == '${ApiEndpoints.vehicles}/5' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 5,
              'transporterId': 2,
              'vehicleNumber': 'GJ-05-CD-5555',
              'vehicleType': 'Truck (10 Ton)',
              'driverName': 'Mahesh Patel',
              'driverPhone': '9988776655',
              'capacity': '10 Ton',
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.vehicles, 5)) {
          updatedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(200, {'message': 'Updated'});
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(
            path: '/partners/vehicles',
            builder: (_, __) => const Scaffold(body: Text('Vehicles List')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, __) => const VehicleFormScreen(vehicleId: 5),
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
      expect(find.text('Edit Vehicle'), findsOneWidget);
      expect(find.text('Update Vehicle'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.widgetWithText(TextFormField, 'Driver Phone'),
        150,
        scrollable: find.descendant(
          of: find.byType(Form),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Driver Phone'),
        '9876500000',
      );
      await tester.tap(find.text('Update Vehicle'));
      await tester.pumpAndSettle();

      expect(updatedPayload, isNotNull);
      expect(updatedPayload!.containsKey('id'), isFalse);
      expect(updatedPayload!['transporterId'], 2);
      expect(updatedPayload!['vehicleNumber'], 'GJ-05-CD-5555');
      expect(updatedPayload!['driverPhone'], '9876500000');
      expect(updatedPayload!.containsKey('capacity'), isFalse);
      expect(updatedPayload!['isActive'], true);
    });
  });
}
