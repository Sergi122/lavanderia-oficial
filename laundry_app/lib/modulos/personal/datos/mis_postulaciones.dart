import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sesion/auth_repository.dart';

/// dcu10 «Postulación repetida»: ¿el empleado con sesión ya postuló a esta
/// convocatoria? Escucha su propio doc `convocatorias/{id}/postulantes/{uid}`
/// (las reglas ya le dejan leerlo), así el botón «Postular» cambia a
/// «Ya postulaste» apenas se envía, sin recargar la lista.
final yaPostuleProvider = StreamProvider.autoDispose.family<bool, String>((
  ref,
  convocatoriaId,
) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(false);
  final fs = ref.watch(firestoreProvider);
  return escuchaConReintento(
    () => fs
        .collection('convocatorias')
        .doc(convocatoriaId)
        .collection('postulantes')
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists),
  );
});
