import 'package:lablink/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final role in ['student', 'attendant', 'admin']) {
    testWidgets('$role panel and navigation', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final data = <String, dynamic>{
        'me': {'name': 'Test User', 'role': role},
        'alerts': [],
        'items': [
          {
            'id': 1,
            'name': 'Scope',
            'specs': '50 MHz',
            'lab': 1,
            'category': 1,
            'category_name': 'Tech',
            'attendant': 'Staff',
            'stock': 2,
            'capacity': 2,
            'station': 'A1',
            'windows': [],
          },
        ],
        'loans': [
          {
            'student': 2,
            'item': 1,
            'name': 'Scope',
            'id': 2,
            'borrower': 'User',
            'station': 'A1',
            'status': 'active',
            'qty': 1,
            'start_at': 1000,
            'end_at': 2000,
          },
        ],
        'staff': [
          {'name': 'Staff', 'email': 'a@example.org'},
        ],
        'categories': [
          {'id': 1, 'name': 'Tech'},
        ],
        'labs': [
          {'id': 1, 'name': 'A1'},
        ],
      };
      await tester.pumpWidget(
        MaterialApp(home: Desk(data, () async {}, () {})),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (role == 'attendant') {
        await tester.tap(find.text('Register equipment'));
        await tester.pumpAndSettle();
        expect(find.text('Loan windows'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.receipt_long_outlined));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(
        find.byIcon(
          role == 'admin' ? Icons.bar_chart : Icons.notifications_outlined,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(role == 'admin' ? 'Top borrowers' : 'You’re all caught up.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }
}
