import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ulimaespress/core/network/api_client.dart';
import 'package:ulimaespress/core/presentation/view_state.dart';
import 'package:ulimaespress/core/storage/token_store.dart';
import 'package:ulimaespress/features/buyer/data/purchase_remote_data_source.dart';
import 'package:ulimaespress/features/buyer/data/purchase_repository_impl.dart';
import 'package:ulimaespress/features/buyer/presentation/purchase_content.dart';
import 'package:ulimaespress/features/buyer/presentation/payment_page.dart';
import 'package:ulimaespress/features/buyer/presentation/purchase_view_model.dart';
import 'package:ulimaespress/features/delivery/domain/repositories/delivery_repository.dart';

void main() {
  test('catálogo cargado, vacío y error', () async {
    var response = _json({
      'items': [_cafeteria],
    });
    final vm = _vm((_) => response);
    await vm.showCafeterias();
    expect(vm.catalogState, ViewState.success);
    expect(vm.cafeterias.single.name, 'Central');
    response = _json({'items': []});
    await vm.showCafeterias();
    expect(vm.catalogState, ViewState.empty);
    response = _json({'message': 'Sin servicio'}, 500);
    await vm.showCafeterias();
    expect(vm.catalogState, ViewState.error);
  });

  test('producto no vendible no se envía al carrito', () async {
    final vm = _vm(
      (request) => switch (request.url.path) {
        '/api/v1/cafeterias/caf' => _json(_cafeteria),
        '/api/v1/cafeterias/caf/categories' => _json({'items': []}),
        '/api/v1/cafeterias/caf/products' => _json({'categories': []}),
        '/api/v1/products/prod' => _json(_product(sellable: false)),
        _ => throw StateError('Ruta inesperada'),
      },
    );
    await vm.showCatalog('caf');
    await vm.showProduct('prod');
    await vm.addProduct();
    expect(vm.product?.sellable, isFalse);
    expect(vm.screen, BuyerScreen.product);
    expect(vm.error, isNull);
  });

  test(
    '409 conserva el carrito de otra cafetería y explica cómo continuar',
    () async {
      final vm = _vm(
        (request) => switch (request.url.path) {
          '/api/v1/cafeterias/caf' => _json(_cafeteria),
          '/api/v1/cafeterias/caf/categories' => _json({'items': []}),
          '/api/v1/cafeterias/caf/products' => _json({'categories': []}),
          '/api/v1/products/prod' => _json(_product()),
          '/api/v1/cart/items' => _json({
            'code': 'CART_DIFFERENT_CAFETERIA',
          }, 409),
          _ => throw StateError('Ruta inesperada'),
        },
      );
      await vm.showCatalog('caf');
      await vm.showProduct('prod');
      await vm.addProduct();
      expect(vm.error, contains('otra cafetería'));
      expect(vm.screen, BuyerScreen.product);
    },
  );

  test(
    'checkout DELIVERY valida punto y reutiliza Idempotency-Key ante reintento',
    () async {
      final keys = <String?>[];
      final vm = _vm((request) {
        switch (request.url.path) {
          case '/api/v1/cart':
            return _json({
              'cafeteriaId': 'caf',
              'items': [],
              'breakdown': _breakdown,
            });
          case '/api/v1/delivery-points':
            return _json({
              'items': [
                {'id': 'p', 'label': 'Puerta'},
              ],
            });
          case '/api/v1/orders/checkout':
            keys.add(request.headers['Idempotency-Key']);
            expect(jsonDecode(request.body), {
              'deliveryMode': 'DELIVERY',
              'dropoffPointId': 'p',
            });
            return keys.length == 1
                ? _json({'message': 'Temporal'}, 500)
                : _json(_order('PENDIENTE_PAGO', otp: '123456'), 200);
          default:
            throw StateError('Ruta inesperada');
        }
      });
      await vm.showCart();
      await vm.checkout();
      expect(keys, isEmpty);
      vm.selectPoint('p');
      await vm.checkout();
      await vm.checkout();
      expect(keys.first, isNotEmpty);
      expect(keys.last, keys.first);
      expect(vm.order?.status, 'PENDIENTE_PAGO');
      expect(vm.buyerOtp, isNull);
    },
  );

  testWidgets('elige Yape, procesa el pago y permite reintentar tras rechazo', (
    tester,
  ) async {
    var status = 'PENDIENTE_PAGO';
    final tokens = <String>[];
    final vm = _vm((request) {
      if (request.url.path.endsWith('/payments')) {
        final token = jsonDecode(request.body)['paymentToken'] as String;
        tokens.add(token);
        if (token == 'tok_declined') {
          return _json({'code': 'PAYMENT_DECLINED'}, 402);
        }
        status = 'PAGADO';
      }
      return _json(_order(status));
    });
    await tester.runAsync(() => vm.showOrder('ord'));
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: vm,
          builder: (_, _) => vm.paymentStep == null
              ? Scaffold(body: PurchaseContent(viewModel: vm))
              : PaymentPage(viewModel: vm),
        ),
      ),
    );

    await tester.tap(find.text('Continuar al pago'));
    await tester.pump();
    expect(find.text('Método de pago'), findsOneWidget);
    expect(find.text('Tarjeta'), findsOneWidget);
    await tester.tap(find.text('Plin'));
    expect(vm.paymentMethod, DemoPaymentMethod.plin);
    await tester.tap(find.text('Yape'));
    expect(vm.paymentMethod, DemoPaymentMethod.yape);

    await tester.tap(find.text('Simular pago rechazado'));
    await tester.pump();
    expect(find.text('Estamos procesando tu pago'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pago rechazado.'), findsOneWidget);

    await tester.tap(find.text('Confirmar e iniciar pago'));
    await tester.pump();
    expect(find.text('Estamos procesando tu pago'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Pago confirmado'), findsOneWidget);
    expect(tokens, ['tok_declined', 'tok_visa']);

    await tester.tap(find.text('Ver mi pedido'));
    await tester.pumpAndSettle();
    expect(find.text('Pagado'), findsOneWidget);
  });

  testWidgets('pago rechazado y aprobado, estados de cocina y OTP real', (
    tester,
  ) async {
    var status = 'PENDIENTE_PAGO';
    final vm = _vm((request) {
      if (request.url.path.endsWith('/payments')) {
        if (jsonDecode(request.body)['paymentToken'] == 'tok_declined') {
          return _json({'code': 'PAYMENT_DECLINED'}, 402);
        }
        expect(jsonDecode(request.body), {'paymentToken': 'tok_visa'});
        status = 'PAGADO';
      }
      return _json(
        _order(status, otp: status == 'COMPLETADO' ? null : '123456'),
      );
    });
    await tester.runAsync(() async {
      await vm.showOrder('ord');
      await vm.pay(decline: true);
      expect(vm.error, contains('Pago rechazado'));
      await vm.pay();
      expect(vm.order?.status, 'PAGADO');
      status = 'EN_PREPARACION';
      await vm.refreshOrder();
      expect(vm.order?.status, status);
      status = 'LISTO_PARA_REPARTO';
      await vm.refreshOrder();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PurchaseContent(viewModel: vm)),
      ),
    );
    expect(find.byKey(const Key('buyerOtp')), findsOneWidget);
    expect(find.text('123456'), findsOneWidget);
    status = 'COMPLETADO';
    await tester.runAsync(() => vm.refreshOrder());
    expect(vm.order?.status, status);
    expect(vm.buyerOtp, isNull);
  });
}

