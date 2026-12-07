/*
 * @empresa Bigbitbyte
 * @autor Ivan Hernandez Hinojosa
 * @creado 24/noviembre/2026
 * @modificado 06/diciembre/2026
 * @descripción Pruebas de humo de la pantalla principal de la aplicación móvil.
 */

import 'package:bigbitbyte_app/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Home screen renders invitation lookup controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Bigbitbyte'), findsOneWidget);
    expect(find.text('Consulta tu invitación'), findsOneWidget);
    expect(find.text('Escanear código QR'), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);
  });
}
