import 'package:flutter_test/flutter_test.dart';
import 'package:mificha_web/main.dart';

void main() {
  testWidgets('Renderiza la pantalla de inicio de sesión web',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MiFichaWebApp());
    await tester.pumpAndSettle();

    expect(find.text('MiFicha Web'), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });
}