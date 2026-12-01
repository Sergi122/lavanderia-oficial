// Pruebas unitarias de los módulos que no tenían pruebas propias:
// S2 Localización, S4 Personal y empleo, S5 Finanzas.
// La base de datos es un mock en memoria (fake_cloud_firestore).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:laundry_app/core/contrato/datos/admin_empleados_repository.dart';
import 'package:laundry_app/core/contrato/modelos/app_user.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/core/contrato/modelos/solicitud_empleado.dart';
import 'package:laundry_app/core/ubicacion/ubicacion.dart';
import 'package:flutter/material.dart';
import 'package:laundry_app/modulos/finanzas/datos/calculos_finanzas.dart';
import 'package:laundry_app/modulos/finanzas/datos/finanzas_repository.dart';
import 'package:laundry_app/modulos/finanzas/widgets/dialogo_registrar_egreso.dart';
import 'package:laundry_app/modulos/finanzas/widgets/finanzas_widgets.dart';

void main() {
  group('S2 Localización', () {
    test('CP-2.1 distancia: mismo punto = 0 km y es simétrica', () {
      const otro = LatLng(-16.51, -68.15);
      expect(kmEntre(centroLaPaz, centroLaPaz), 0);
      expect(
        kmEntre(centroLaPaz, otro),
        closeTo(kmEntre(otro, centroLaPaz), 1e-9),
      );
    });
    test('CP-2.2 distancia en línea recta se muestra con decimales', () {
      // 0,01° de latitud son ~1,11 km. Antes latlong2 redondeaba al km
      // entero (roundResult); ahora se conservan los decimales.
      expect(kmEntre(centroLaPaz, const LatLng(-16.51, -68.15)), closeTo(1.11, 0.02));
      expect(kmEntre(centroLaPaz, const LatLng(-16.525, -68.15)), closeTo(2.77, 0.03));
    });
    test('CP-2.4 la lavandería guarda su teléfono de contacto (RF-09)', () {
      expect(Lavanderia.fromMap('L1', {'telefono': '72012345'}).telefono, '72012345');
      expect(Lavanderia.fromMap('L2', {}).telefono, '');
    });
    test(
      'CP-2.3 lavandería desactivada se lee como inactiva; sin campo, activa',
      () {
        expect(Lavanderia.fromMap('L1', {'activo': false}).activo, isFalse);
        expect(Lavanderia.fromMap('L2', {}).activo, isTrue);
      },
    );
  });

  group('S4 Personal y empleo', () {
    late FakeFirebaseFirestore db;
    late AdminEmpleadosRepository repo;
    setUp(() async {
      db = FakeFirebaseFirestore();
      repo = AdminEmpleadosRepository(db);
      await db.collection('usuarios').doc('e1').set({'role': 'cliente'});
      await db.collection('solicitudes_empleado').doc('e1').set({
        'uid': 'e1',
        'lavanderiaId': 'L1',
        'estado': 'pendiente',
      });
    });

    test(
      'CP-4.1 aprobar postulante: pasa a empleado de esa lavandería',
      () async {
        final s = SolicitudEmpleado.fromMap(
          (await db.collection('solicitudes_empleado').doc('e1').get()).data()!,
        );
        await repo.aprobar(s);
        final u = (await db.collection('usuarios').doc('e1').get()).data()!;
        expect(u['role'], 'empleado');
        expect(u['lavanderiaId'], 'L1');
        final sol =
            (await db.collection('solicitudes_empleado').doc('e1').get())
                .data()!;
        expect(sol['estado'], 'aprobada');
      },
    );

    test(
      'CP-4.2 despedir: sigue siendo empleado pero queda disponible',
      () async {
        await db.collection('usuarios').doc('e1').set({
          'role': 'empleado',
          'lavanderiaId': 'L1',
        });
        await repo.despedir('e1');
        final u = (await db.collection('usuarios').doc('e1').get()).data()!;
        expect(u['role'], 'empleado');
        expect(u['lavanderiaId'], isNull);
      },
    );

    test(
      'CP-4.3 postular dos veces a la misma convocatoria: error controlado',
      () async {
        await repo.postular('C1', 'e1', 'Ana', '70000000', 'Hola');
        expect(
          () => repo.postular('C1', 'e1', 'Ana', '70000000', 'Otra vez'),
          throwsA(isA<PostulacionRepetidaException>()),
        );
      },
    );

    test('CP-4.4 edad: un día antes del cumpleaños todavía no suma el año', () {
      final hoy = DateTime.now();
      final cumpleManana = DateTime(
        hoy.year - 18,
        hoy.month,
        hoy.day,
      ).add(const Duration(days: 1));
      final cumpleHoy = DateTime(hoy.year - 18, hoy.month, hoy.day);
      AppUser u(DateTime f) =>
          AppUser.fromMap('e1', {'fechaNacimiento': Timestamp.fromDate(f)});
      expect(u(cumpleManana).edad, 17);
      expect(u(cumpleHoy).edad, 18);
    });
  });

  group('S5 Finanzas', () {
    test('CP-5.1 registrar egreso con fecha, monto y autor', () async {
      final db = FakeFirebaseFirestore();
      final repo = FinanzasRepository(
        db,
        MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'adm1')),
      );
      await repo.agregarEgreso(
        'L1',
        'Electricidad',
        150.5,
        fecha: DateTime(2026, 11, 5),
      );
      final docs =
          (await db
                  .collection('lavanderias')
                  .doc('L1')
                  .collection('egresos')
                  .get())
              .docs;
      expect(docs, hasLength(1));
      final e = Egreso.fromMap(docs.single.id, docs.single.data());
      expect(e.descripcion, 'Electricidad');
      expect(e.monto, 150.5);
      expect(e.fecha, DateTime(2026, 11, 5));
      expect(docs.single.data()['creadoPor'], 'adm1');
    });

    test('CP-5.2 egreso sin monto se lee como 0 (no rompe el balance)', () {
      expect(Egreso.fromMap('x', {'descripcion': 'Agua'}).monto, 0);
    });

    test('CP-5.3 formato de montos en bolivianos: «Bs 1 250,50»', () {
      expect(bs(1250.5), 'Bs 1 250,50');
      expect(bs(150), 'Bs 150,00');
      expect(bs(12500), 'Bs 12 500,00');
      expect(bs(1234567.891), 'Bs 1 234 567,89');
      expect(bs(-40), '-Bs 40,00');
      expect(bs(40, signo: true), '+Bs 40,00');
      expect(bs(0, signo: true), 'Bs 0,00');
    });

    test('CP-5.4 monto vacío, cero, negativo o con letras se rechaza', () {
      expect(validarMonto(''), isNotNull);
      expect(validarMonto('   '), isNotNull);
      expect(validarMonto('0'), isNotNull);
      expect(validarMonto('0,00'), isNotNull);
      expect(validarMonto('-15'), isNotNull);
      expect(validarMonto('abc'), isNotNull);
      expect(validarMonto('150'), isNull);
      expect(validarMonto('150,50'), isNull);
      expect(leerMonto('150,50'), 150.5);
    });

    testWidgets(
      'CP-5.5 diálogo: monto inválido muestra el error y no se cierra',
      (tester) async {
        NuevoEgreso? resultado;
        var cerrado = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  resultado = await mostrarDialogoRegistrarEgreso(context);
                  cerrado = true;
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('abrir'));
        await tester.pumpAndSettle();
        for (final malo in ['', '0', '-5']) {
          await tester.enterText(find.byKey(const Key('montoEgreso')), malo);
          await tester.tap(find.byKey(const Key('guardarEgreso')));
          await tester.pumpAndSettle();
          expect(find.text('Registrar egreso'), findsOneWidget, reason: malo);
          expect(cerrado, isFalse);
        }
        expect(find.text('El monto debe ser mayor que cero.'), findsOneWidget);
        await tester.enterText(find.byKey(const Key('montoEgreso')), '120,5');
        await tester.tap(find.byKey(const Key('guardarEgreso')));
        await tester.pumpAndSettle();
        expect(cerrado, isTrue);
        expect(resultado!.monto, 120.5);
        expect(resultado!.descripcion, 'Electricidad');
      },
    );

    test('CP-5.6 categoría: se guarda «Categoría — detalle» y se reconoce', () {
      expect(componerDescripcion('Agua', 'factura oct'), 'Agua — factura oct');
      expect(categoriaDe('Agua — factura oct'), 'Agua');
      expect(detalleDe('Agua — factura oct'), 'factura oct');
      // Gastos viejos guardados antes del rediseño siguen agrupándose.
      expect(categoriaDe('Detergente / jabón'), 'Detergente');
      expect(categoriaDe('Taxi al proveedor'), 'Otro');
    });

    test('CP-5.7 cambio de período: 7 días, mes, año y rango elegido', () {
      final hoy = DateTime(2026, 11, 22, 15);
      final semana = Periodo.de(TipoPeriodo.semana, hoy: hoy);
      expect(semana.dias, 7);
      expect(semana.rangoTexto, '16/11 – 22/11');
      expect(Periodo.de(TipoPeriodo.mes, hoy: hoy).dias, 22);
      expect(
        Periodo.de(TipoPeriodo.ano, hoy: hoy).inicio,
        DateTime(2026, 1, 1),
      );
      final rango = Periodo.de(
        TipoPeriodo.calendario,
        hoy: hoy,
        elegido: DateTimeRange(
          start: DateTime(2026, 11, 3),
          end: DateTime(2026, 11, 5),
        ),
      );
      expect(rango.dias, 3);
      expect(rango.contiene(DateTime(2026, 11, 5, 23, 0)), isTrue);
      expect(rango.contiene(DateTime(2026, 11, 6)), isFalse);
      expect(rango.anterior.dias, 3);
      expect(rango.anterior.inicio, DateTime(2026, 10, 31));

      // Al cambiar el período los totales se recalculan.
      final egresos = [
        Egreso(
          id: 'a',
          descripcion: 'Agua',
          monto: 100,
          fecha: DateTime(2026, 11, 4),
        ),
        Egreso(
          id: 'b',
          descripcion: 'Electricidad',
          monto: 50,
          fecha: DateTime(2026, 11, 20),
        ),
      ];
      double gastos(Periodo p) => DatosFinanzas.calcular(
        periodo: p,
        pedidos: const [],
        egresos: egresos,
        equipo: const [],
      ).totalGastos;
      expect(gastos(rango), 100);
      expect(gastos(semana), 50);
      expect(gastos(Periodo.de(TipoPeriodo.mes, hoy: hoy)), 150);
    });

    test('CP-5.8 planilla prorrateada a los días del período', () {
      expect(prorratear(3000, 30), 3000);
      expect(prorratear(3000, 7), 700);
      final equipo = [
        const AppUser(
          uid: 'e1',
          nombre: 'Ana',
          email: '',
          role: UserRole.empleado,
          salarioEmpleado: 3000,
        ),
        const AppUser(
          uid: 'e2',
          nombre: 'Luis',
          email: '',
          role: UserRole.empleado,
          salarioEmpleado: 1500,
        ),
        const AppUser(
          uid: 'e3',
          nombre: 'Sin sueldo',
          email: '',
          role: UserRole.empleado,
        ),
      ];
      final d = DatosFinanzas.calcular(
        periodo: Periodo.de(TipoPeriodo.semana, hoy: DateTime(2026, 11, 22)),
        pedidos: const [],
        egresos: const [],
        equipo: equipo,
      );
      expect(d.planillaMensual, 4500);
      expect(d.planillaPeriodo, closeTo(1050, 0.001));
      expect(d.planilla.first.delPeriodo, closeTo(700, 0.001));
      expect(d.faltanSalarios, isTrue);
      // La planilla es una categoría más de los egresos y entra al balance.
      expect(d.porCategoria.single.nombre, 'Planilla');
      expect(d.balance, closeTo(-1050, 0.001));
    });
  });
}
