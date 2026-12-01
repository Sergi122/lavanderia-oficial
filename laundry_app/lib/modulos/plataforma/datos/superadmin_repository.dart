import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/modelos/app_user.dart';
import '../../../core/contrato/modelos/lavanderia.dart';
import '../../../core/contrato/modelos/pedido.dart';

/// Fecha de alta guardada en un doc (`creadoEn`; los usuarios viejos no lo
/// tienen y se usa cuándo aceptaron los términos al registrarse).
DateTime? _fechaAlta(Map<String, dynamic> data, [String? respaldo]) {
  final v = data['creadoEn'] ?? (respaldo == null ? null : data[respaldo]);
  return v is Timestamp ? v.toDate() : null;
}

typedef ConAlta<T> = ({T dato, DateTime? alta});

/// Una sola lectura de `usuarios` para el panel: la lista (pestañas
/// Usuarios/Repartidores) y su fecha de alta (filtro de Métricas, RF-51).
final usuariosConAltaProvider = StreamProvider<List<ConAlta<AppUser>>>((ref) {
  final firestore = ref.watch(firestoreProvider);
  return escuchaConReintento(
    () => firestore
        .collection('usuarios')
        .snapshots()
        .map(
          (snap) => [
            for (final d in snap.docs)
              (
                dato: AppUser.fromMap(d.id, d.data()),
                alta: _fechaAlta(d.data(), 'terminosAceptadosEn'),
              ),
          ],
        ),
  );
});

final todosLosUsuariosProvider = Provider<AsyncValue<List<AppUser>>>(
  (ref) => ref
      .watch(usuariosConAltaProvider)
      .whenData((l) => [for (final u in l) u.dato]),
);

final lavanderiasConAltaProvider = StreamProvider<List<ConAlta<Lavanderia>>>((
  ref,
) {
  final firestore = ref.watch(firestoreProvider);
  return escuchaConReintento(
    () => firestore
        .collection('lavanderias')
        .snapshots()
        .map(
          (snap) => [
            for (final d in snap.docs)
              (
                dato: Lavanderia.fromMap(d.id, d.data()),
                alta: _fechaAlta(d.data()),
              ),
          ],
        ),
  );
});

final todasLasLavanderiasProvider = Provider<AsyncValue<List<Lavanderia>>>(
  (ref) => ref
      .watch(lavanderiasConAltaProvider)
      .whenData((l) => [for (final x in l) x.dato]),
);

final pedidosRecientesProvider = StreamProvider<List<Pedido>>((ref) {
  final firestore = ref.watch(firestoreProvider);
  return escuchaConReintento(
    () => firestore
        .collection('pedidos')
        .orderBy('creadoEn', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((d) => Pedido.fromMap(d.id, d.data())).toList(),
        ),
  );
});

/// Períodos del filtro de métricas (RF-51).
enum PeriodoMetricas {
  hoy('Hoy'),
  semana('7 días'),
  mes('Este mes'),
  anio('Este año'),
  todo('Todo');

  final String etiqueta;
  const PeriodoMetricas(this.etiqueta);

  /// Desde cuándo se cuenta (null = desde siempre).
  DateTime? desde([DateTime? ahora]) {
    final n = ahora ?? DateTime.now();
    return switch (this) {
      PeriodoMetricas.hoy => DateTime(n.year, n.month, n.day),
      PeriodoMetricas.semana => n.subtract(const Duration(days: 7)),
      PeriodoMetricas.mes => DateTime(n.year, n.month),
      PeriodoMetricas.anio => DateTime(n.year),
      PeriodoMetricas.todo => null,
    };
  }

  bool incluye(DateTime? fecha, [DateTime? ahora]) {
    final d = desde(ahora);
    if (d == null) return true;
    return fecha != null && !fecha.isBefore(d);
  }
}

/// Pedidos creados en el período: se cuentan en el servidor (count) para no
/// bajar todos los pedidos. Con rango solo en `creadoEn` alcanza el índice
/// automático de un campo.
final pedidosEnPeriodoProvider = FutureProvider.autoDispose
    .family<int, PeriodoMetricas>((ref, periodo) async {
      final firestore = ref.watch(firestoreProvider);
      Query<Map<String, dynamic>> q = firestore.collection('pedidos');
      final desde = periodo.desde();
      if (desde != null) {
        q = q.where(
          'creadoEn',
          isGreaterThanOrEqualTo: Timestamp.fromDate(desde),
        );
      }
      final r = await q.count().get();
      return r.count ?? 0;
    });

final superadminRepositoryProvider = Provider<SuperadminRepository>((ref) {
  return SuperadminRepository(ref.watch(firestoreProvider));
});

class SuperadminRepository {
  final FirebaseFirestore _firestore;

  SuperadminRepository(this._firestore);

  Future<void> cambiarRol(String uid, UserRole nuevoRole) {
    return _firestore.collection('usuarios').doc(uid).update({
      'role': nuevoRole.name,
    });
  }

  /// Al suspender se guarda el motivo (lo ve la persona al intentar entrar);
  /// al reactivar se borra.
  Future<void> toggleActivoUsuario(
    String uid,
    bool activo, {
    String motivo = '',
  }) {
    return _firestore.collection('usuarios').doc(uid).update({
      'activo': activo,
      'motivoSuspension': activo ? '' : motivo,
    });
  }

  Future<void> toggleActivoLavanderia(String lavanderiaId, bool activo) {
    return _firestore.collection('lavanderias').doc(lavanderiaId).update({
      'activo': activo,
    });
  }
}
