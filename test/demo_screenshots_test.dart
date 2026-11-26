import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quote_explorer/main.dart';

void main() {
  setUp(configureDependencies);
  tearDown(() async => getIt.reset());

  testWidgets('captures app demo screens', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    getIt<Dio>().interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: [
                {
                  'quote':
                      'Boxing is the only sport you can get your brain shook, '
                          'your money took and your name in the undertaker book.',
                  'author': 'Joe Frazier',
                  'category': 'money',
                },
              ],
            ),
          );
        },
      ),
    );

    await tester.pumpWidget(
      const RepaintBoundary(
        key: ValueKey('demo-screenshot'),
        child: QuoteExplorerApp(),
      ),
    );
    await expectLater(
      find.byKey(const ValueKey('demo-screenshot')),
      matchesGoldenFile('../screenshots/01-start.png'),
    );

    await tester.tap(find.text('Получить цитату'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(const ValueKey('demo-screenshot')),
      matchesGoldenFile('../screenshots/02-quote.png'),
    );

    await tester.tap(find.text('В избранное'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.favorite_outline));
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(const ValueKey('demo-screenshot')),
      matchesGoldenFile('../screenshots/03-favorites.png'),
    );
  });
}
