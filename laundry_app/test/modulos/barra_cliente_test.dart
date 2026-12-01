import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:laundry_app/core/arranque/modulo.dart';
import 'package:laundry_app/core/marcos/navegacion_cliente.dart';
import 'package:laundry_app/modulos/cuentas/modulo_cuentas.dart';
import 'package:laundry_app/modulos/localizacion/modulo_localizacion.dart';
import 'package:laundry_app/modulos/pedidos_cliente/modulo_pedidos_cliente.dart';

Future<void> _pintar(WidgetTester t, List<Modulo> modulos) => t.pumpWidget(
  ProviderScope(
    overrides: [modulosActivosProvider.overrideWithValue(modulos)],
    child: const MaterialApp(
      home: Scaffold(bottomNavigationBar: NavegacionCliente(actual: 0)),
    ),
  ),
);

void main() {
  testWidgets('S2 solo (con S1): la barra no muestra Pedidos ni Soporte', (
    t,
  ) async {
    await _pintar(t, [moduloCuentas, moduloLocalizacion]);
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);
    expect(find.text('Pedidos'), findsNothing);
    expect(find.text('Soporte'), findsNothing);
  });

  testWidgets('con S6 aparece Pedidos', (t) async {
    await _pintar(t, [moduloCuentas, moduloLocalizacion, moduloPedidosCliente]);
    expect(find.text('Pedidos'), findsOneWidget);
  });

  test('rutas activas: S2 trae marcar casa, no realizar pedido', () {
    final c = ProviderContainer(
      overrides: [
        modulosActivosProvider.overrideWithValue([
          moduloCuentas,
          moduloLocalizacion,
        ]),
      ],
    );
    final r = c.read(rutasActivasProvider);
    expect(r.tiene('/cliente/marcar-casa'), isTrue);
    expect(r.tiene('/cliente/realizar-pedido'), isFalse);
  });
}
