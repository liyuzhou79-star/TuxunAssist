import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tuxunassist/main.dart';

void main() {
  testWidgets('home shows the two main cards', (tester) async {
    // The app-lock gate (v0.6.207) reads the settings
    // store before the first frame; give the test the
    // standard in-memory store (empty = lock unarmed).
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const TuxunAssistApp());
    // The app-lock gate (v0.6.207) reads its settings
    // before the first unlocked frame: let that land
    // (unarmed in the test environment, so home follows).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('协助别人'), findsOneWidget);
    expect(find.text('请求协助'), findsOneWidget);
    expect(find.text('权限检查'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    // The old non-tappable intro card is gone.
    expect(find.text('同屏协助'), findsNothing);
  });
}
