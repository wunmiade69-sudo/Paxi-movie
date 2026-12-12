import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/core/theme/paxi_theme.dart';
import 'package:movieplayer/core/widgets/paxi_components.dart';

void main() {
  testWidgets('PaxiEmptyState renders title and message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: PaxiTheme.dark,
        home: const Scaffold(
          body: PaxiEmptyState(
            icon: Icons.movie_outlined,
            title: 'Nothing here yet',
            message: 'Your movies will appear here.',
          ),
        ),
      ),
    );

    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(find.text('Your movies will appear here.'), findsOneWidget);
  });

  testWidgets('PaxiStatusChip renders its label', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: PaxiStatusChip(label: 'FREE WITH ADS')),
      ),
    );

    expect(find.text('FREE WITH ADS'), findsOneWidget);
  });
}
