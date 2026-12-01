// Casos CP-6.8, CP-7.1 a CP-7.4 y CP-10.6 del documento: estados del servicio,
// reglas del reparto y lectura tolerante de pedidos. Funciones puras.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/datos/pedido_acciones.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';

Pedido _p({
  String estado = 'recibido',
  String tipo = 'clienteLleva',
  String? repartidor,
  String? etapa,
  bool precioConfirmado = false,
  Timestamp? ropaRecibida,
  DateTime? creado,
  Map<String, dynamic> extra = const {},
}) => Pedido.fromMap('P1', {
  'estado': estado,
  'tipoEntrega': tipo,
  'repartidorUid': repartidor,
  'etapaReparto': etapa,
  'precioConfirmado': precioConfirmado,
  'ropaRecibidaEn': ropaRecibida,
  if (creado != null) 'creadoEn': Timestamp.fromDate(creado),
  ...extra,
});

void main() {
  group('Estados del pedido', () {
    test('orden del ciclo de vida', () {
      expect(EstadoPedido.values, [
        EstadoPedido.recibido,
        EstadoPedido.enProceso,
        EstadoPedido.listo,
        EstadoPedido.entregado,
      ]);
    });
    test('un estado desconocido o vacío se lee como "recibido"', () {
      expect(estadoPedidoFromString('xyz'), EstadoPedido.recibido);
      expect(estadoPedidoFromString(''), EstadoPedido.recibido);
    });
    test('etiquetas que ve el cliente', () {
      expect(EstadoPedido.listo.label, 'Listo para recoger');
      expect(EstadoPedido.enProceso.label, 'En proceso');
    });
    test('solo "en proceso" pone al empleado a lavar', () {
      expect(actividadPorEstado(EstadoPedido.enProceso), 'lavando');
      expect(actividadPorEstado(EstadoPedido.listo), isNull);
      expect(actividadPorEstado(EstadoPedido.entregado), isNull);
    });
  });

  group('Reparto a domicilio', () {
    test('CP-7.1 la cadena de etapas avanza de a una y termina en null', () {
      var e = EtapaReparto.aceptado;
      final vistos = <EtapaReparto>[e];
      while (e.siguiente != null) {
        e = e.siguiente!;
        vistos.add(e);
      }
      expect(vistos, EtapaReparto.values);
      expect(EtapaReparto.completada.siguiente, isNull);
    });
    test('CP-7.2 pedido a domicilio necesita repartidor; "yo llevo" no', () {
      expect(_p(tipo: 'recojoDomicilio').necesitaRepartidor, isTrue);
      expect(_p().necesitaRepartidor, isFalse);
    });
    test('CP-7.4 la ropa a domicilio llega a la lavandería recién en "enLavanderia"',
        () {
      expect(
        _p(tipo: 'recojoDomicilio', repartidor: 'r1', etapa: 'recogido')
            .ropaLlegoALavanderia,
        isFalse,
      );
      expect(
        _p(tipo: 'recojoDomicilio', repartidor: 'r1', etapa: 'enLavanderia')
            .ropaLlegoALavanderia,
        isTrue,
      );
    });
    test('CP-7.3 aviso si nadie tomó el pedido en 15 minutos (límite 14/15)', () {
      final ahora = DateTime.now();
      expect(
        _p(tipo: 'recojoDomicilio',
                creado: ahora.subtract(const Duration(minutes: 14)))
            .sinRepartidorPreocupante,
        isFalse,
      );
      expect(
        _p(tipo: 'recojoDomicilio',
                creado: ahora.subtract(const Duration(minutes: 16)))
            .sinRepartidorPreocupante,
        isTrue,
      );
      expect(
        _p(tipo: 'recojoDomicilio', repartidor: 'r1',
                creado: ahora.subtract(const Duration(hours: 2)))
            .sinRepartidorPreocupante,
        isFalse,
      );
    });
  });

  group('CP-10.6 cuándo se puede registrar la ropa', () {
    test('"yo llevo" en recibido y sin precio confirmado: sí', () {
      expect(puedeRegistrarPrendas(_p()), isTrue);
      expect(esperaRopaDelCliente(_p()), isTrue);
    });
    test('con precio ya confirmado: no (el precio se fija una sola vez)', () {
      expect(puedeRegistrarPrendas(_p(precioConfirmado: true)), isFalse);
    });
    test('a domicilio: solo cuando el repartidor la dejó en la lavandería', () {
      expect(
        puedeRegistrarPrendas(
            _p(tipo: 'recojoDomicilio', repartidor: 'r1', etapa: 'recogido')),
        isFalse,
      );
      expect(
        puedeRegistrarPrendas(_p(
            tipo: 'recojoDomicilio', repartidor: 'r1', etapa: 'enLavanderia')),
        isTrue,
      );
    });
    test('si el cliente ya dejó la ropa, ya no se la espera', () {
      expect(
        esperaRopaDelCliente(_p(ropaRecibida: Timestamp.now())),
        isFalse,
      );
    });
  });

  group('CP-6.8 lectura tolerante de datos de Firestore', () {
    test('documento vacío no rompe la app', () {
      final p = Pedido.fromMap('X', {});
      expect(p.estado, EstadoPedido.recibido);
      expect(p.prendas, isEmpty);
      expect(p.costoTotal, 0);
    });
    test('cantidades 2.0 se leen como 2; valores no numéricos se ignoran', () {
      final p = _p(extra: {
        'prendas': {'Jeans': 2.0, 'Vestidos': 'tres', 'Toallas': 1},
      });
      expect(p.prendas, {'Jeans': 2, 'Toallas': 1});
      expect(p.totalPrendas, 3);
    });
    test('costo total = prendas + envío', () {
      final p = _p(extra: {'costoPrendas': 45.5, 'costoEnvio': 8});
      expect(p.costoTotal, 53.5);
    });
  });
}
