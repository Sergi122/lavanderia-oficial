// Casos CP-6.1, CP-6.2, CP-6.6, CP-10.4 y CP-10.5 del documento: crear pedido,
// cambiar de estado y calificar. La base de datos es un MOCK en memoria
// (fake_cloud_firestore) y la sesión también (firebase_auth_mocks).
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/datos/pedido_repository.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';

void main() {
  late FakeFirebaseFirestore db;
  late PedidoRepository repo;

  setUp(() async {
    db = FakeFirebaseFirestore();
    final auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'cli1', email: 'cliente@prueba.test'),
    );
    repo = PedidoRepository(db, auth);
  });

  Future<String> crear({TipoEntrega tipo = TipoEntrega.clienteLleva}) =>
      repo.crearPedido(
        clienteNombre: 'Ana Prueba',
        lavanderiaId: 'L1',
        lavanderiaNombre: 'Lavandería Prueba',
        prendas: {'Jeans': 3, 'Camisas / blusas': 2},
        notas: 'sin suavizante',
        tipoEntrega: tipo,
        direccionRecojo: tipo == TipoEntrega.recojoDomicilio ? 'Calle 1' : '',
        costoPrendas: 50,
        costoEnvio: tipo == TipoEntrega.recojoDomicilio ? 8 : 0,
      );

  test('CP-6.1 crear pedido: nace "recibido", del cliente logueado y sin repartidor',
      () async {
    final id = await crear();
    final doc = await db.collection('pedidos').doc(id).get();
    final d = doc.data()!;

    expect(d['clienteId'], 'cli1');
    expect(d['estado'], 'recibido');
    // Estos dos campos DEBEN existir aunque sean null/false: si faltan, el
    // pedido no aparece en la bolsa de "disponibles" del repartidor.
    expect(d.containsKey('repartidorUid'), isTrue);
    expect(d['repartidorUid'], isNull);
    expect(d['entregaCompletada'], isFalse);
    expect((d['historialEstados'] as List), hasLength(1));

    final p = Pedido.fromMap(id, d);
    expect(p.totalPrendas, 5);
    expect(p.costoTotal, 50);
  });

  test('CP-6.2 pedido a domicilio guarda dirección y costo de envío', () async {
    final id = await crear(tipo: TipoEntrega.recojoDomicilio);
    final p = Pedido.fromMap(id, (await db.collection('pedidos').doc(id).get()).data()!);
    expect(p.necesitaRepartidor, isTrue);
    expect(p.direccionRecojo, 'Calle 1');
    expect(p.costoTotal, 58);
  });

  test('CP-10.4 cambiar estado agrega un paso al historial y confirma el precio una vez',
      () async {
    final id = await crear();
    await repo.actualizarEstado(id, EstadoPedido.enProceso,
        costoPrendasConfirmado: 47, porNombre: 'Luis (empleado)');

    final p = Pedido.fromMap(id, (await db.collection('pedidos').doc(id).get()).data()!);
    expect(p.estado, EstadoPedido.enProceso);
    expect(p.precioConfirmado, isTrue);
    expect(p.costoPrendas, 47);
    expect(p.historialEstados.map((c) => c.estado),
        [EstadoPedido.recibido, EstadoPedido.enProceso]);
    expect(p.historialEstados.last.porNombre, 'Luis (empleado)');
  });

  test(
    'CP-10.5 BUG-03 el estado no se salta ni retrocede',
    () async {
      final id = await crear();
      // saltar de recibido a entregado: rechazado
      await expectLater(repo.actualizarEstado(id, EstadoPedido.entregado),
          throwsA(isA<CambioEstadoInvalido>()));
      // avanzar paso a paso: permitido
      for (final e in [EstadoPedido.enProceso, EstadoPedido.listo, EstadoPedido.entregado]) {
        await repo.actualizarEstado(id, e);
      }
      // retroceder: rechazado y el pedido sigue entregado
      await expectLater(repo.actualizarEstado(id, EstadoPedido.recibido),
          throwsA(isA<CambioEstadoInvalido>()));
      final d = (await db.collection('pedidos').doc(id).get()).data()!;
      expect(d['estado'], 'entregado');
      expect((d['historialEstados'] as List), hasLength(4));
    },
  );

  test('CP-6.6 calificar guarda en el pedido y una copia pública mínima', () async {
    final id = await crear();
    await repo.calificar(id,
        lavanderiaId: 'L1', calificacionLavanderia: 5, comentario: 'Muy bien');

    final pedido = (await db.collection('pedidos').doc(id).get()).data()!;
    expect(pedido['calificacionLavanderia'], 5);

    final publica = (await db
            .collection('lavanderias')
            .doc('L1')
            .collection('calificaciones')
            .doc(id)
            .get())
        .data()!;
    expect(publica['estrellas'], 5);
    expect(publica['autorUid'], 'cli1');
    // La copia pública no lleva datos privados del pedido.
    expect(publica.containsKey('direccionRecojo'), isFalse);
    expect(publica.containsKey('prendas'), isFalse);
  });
}
