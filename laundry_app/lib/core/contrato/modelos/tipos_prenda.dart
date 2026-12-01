/// Prendas que se pueden lavar por bulto (docena o kilo) además de por pieza.
const prendasRegulares = [
  'Camisas / blusas',
  'Poleras',
  'Pantalones de tela',
  'Jeans',
  'Chompas / abrigos',
  'Vestidos',
  'Faldas',
  'Shorts',
];

/// Prendas delicadas o voluminosas que siempre se cobran por pieza,
/// nunca por docena ni por kilo.
const prendasEspeciales = [
  'Trajes (por pieza)',
  'Traje completo',
  'Ropa de cama',
  'Edredones / cobijas',
  'Toallas',
  'Cortinas',
  'Zapatillas',
];

/// Claves que son unidades de cobro y no tipos de prenda («kg», «docena»…).
bool esUnidadDeCobro(String clave) => const {
  'kg',
  'kgs',
  'kilo',
  'kilos',
  'docena',
  'docenas',
  'pieza',
  'piezas',
  'unidad',
  'unidades',
}.contains(clave.trim().toLowerCase());
