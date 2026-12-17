import 'package:flutter_test/flutter_test.dart';
import 'package:lastpawn/main.dart';

void main() {
  testWidgets('Last Pawn app loads dashboard', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const LastPawnApp());

    // Verify Dashboard title loads
    expect(find.text('LAST PAWN'), findsWidgets);
    expect(find.text('Pass & Play (Local PvP)'), findsOneWidget);
  });
}
