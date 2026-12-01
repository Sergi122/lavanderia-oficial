// Estado de una solicitud de afiliación (lavandería o repartidor). El
// superadministrador la aprueba o la rechaza en un solo paso.
enum EstadoSolicitud { pendiente, aprobada, rechazada }

EstadoSolicitud estadoSolicitudFromString(String value) {
  return EstadoSolicitud.values.firstWhere(
    (e) => e.name == value,
    orElse: () => EstadoSolicitud.pendiente,
  );
}

extension EstadoSolicitudLabel on EstadoSolicitud {
  String get label {
    switch (this) {
      case EstadoSolicitud.pendiente:
        return 'En revisión';
      case EstadoSolicitud.aprobada:
        return 'Aprobada';
      case EstadoSolicitud.rechazada:
        return 'Rechazada';
    }
  }
}
