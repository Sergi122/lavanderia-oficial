import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/datos/actividad_auto.dart';
import 'package:laundry_app/core/contrato/modelos/app_user.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';

final _inicio = DateTime(2026, 11, 10, 9);

Pedido _pedido(
  String id,
  String estado, [
  List<Map<String, dynamic>> h = const [],
]) => Pedido.fromMap(id, {
  'estado': estado,
  'lavanderiaId': 'L',
  'prendas': {'Jeans': 2.0},
  'historialEstados': [
    for (final c in h) {...c, 'fecha': Timestamp.fromDate(_inicio)},
  ],
});

AppUser _emp(String uid, [String act = 'descanso', DateTime? en]) =>
    AppUser.fromMap(uid, {
      'nombre': uid,
      'role': 'empleado',
      'actividad': act,
      if (en != null) 'actividadEn': Timestamp.fromDate(en),
    });

final _deLuis = _pedido('p1', 'enProceso', [
  {'estado': 'enProceso', 'porUid': 'luis'},
]);

void main() {
  test('trabaja solo quien aceptó un pedido en proceso; el resto descansa', () {
    final r = actividadesAutomaticas(
      [_emp('ana'), _emp('luis'), _emp('rosa', 'recepcion')],
      [
        _deLuis,
        _pedido('p2', 'listo', [
          {'estado': 'enProceso', 'porUid': 'ana'},
          {'estado': 'listo', 'porUid': 'ana'},
        ]),
      ],
      ahora: _inicio.add(const Duration(minutes: 5)),
    );
    expect(r, {'ana': 'descanso', 'luis': 'lavando', 'rosa': 'descanso'});
  });

  test(
    'pasa por las máquinas del local en orden: lavadora, secadora, prensa',
    () {
      String a(int min) => actividadesAutomaticas(
        [_emp('luis')],
        [_deLuis],
        ahora: _inicio.add(Duration(minutes: min)),
      )['luis']!;
      expect(
        [a(5), a(40), a(80), a(300)],
        ['lavando', 'secando', 'prensa', 'prensa'],
      );
    },
  );

  test('solo usa las máquinas que tiene el local', () {
    String a(int min) => actividadesAutomaticas(
      [_emp('luis')],
      [_deLuis],
      maquinas: ['lavando', 'vapor'],
      ahora: _inicio.add(Duration(minutes: min)),
    )['luis']!;
    expect([a(5), a(40), a(200)], ['lavando', 'vapor', 'vapor']);
  });

  test(
    'respeta la máquina que eligió después de aceptar, si el local la tiene',
    () {
      final elegida = _inicio.add(const Duration(minutes: 3));
      final r = actividadesAutomaticas(
        [_emp('luis', 'prensa', elegida), _emp('ana', 'vapor', elegida)],
        [
          _deLuis,
          _pedido('p3', 'enProceso', [
            {'estado': 'enProceso', 'porUid': 'ana'},
          ]),
        ],
        ahora: _inicio.add(const Duration(minutes: 5)),
      );
      // el local por defecto no tiene vapor → Ana sigue el orden normal
      expect(r, {'luis': 'prensa', 'ana': 'lavando'});
    },
  );

  test('máquinas por defecto si la lavandería no las configuró', () {
    final l = Lavanderia.fromMap('x', {});
    expect(l.maquinas, ['lavando', 'secando', 'prensa']);
  });

  test('cantidades guardadas como 2.0 se leen como enteros', () {
    expect(_pedido('p', 'recibido').prendas, {'Jeans': 2});
  });
}
