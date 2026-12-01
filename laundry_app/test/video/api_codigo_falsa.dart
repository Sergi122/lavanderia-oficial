import 'package:laundry_app/modulos/cuentas/datos/codigo_correo_api.dart';

/// Igual que CodigoCorreoApi pero sin red: el envío sale bien y el código
/// escrito se toma como incorrecto (para mostrar el mensaje de error).
class ApiCodigoFalsa implements CodigoCorreoApi {
  static ResultadoCodigo resultado = ResultadoCodigo.incorrecto;
  @override
  Future<(ResultadoEnvio, int)> enviar() async => (ResultadoEnvio.enviado, 0);
  @override
  Future<(ResultadoCodigo, int?)> verificar(String codigo) async => (resultado, 4);
}
