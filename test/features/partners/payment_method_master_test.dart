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
import 'package:durvaeco/features/partners/data/models/payment_method_dto.dart';
import 'package:durvaeco/features/partners/data/repositories/payment_method_repository.dart';
import 'package:durvaeco/features/partners/presentation/screens/payment_methods/payment_method_detail_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/payment_methods/payment_method_form_screen.dart';
import 'package:durvaeco/features/partners/presentation/screens/payment_methods/payment_method_screen.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/testing.dart';

import '../../support/fakes.dart';

void main() {
  const baseUrl = 'https://api-dev.durvaecoware.com';

  group('PaymentMethodDto & PaymentMethodRepository CRUD', () {
    test('toApiJson omits id and isActive on create, includes isActive on update', () {
      const dto = PaymentMethodDto(
        id: 0,
        methodName: 'UPI',
        description: 'Instant QR payments',
        isActive: true,
      );

      final createPayload = dto.toApiJson(isUpdate: false);
      expect(createPayload.containsKey('id'), isFalse);
      expect(createPayload.containsKey('isActive'), isFalse);
      expect(createPayload.containsKey('description'), isFalse);
      expect(createPayload['methodName'], 'UPI');

      final updatePayload = dto.copyWith(id: 4, isActive: false).toApiJson(isUpdate: true);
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
          return jsonResponse(404, {'message': 'Payment method not found'});
        }
        if (request.url.path == ApiEndpoints.paymentMethods && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body.containsKey('isActive'), isFalse);
          return jsonResponse(201, {
            'data': {
              'id': 7,
              'methodName': 'UPI',
              'description': 'QR payments',
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.paymentMethods, 7)) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('id'), isFalse);
          expect(body['isActive'], false);
          return jsonResponse(200, {'message': 'Updated successfully'});
        }
        if (request.url.path == ApiEndpoints.delete(ApiEndpoints.paymentMethods, 7)) {
          lastDeleteBody = request.body;
          return jsonResponse(200, {'success': true});
        }
        return jsonResponse(404, {'message': 'Not found'});
      });

      final session = SessionManager(secureStore: InMemorySecureStore());
      final api = AuthenticatedApiClient(basePath: baseUrl, session: session)
        ..client = mockClient;
      final repo = PaymentMethodRepository(api);

      final createRes = await repo.create(
        const PaymentMethodDto(id: 0, methodName: 'UPI', description: 'QR payments'),
      );
      expect(createRes.isSuccess, isTrue);
      expect(createRes.dataOrNull?.id, 7);

      final updateRes = await repo.update(
        7,
        const PaymentMethodDto(
          id: 7,
          methodName: 'UPI Business',
          isActive: false,
        ),
      );
      expect(updateRes.isSuccess, isTrue);
      expect(updateRes.dataOrNull?.methodName, 'UPI Business');
      expect(updateRes.dataOrNull?.isActive, false);

      final delRes = await repo.delete(7);
      expect(delRes.isSuccess, isTrue);
      expect(lastDeleteBody, '{}');

      failWith404 = true;
      final updateNotFound = await repo.update(
        99,
        const PaymentMethodDto(id: 99, methodName: 'Missing'),
      );
      expect(updateNotFound.isSuccess, isFalse);
      expect(updateNotFound.failureOrNull?.message, 'Payment method not found');

      final deleteNotFound = await repo.delete(99);
      expect(deleteNotFound.isSuccess, isFalse);
      expect(deleteNotFound.failureOrNull?.message, 'Payment method not found');

      throwSocket = true;
      final netRes = await repo.getAll();
      expect(netRes.isSuccess, isFalse);
      expect(netRes.failureOrNull, isA<NetworkFailure>());
    });
  });

  group('PaymentMethodScreen, PaymentMethodDetailScreen & PaymentMethodFormScreen UI', () {
    testWidgets('PaymentMethodScreen uses AppTopBar, tap-to-view, swipe-to-edit, and hold-to-delete on mobile', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var deletedOnServer = false;
      final client = MockClient((request) async {
        if (request.url.path == ApiEndpoints.paymentMethods) {
          return jsonResponse(200, {
            'data': deletedOnServer
                ? <Map<String, dynamic>>[]
                : [
                    {
                      'id': 3,
                      'methodName': 'Bank Transfer',
                      'isActive': true,
                    },
                  ],
          });
        }
        if (request.url.path == ApiEndpoints.delete(ApiEndpoints.paymentMethods, 3)) {
          deletedOnServer = true;
          return jsonResponse(200, {'success': true});
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const PaymentMethodScreen(),
          ),
          GoRoute(
            path: '/partners/payment-methods/:id',
            builder: (_, state) =>
                Scaffold(body: Text('View ${state.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/partners/payment-methods/:id/edit',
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
      expect(find.text('Payment Methods Master'), findsOneWidget);
      expect(find.text('Bank Transfer'), findsOneWidget);
      expect(find.text('Enabled for receipts & payouts'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(tester.takeException(), isNull);

      // Long press opens Delete Payment Method confirmation directly
      await tester.longPress(find.text('Bank Transfer'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Payment Method'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Swipe right opens Edit route without dismissing card
      await tester.drag(find.text('Bank Transfer'), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Edit 3'), findsOneWidget);

      // Navigate back and tap card to open Detail route
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bank Transfer'));
      await tester.pumpAndSettle();
      expect(find.text('View 3'), findsOneWidget);

      // Navigate back, long press and confirm delete -> updates list immediately without manual refresh
      router.pop();
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Bank Transfer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Bank Transfer'), findsNothing);
      expect(find.text('No payment methods configured'), findsOneWidget);
    });

    testWidgets('PaymentMethodDetailScreen fetches via GET /api/payment-methods/{id} and shows Edit/Delete actions', (tester) async {
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.paymentMethods}/3' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 3,
              'methodName': 'Bank Transfer',
              'description': 'NEFT / RTGS / IMPS settlement',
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
            home: const PaymentMethodDetailScreen(methodId: 3),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Payment Method Details'), findsOneWidget);
      expect(find.text('Bank Transfer'), findsNWidgets(2));
      expect(find.text('Active'), findsNWidgets(2));
      expect(find.byTooltip('Edit Payment Method'), findsOneWidget);
      expect(find.text('Delete Payment Method'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PaymentMethodFormScreen loads via getById, renders SwitchListTile cleanly, and updates without id', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Map<String, dynamic>? updatedPayload;
      final client = MockClient((request) async {
        if (request.url.path == '${ApiEndpoints.paymentMethods}/3' && request.method == 'GET') {
          return jsonResponse(200, {
            'data': {
              'id': 3,
              'methodName': 'Bank Transfer',
              'description': 'Old description',
              'isActive': true,
            },
          });
        }
        if (request.url.path == ApiEndpoints.update(ApiEndpoints.paymentMethods, 3)) {
          updatedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(200, {'message': 'Updated'});
        }
        return jsonResponse(200, {'data': <Map<String, dynamic>>[]});
      });

      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(
            path: '/partners/payment-methods',
            builder: (_, __) => const Scaffold(body: Text('Methods List')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, __) => const PaymentMethodFormScreen(methodId: 3),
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
      expect(find.text('Edit Payment Method'), findsOneWidget);
      expect(find.text('Update Payment Method'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Method Name *'),
        'NEFT / RTGS',
      );
      await tester.tap(find.text('Update Payment Method'));
      await tester.pumpAndSettle();

      expect(updatedPayload, isNotNull);
      expect(updatedPayload!.containsKey('id'), isFalse);
      expect(updatedPayload!.containsKey('description'), isFalse);
      expect(updatedPayload!['methodName'], 'NEFT / RTGS');
      expect(updatedPayload!['isActive'], true);
    });
  });
}
