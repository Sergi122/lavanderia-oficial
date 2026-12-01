// S10 · Procesamiento: historial de estados (HU-19), aviso de más de 24 h
// (HU-66) y búsqueda del cliente por carnet en el mostrador (HU-20).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/datos/pedido_repository.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';
import 'package:laundry_app/modulos/procesamiento/datos/alertas_pedido.dart';
import 'package:laundry_app/modulos/procesamiento/datos/pedido_presencial_repository.dart';
import 'package:laundry_app/modulos/procesamiento/widgets/detalle_pedido_sheet.dart';

Pedido _pedido({
  EstadoPedido estado = EstadoPedido.recibido,
  DateTime? creado,
  Map<String, dynamic> extra = const {},
}) => Pedido.fromMap('abcdef', {
  'estado': estado.name,
  if (creado != null) 'creadoEn': Timestamp.fromDate(creado),
  ...extra,
});

void main() {
  group('HU-19 historial de estados', () {
    test('lectura tolerante: sin campo, basura o elementos sueltos', () {
      expect(_pedido().historialEstados, isEmpty);
      expect(
        _pedido(extra: {'historialEstados': 'basura'}).historialEstados,
        isEmpty,
      );
      final p = _pedido(
        extra: {
          'historialEstados': [
            {
              'estado': 'enProceso',
              'fecha': Timestamp.fromDate(DateTime(2026, 11, 5, 10)),
              'porUid': 'e1',
              'porNombre': 'Ana (empleado)',
            },
            42,
            {
              'estado': 'recibido',
              'fecha': Timestamp.fromDate(DateTime(2026, 11, 5, 8)),
            },
          ],
        },
      );
      expect(p.historialEstados.map((c) => c.estado), [
        EstadoPedido.recibido,
        EstadoPedido.enProceso,
      ]);
      expect(p.historialEstados.last.porNombre, 'Ana (empleado)');
      expect(p.historialEstados.first.porUid, '');
    });

    test('actualizarEstado agrega un paso con fecha y quién', () async {
      final db = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'emp1'),
      );
      final repo = PedidoRepository(db, auth);
      await db.collection('pedidos').doc('p1').set({'estado': 'recibido'});
      await repo.actualizarEstado(
        'p1',
        EstadoPedido.enProceso,
        porNombre: 'Ana (empleado)',
      );
      await repo.actualizarEstado(
        'p1',
        EstadoPedido.listo,
        porNombre: 'Ana (empleado)',
      );
      final p = Pedido.fromMap(
        'p1',
        (await db.collection('pedidos').doc('p1').get()).data()!,
      );
      expect(p.estado, EstadoPedido.listo);
      expect(p.historialEstados.map((c) => c.estado), [
        EstadoPedido.enProceso,
        EstadoPedido.listo,
      ]);
      expect(p.historialEstados.every((c) => c.porUid == 'emp1'), isTrue);
      expect(p.historialEstados.every((c) => c.fecha != null), isTrue);
    });

    testWidgets('el detalle muestra cada paso con fecha, hora y nombre', (
      t,
    ) async {
      final p = _pedido(
        estado: EstadoPedido.listo,
        creado: DateTime(2026, 11, 5, 8),
        extra: {
          'clienteNombre': 'Luis Pérez',
          'historialEstados': [
            {
              'estado': 'recibido',
              'fecha': Timestamp.fromDate(DateTime(2026, 11, 5, 8, 5)),
              'porNombre': 'Luis Pérez',
            },
            {
              'estado': 'listo',
              'fecha': Timestamp.fromDate(DateTime(2026, 11, 5, 14, 7)),
              'porNombre': 'Ana (empleado)',
            },
          ],
        },
      );
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DetallePedido(pedido: p)),
        ),
      );
      expect(find.text('Historial de estados'), findsOneWidget);
      expect(find.text('05/11/2026 14:07 · Ana (empleado)'), findsOneWidget);
      expect(find.text('05/11/2026 08:05 · Luis Pérez'), findsOneWidget);
    });
  });

  group('HU-66 más de 24 horas', () {
    final ahora = DateTime(2026, 11, 5, 12);
    test('solo pedidos no entregados con 24 h o más', () {
      final viejo = ahora.subtract(const Duration(hours: 25));
      expect(pedidoAtrasado(_pedido(creado: viejo), ahora: ahora), isTrue);
      expect(
        pedidoAtrasado(
          _pedido(creado: viejo, estado: EstadoPedido.listo),
          ahora: ahora,
        ),
        isTrue,
      );
      expect(
        pedidoAtrasado(
          _pedido(creado: viejo, estado: EstadoPedido.entregado),
          ahora: ahora,
        ),
        isFalse,
      );
      expect(
        pedidoAtrasado(
          _pedido(creado: ahora.subtract(const Duration(hours: 23))),
          ahora: ahora,
        ),
        isFalse,
      );
      expect(pedidoAtrasado(_pedido(), ahora: ahora), isFalse);
      expect(
        contarAtrasados([
          _pedido(creado: viejo),
          _pedido(creado: viejo, estado: EstadoPedido.entregado),
          _pedido(creado: ahora),
        ], ahora: ahora),
        1,
      );
    });
  });

  group('HU-20 cliente por carnet en el mostrador', () {
    late FakeFirebaseFirestore db;
    late PedidoPresencialRepository repo;
    setUp(() async {
      db = FakeFirebaseFirestore();
      repo = PedidoPresencialRepository(
        db,
        MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'emp1')),
      );
      await db.collection('usuarios').doc('c1').set({
        'role': 'cliente',
        'nombre': 'Luis Pérez',
        'email': 'luis@correo.com',
      });
      await db.collection('usuarios').doc('c2').set({
        'role': 'cliente',
        'nombre': 'Rosa Mamani',
        'email': 'rosa@correo.com',
        'ci': '7654321LP',
      });
      await db.collection('usuarios').doc('e9').set({
        'role': 'empleado',
        'nombre': 'Otro',
        'email': 'otro@correo.com',
        'ci': '111',
      });
    });

    test('normaliza el carnet', () {
      expect(normalizarCi(' 1234567 lp '), '1234567LP');
      expect(normalizarCi('1234567-1A'), '12345671A');
    });

    test('por correo (sin importar mayúsculas) y por CI del perfil', () async {
      final a = await repo.buscar('Luis@correo.com', 'lav1');
      expect(a?.uid, 'c1');
      expect(a?.via, 'correo');
      final b = await repo.buscar('7654321 lp', 'lav1');
      expect(b?.uid, 'c2');
      expect(b?.via, 'ci');
      // un empleado no sale como cliente
      expect(await repo.buscar('111', 'lav1'), isNull);
      expect(await repo.buscar('otro@correo.com', 'lav1'), isNull);
    });

    test(
      'el pedido presencial guarda el CI y la próxima vez sale por carnet',
      () async {
        expect(await repo.buscar('1234567', 'lav1'), isNull);
        final c = (await repo.buscar('luis@correo.com', 'lav1'))!;
        final p = await repo.crear(
          cliente: c,
          ciIngresado: '1234567 LP',
          lavanderiaId: 'lav1',
          lavanderiaNombre: 'Lavandería Uno',
          empleadoNombre: 'Ana (empleado)',
        );
        expect(p.clienteId, 'c1');
        expect(p.presencial, isTrue);
        expect(p.tipoEntrega, TipoEntrega.clienteLleva);
        expect(p.estado, EstadoPedido.recibido);
        expect(p.historialEstados.single.porNombre, 'Ana (empleado)');
        final raw = (await db.collection('pedidos').doc(p.id).get()).data()!;
        expect(raw['clienteCi'], '1234567LP');
        expect(raw['registradoPor'], 'emp1');
        expect(raw['costoEnvio'], 0);

        final otraVez = await repo.buscar('1234567lp', 'lav1');
        expect(otraVez?.uid, 'c1');
        expect(otraVez?.via, 'ci-pedido');
        // en otra lavandería ese pedido no cuenta
        expect(await repo.buscar('1234567LP', 'lav2'), isNull);
      },
    );

    test(
      'cliente sin la app: se registra en el mostrador y vuelve a salir por carnet',
      () async {
        expect(await repo.buscar('9988776', 'lav1'), isNull);
        final nuevo = ClienteEncontrado.sinCuenta(
          nombre: ' Juana Quispe ',
          ci: '9988776 cb',
          telefono: '71234567',
        );
        expect(nuevo.sinCuenta, isTrue);
        expect(nuevo.uid, 'mostrador:9988776CB');
        final p = await repo.crear(
          cliente: nuevo,
          ciIngresado: '9988776 CB',
          lavanderiaId: 'lav1',
          lavanderiaNombre: 'Lavandería Uno',
          empleadoNombre: 'Ana (empleado)',
        );
        expect(p.clienteId, 'mostrador:9988776CB');
        final raw = (await db.collection('pedidos').doc(p.id).get()).data()!;
        expect(raw['clienteNombre'], 'Juana Quispe');
        expect(raw['clienteCi'], '9988776CB');
        expect(raw['clienteTelefono'], '71234567');
        expect(raw['clienteEmail'], '');
        // no se le crea perfil ni cuenta
        expect((await db.collection('usuarios').get()).size, 3);

        final otraVez = (await repo.buscar('9988776cb', 'lav1'))!;
        expect(otraVez.sinCuenta, isTrue);
        expect(otraVez.nombre, 'Juana Quispe');
        expect(otraVez.telefono, '71234567');

        // si al volver se corrige el carnet, el id sigue al carnet
        final p2 = await repo.crear(
          cliente: otraVez,
          ciIngresado: '9988777 CB',
          lavanderiaId: 'lav1',
          lavanderiaNombre: 'Lavandería Uno',
          empleadoNombre: 'Ana (empleado)',
        );
        expect(p2.clienteId, 'mostrador:9988777CB');
      },
    );

    test('cliente sin la app sin carnet no se puede crear', () async {
      final sinCi = ClienteEncontrado.sinCuenta(nombre: 'Pedro', ci: '');
      expect(
        () => repo.crear(
          cliente: sinCi,
          ciIngresado: '',
          lavanderiaId: 'lav1',
          lavanderiaNombre: 'L',
          empleadoNombre: 'Ana',
        ),
        throwsArgumentError,
      );
    });
  });
}
