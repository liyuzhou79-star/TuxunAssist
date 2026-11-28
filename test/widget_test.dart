import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/main.dart';

void main() {
  testWidgets('home shows the two main cards', (tester) async {
    await tester.pumpWidget(const TuxunAssistApp());
    expect(find.text('协助别人'), findsOneWidget);
    expect(find.text('请求协助'), findsOneWidget);
    expect(find.text('权限检查'), findsOneWidget);
  });
}
