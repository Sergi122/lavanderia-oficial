// S3 · Lógica pura del módulo lavandería: resumen del día (HU-38), historial
// por cliente (HU-39) y validación de precios (RF-13).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';
import 'package:laundry_app/modulos/lavanderia/datos/monitoreo_pedidos.dart';
import 'package:laundry_app/modulos/lavanderia/datos/validar_precio.dart';
import 'package:laundry_app/modulos/lavanderia/widgets/resumen_dia.dart';

Pedido _p(
  String id,
  String cli,
  String nombre,
  EstadoPedido e,
  DateTime f, {
  double costo = 10,
  bool completada = false,
}) => Pedido(
  id: id,
  clienteId: cli,
  lavanderiaId: 'lav',
  lavanderiaNombre: 'Lav',
  prendas: const {'Camisa': 2},
  notas: '',
  estado: e,
  creadoEn: f,
  tipoEntrega: TipoEntrega.clienteLleva,
  direccionRecojo: '',
  costoPrendas: costo,
  costoEnvio: 0,
  clienteNombre: nombre,
  entregaCompletada: completada,
);

void main() {
  final hoy = DateTime(2026, 11, 5, 12);
  final ayer = DateTime(2026, 11, 4, 12);
  final pedidos = [
    _p('a', 'u1', 'Ana', EstadoPedido.recibido, hoy),
    _p('b', 'u1', 'Ana', EstadoPedido.enProceso, hoy),
    _p('c', 'u2', 'Beto', EstadoPedido.listo, hoy),
    _p('d', 'u2', 'Beto', EstadoPedido.listo, hoy, completada: true),
    _p('e', 'u3', 'Caro', EstadoPedido.entregado, ayer),
  ];

  test('resumen del día cuenta solo los de hoy por estado', () {
    final r = resumenDelDia(pedidos, hoy: hoy);
    expect(r.total, 4);
    expect(r.de(EstadoPedido.recibido), 1);
    expect(r.de(EstadoPedido.enProceso), 1);
    expect(r.de(EstadoPedido.listo), 1);
    expect(r.de(EstadoPedido.entregado), 1);
    expect(r.montoTotal, 40);
  });

  test('clientes agrupados por clienteId, más reciente primero', () {
    final c = clientesDeLavanderia(pedidos);
    expect(c.map((x) => x.nombre), ['Ana', 'Beto', 'Caro']);
    expect(c.first.pedidos.length, 2);
    expect(c.last.totalGastado, 10);
  });

  test('precio inválido', () {
    expect(errorPrecio('15'), isNull);
    expect(errorPrecio('12,5'), isNull);
    expect(leerPrecio('12,5'), 12.5);
    expect(errorPrecio(''), isNotNull);
    expect(errorPrecio('abc'), isNotNull);
    expect(errorPrecio('0'), isNotNull);
    expect(errorPrecio('-3'), isNotNull);
    expect(errorPrecioOpcional(''), isNull);
    expect(errorPrecioOpcional('0'), isNotNull);
  });

  for (final ancho in [360.0, 800.0]) {
    testWidgets('el resumen del día se dibuja sin desbordes a $ancho px', (
      t,
    ) async {
      await t.binding.setSurfaceSize(Size(ancho, 600));
      final ahora = DateTime.now();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: ResumenPedidosDia(
                pedidos: [
                  _p('x', 'u1', 'Ana', EstadoPedido.recibido, ahora),
                  _p('y', 'u2', 'Beto', EstadoPedido.listo, ahora),
                ],
                onVerClientes: () {},
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Total de hoy'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.binding.setSurfaceSize(null);
    });
  }
}
