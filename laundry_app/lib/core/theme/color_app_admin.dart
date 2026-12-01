import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../contrato/modelos/app_user.dart';
import '../sesion/auth_repository.dart';

/// Color de la app que eligió el admin (dueño) para SU app. Se guarda en su
/// lavandería (`colorApp`) y solo se aplica cuando quien entra es ese admin:
/// clientes, empleados y repartidores siguen viendo el azul de siempre.
final colorAppAdminProvider = StreamProvider<Color?>((ref) {
  final u = ref.watch(currentAppUserProvider).valueOrNull;
  final lavId = u?.lavanderiaId;
  if (u == null || u.role != UserRole.admin || lavId == null || lavId.isEmpty) {
    return Stream.value(null);
  }
  return ref
      .watch(firestoreProvider)
      .collection('lavanderias')
      .doc(lavId)
      .snapshots()
      .map((d) {
        final v = d.data()?['colorApp'];
        return v is int ? Color(v) : null;
      });
});

/// Guarda el color elegido por el admin en su lavandería.
Future<void> guardarColorApp(WidgetRef ref, String lavanderiaId, Color c) {
  return ref
      .read(firestoreProvider)
      .collection('lavanderias')
      .doc(lavanderiaId)
      .update({'colorApp': c.toARGB32()});
}

/// Vuelve a dibujar toda la app (los colores fijos leen el tema al construir).
void redibujarTodo() {
  void marcar(Element e) {
    e.markNeedsBuild();
    e.visitChildren(marcar);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(marcar);
}
