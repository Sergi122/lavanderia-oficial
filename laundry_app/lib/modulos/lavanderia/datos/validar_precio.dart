// RF-13 / dcu09 flujo alterno «Precio inválido»: el precio de un servicio debe
// ser un número mayor que 0. Acepta coma o punto decimal ("12,5" o "12.5").

/// Convierte el texto a número; null si no es un número válido.
double? leerPrecio(String texto) {
  final limpio = texto.trim().replaceAll(',', '.');
  if (limpio.isEmpty) return null;
  final v = double.tryParse(limpio);
  if (v == null || v.isNaN || v.isInfinite) return null;
  return v;
}

/// Mensaje de error para mostrar en el campo, o null si el precio es válido.
String? errorPrecio(String texto) {
  if (texto.trim().isEmpty) return 'Escribe el precio';
  final v = leerPrecio(texto);
  if (v == null) return 'Precio inválido: solo números';
  if (v <= 0) return 'Precio inválido: debe ser mayor que 0';
  return null;
}

/// Igual que [errorPrecio] pero para campos opcionales (vacío = sin precio).
String? errorPrecioOpcional(String texto) =>
    texto.trim().isEmpty ? null : errorPrecio(texto);
