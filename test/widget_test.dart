import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:now_to_do/shared/enums/task_priority.dart';
import 'package:now_to_do/shared/widgets/priority_badge.dart';

void main() {
  testWidgets('PriorityBadge renders correct label smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const TestAppWrapper(
        child: PriorityBadge(priority: TaskPriority.imp),
      ),
    );

    expect(find.text('IMP'), findsOneWidget);
  });
}

class TestAppWrapper extends StatelessWidget {
  final Widget child;
  const TestAppWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(body: Center(child: child)),
    );
  }
}
