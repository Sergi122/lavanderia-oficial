import 'package:flutter/material.dart';

/// Actividades que puede marcar un empleado (RF-22). Las escribe Personal y las muestra el panel 3D.
const actividades = <String, (IconData, String)>{
  'descanso': (Icons.coffee_outlined, 'Descansando'),
  'recepcion': (Icons.room_service_outlined, 'En recepción'),
  'lavando': (Icons.local_laundry_service_outlined, 'Lavadora'),
  'secando': (Icons.cyclone_outlined, 'Secadora'),
  'planchando': (Icons.iron_outlined, 'Planchando'),
  'vapor': (Icons.dry_cleaning_outlined, 'Vapor / lavado en seco'),
  'colgando': (Icons.checkroom_outlined, 'Colgando ropa'),
  'prensa': (Icons.compress_rounded, 'Prensa / planchado'),
};
