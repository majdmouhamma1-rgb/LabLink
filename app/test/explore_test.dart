import 'dart:async';

import 'package:lablink/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Data inventory({bool conflict = false}) => {
  'items': [
    for (final id in [1, 2])
      <String, dynamic>{
        'id': id,
        'category': id,
        'lab': id,
        'station': 'A$id',
        'category_name': 'Lab',
        'name': id == 1 ? 'Oscilloscope' : '3D printer',
        'specs': 'Sample $id',
        'stock': 2,
        'windows': [
          {'start_at': 0, 'end_at': 4102444800},
        ],
      },
  ],
  'categories': [
    {'id': 1, 'name': 'Science'},
    {'id': 2, 'name': 'Maker'},
  ],
  'labs': [
    {'id': 1, 'name': 'A1'},
    {'id': 2, 'name': 'A2'},
  ],
  'loans': [
    if (conflict)
      {
        'name': 'Camera',
        'status': 'reserved',
        'start_at': 1,
        'end_at': 4102444800,
      },
  ],
};
final available = <String, dynamic>{
  'items': [
    {'id': 1, 'left': 1},
  ],
};
Widget view(
  Future<Data> Function(String, Data) lookup, {
  bool conflict = false,
}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: Explore(
        inventory(conflict: conflict),
        (i, s) async {},
        lookup: lookup,
      ),
    ),
  ),
);
void main() {
  testWidgets(
    'Immediate catalogue, automatic stock check, filter, disabled unavailable action',
    (t) async {
      final pending = Completer<Data>();
      await t.pumpWidget(
        view((op, request) {
          expect(op, 'search');
          return pending.future;
        }),
      );
      expect(find.text('Oscilloscope'), findsOneWidget);
      expect(find.text('3D printer'), findsOneWidget);
      expect(find.text('Checking…'), findsNWidgets(2));
      pending.complete(available);
      await t.pumpAndSettle();
      expect(find.text('Available'), findsOneWidget);
      expect(find.text('Unavailable'), findsOneWidget);
      expect(
        t
            .widget<FilledButton>(find.byKey(const ValueKey('reserve-1')))
            .onPressed,
        isNotNull,
      );
      expect(
        t
            .widget<FilledButton>(find.byKey(const ValueKey('reserve-2')))
            .onPressed,
        isNull,
      );
      await t.tap(find.text('Available only'));
      await t.pumpAndSettle();
      expect(find.text('3D printer'), findsNothing);
      await t.tap(find.text('Available only'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'PRINTER');
      await t.pump();
      expect(find.text('3D printer'), findsOneWidget);
      expect(find.text('Oscilloscope'), findsNothing);
    },
  );
  testWidgets('Increasing quantity disables a one-unit slot', (t) async {
    await t.pumpWidget(view((_, _) async => available));
    await t.pumpAndSettle();
    await t.tap(find.byType(ExpansionTile));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('More units'));
    await t.pumpAndSettle();
    expect(find.text('Unavailable'), findsNWidgets(2));
    expect(find.text('Reserve × 2'), findsNWidgets(2));
  });
  testWidgets('Failure keeps inventory visible and retry recovers', (t) async {
    int attempt = 0;
    await t.pumpWidget(
      view((_, _) async {
        if (attempt++ == 0) throw 'Offline';
        return available;
      }),
    );
    await t.pumpAndSettle();
    expect(find.text('Unconfirmed'), findsNWidgets(2));
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    expect(find.text('Available'), findsOneWidget);
  });
  testWidgets('Overlapping loan is explained', (t) async {
    await t.pumpWidget(view((_, _) async => {'items': []}, conflict: true));
    await t.pumpAndSettle();
    expect(find.textContaining('already have Camera'), findsOneWidget);
    expect(find.text('Unavailable'), findsNWidgets(2));
  });
  testWidgets('A stale result cannot replace fresh inventory', (t) async {
    final first = Completer<Data>();
    await t.pumpWidget(view((_, _) => first.future));
    await t.pumpWidget(view((_, _) async => available));
    await t.pumpAndSettle();
    first.complete({'items': []});
    await t.pumpAndSettle();
    expect(find.text('Available'), findsOneWidget);
  });
}
