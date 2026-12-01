// Misma prueba E2E de test/e2e/login_y_pedido_e2e_test.dart, pero corriendo
// en un celular o emulador real:
//   flutter test integration_test/login_y_pedido_e2e_test.dart -d <id-celular>
import 'package:integration_test/integration_test.dart';

import '../test/e2e/login_y_pedido_e2e_test.dart' as flujo;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  flujo.main();
}