PurchaseViewModel _vm(http.Response Function(http.Request) respond) {
  final client = MockClient((request) async => respond(request));
  addTearDown(client.close);
  final vm = PurchaseViewModel(
    PurchaseRepositoryImpl(
      PurchaseRemoteDataSource(
        ApiClient(
          baseUrl: 'https://example.test',
          client: client,
          tokenStore: _TokenStore(),
        ),
      ),
    ),
    _Deliveries(),
    buyerId: 'student',
    onUnauthorized: () async {},
  );
  addTearDown(vm.dispose);
  return vm;
}

http.Response _json(Object value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const _cafeteria = {
  'id': 'caf',
  'name': 'Central',
  'location': {'building': 'F'},
  'isOpenNow': true,
};
const _breakdown = {
  'total': {'amountCents': 1200},
};
Map<String, Object?> _product({bool sellable = true}) => {
  'id': 'prod',
  'name': 'Café',
  'categoryId': 'cat',
  'description': 'Café',
  'price': {'amountCents': 1200},
  'sellable': sellable,
};
Map<String, Object?> _order(String status, {String? otp}) => {
  'id': 'ord',
  'buyerId': 'student',
  'status': status,
  'breakdown': _breakdown,
  'deliveryCode': otp,
};

class _Deliveries implements DeliveryRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TokenStore implements TokenStore {
  @override
  Future<void> clear() async {}
  @override
  Future<String?> read() async => 'test-token';
  @override
  Future<void> save(String token, {bool persist = true}) async {}
}
