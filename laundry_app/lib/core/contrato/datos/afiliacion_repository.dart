import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../sesion/auth_repository.dart';
import '../modelos/solicitud_lavanderia.dart';
import '../modelos/solicitud_repartidor.dart';

/// Solicitudes de afiliación que revisa el superadministrador: abrir una
/// lavandería y postular como repartidor. Las usan el panel de la plataforma
/// y la pantalla de solicitudes del módulo de afiliación.
final solicitudesLavanderiaPendientesProvider =
    StreamProvider<List<SolicitudLavanderia>>((ref) {
      final firestore = ref.watch(firestoreProvider);
      return escuchaConReintento(
        () => firestore
            .collection('solicitudes_lavanderia')
            .where('estado', isEqualTo: 'pendiente')
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map((d) => SolicitudLavanderia.fromMap(d.data()))
                  .toList(),
            ),
      );
    });

final solicitudesRepartidorPendientesProvider =
    StreamProvider<List<SolicitudRepartidor>>((ref) {
      final firestore = ref.watch(firestoreProvider);
      return escuchaConReintento(
        () => firestore
            .collection('solicitudes_repartidor')
            .where('estado', isEqualTo: 'pendiente')
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map((d) => SolicitudRepartidor.fromMap(d.data()))
                  .toList(),
            ),
      );
    });

final afiliacionRepositoryProvider = Provider<AfiliacionRepository>((ref) {
  return AfiliacionRepository(ref.watch(firestoreProvider));
});

class AfiliacionRepository {
  final FirebaseFirestore _firestore;

  AfiliacionRepository(this._firestore);

  /// Una sola etapa: el superadministrador revisa la identidad del dueño
  /// (carnet, selfies, comparación de rostro) y el local (ubicación, NIT,
  /// fotos, duplicados). Al aprobar se publica la lavandería y el dueño pasa
  /// a ser su administrador.
  Future<void> aprobarLavanderia(SolicitudLavanderia solicitud) async {
    final batch = _firestore.batch();

    final nuevaLavanderia = _firestore.collection('lavanderias').doc();
    batch.set(nuevaLavanderia, {
      ...solicitud.toLavanderiaMap(),
      // Fecha de alta para filtrar las métricas por período (RF-51).
      'creadoEn': FieldValue.serverTimestamp(),
    });

    final usuarioDoc = _firestore
        .collection('usuarios')
        .doc(solicitud.propietarioUid);
    batch.update(usuarioDoc, {
      'role': 'admin',
      'lavanderiaId': nuevaLavanderia.id,
    });

    final solicitudDoc = _firestore
        .collection('solicitudes_lavanderia')
        .doc(solicitud.propietarioUid);
    batch.update(solicitudDoc, {'estado': 'aprobada'});

    await batch.commit();
  }

  Future<void> rechazarLavanderia(String propietarioUid, String motivo) {
    return _firestore
        .collection('solicitudes_lavanderia')
        .doc(propietarioUid)
        .update({'estado': 'rechazada', 'motivoRechazo': motivo});
  }

  /// Aprueba la postulación y promueve al usuario al rol repartidor.
  Future<void> aprobarRepartidor(SolicitudRepartidor solicitud) async {
    final batch = _firestore.batch();

    final usuarioDoc = _firestore.collection('usuarios').doc(solicitud.uid);
    batch.update(usuarioDoc, {'role': 'repartidor'});

    final solicitudDoc = _firestore
        .collection('solicitudes_repartidor')
        .doc(solicitud.uid);
    batch.update(solicitudDoc, {'estado': 'aprobada'});

    await batch.commit();
  }

  Future<void> rechazarRepartidor(String uid, String motivo) {
    return _firestore.collection('solicitudes_repartidor').doc(uid).update({
      'estado': 'rechazada',
      'motivoRechazo': motivo,
    });
  }
}
