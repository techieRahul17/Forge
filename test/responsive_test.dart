import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/layout/responsive.dart';

void main() {
  group('WindowClass', () {
    test('maps widths to Material size classes', () {
      expect(WindowClass.of(375), WindowClass.compact);
      expect(WindowClass.of(599), WindowClass.compact);
      expect(WindowClass.of(600), WindowClass.medium);
      expect(WindowClass.of(1023), WindowClass.medium);
      expect(WindowClass.of(1024), WindowClass.expanded);
      expect(WindowClass.compact.hasSideNav, isFalse);
      expect(WindowClass.medium.hasSideNav, isTrue);
    });
  });

  group('ResponsiveFrame', () {
    Future<double> innerWidth(WidgetTester tester, Size window) async {
      tester.view.physicalSize = window;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late double seen;
      await tester.pumpWidget(
        MaterialApp(
          home: ResponsiveFrame(
            maxWidth: 700,
            child: Builder(
              builder: (context) {
                seen = MediaQuery.sizeOf(context).width;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      return seen;
    }

    testWidgets('is a no-op on a phone', (tester) async {
      expect(await innerWidth(tester, const Size(390, 844)), 390);
    });

    testWidgets('reports the column width to descendants on wide windows', (tester) async {
      expect(await innerWidth(tester, const Size(1400, 900)), 700);
    });
  });

  testWidgets('ResponsiveGrid reflows columns by width', (tester) async {
    Future<int> rowsAt(double width) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: width,
              child: ResponsiveGrid(
                minTileWidth: 150,
                children: List.generate(4, (i) => SizedBox(height: 40, key: ValueKey(i))),
              ),
            ),
          ),
        ),
      );
      return find.byType(Row).evaluate().length;
    }

    expect(await rowsAt(340), 2); // 2 x 2 on a phone
    expect(await rowsAt(700), 1); // 1 x 4 on a tablet
  });
}
