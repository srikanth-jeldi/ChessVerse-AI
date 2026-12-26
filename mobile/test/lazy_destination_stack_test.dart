import 'package:chessverse_ai/core/lazy_destination_stack.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opens the requested tab first and retains visited tab state',
      (tester) async {
    Widget shell(int index, String label) => Directionality(
      textDirection: TextDirection.ltr,
      child: LazyDestinationStack(
        index: index,
        children: [
          const Text('Home'),
          const Text('Play'),
          StatefulBuilder(builder: (_, _) => Text(label)),
        ],
      ),
    );

    await tester.pumpWidget(shell(2, 'Puzzles'));
    expect(find.text('Home', skipOffstage: false), findsNothing);
    expect(find.text('Puzzles'), findsOneWidget);
    final original = tester.state(find.byType(StatefulBuilder));
    await tester.pumpWidget(shell(0, 'Puzzles'));
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Play', skipOffstage: false), findsNothing);
    expect(TickerMode.valuesOf(original.context).enabled, isFalse);
    await tester.pumpWidget(shell(2, 'Daily'));
    expect(find.text('Daily'), findsOneWidget);
    expect(tester.state(find.byType(StatefulBuilder)), same(original));
    expect(TickerMode.valuesOf(original.context).enabled, isTrue);
  });
}
