import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/shared/maps/route_map.dart';
import 'package:firefly_mobile/shared/maps/route_map_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

RouteMapData data({bool empty = false}) => RouteMapData(
  legs: empty
      ? []
      : [
          for (final code in RouteTransportStyle.modes.keys)
            RouteMapLeg(
              fromIndex: 0,
              toIndex: 1,
              transportCode: code,
              geometry: RouteLineGeometry([
                [const RouteCoordinate(13, 52), const RouteCoordinate(16, 48)],
              ]),
            ),
        ],
  points: [
    const RouteMapPoint(
      position: RouteCoordinate(13, 52),
      name: 'Berlin',
      orderIndex: 0,
    ),
  ],
);

void main() {
  late List<VoidCallback> ready, errors;
  setUp(() {
    ready = [];
    errors = [];
  });
  Widget surface(
    BuildContext context,
    RouteMapData data,
    VoidCallback onReady,
    VoidCallback onError,
  ) {
    ready.add(onReady);
    errors.add(onError);
    return const ColoredBox(key: ValueKey('fake-map'), color: Colors.black);
  }

  Widget host(
    RouteMapData data, {
    Duration timeout = const Duration(seconds: 35),
  }) => MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(
      body: SingleChildScrollView(
        child: RouteMap(
          data: data,
          surfaceBuilder: surface,
          loadTimeout: timeout,
        ),
      ),
    ),
  );

  testWidgets('empty geometry has explanation without creating native map', (
    tester,
  ) async {
    await tester.pumpWidget(host(data(empty: true)));
    expect(find.byKey(const ValueKey('route-map-empty')), findsOneWidget);
    expect(ready, isEmpty);
    expect(find.text('OpenFreeMap'), findsOneWidget);
  });

  testWidgets(
    'loading resolves and all transport styles and numbered points remain visible',
    (tester) async {
      await tester.pumpWidget(host(data()));
      expect(find.byKey(const ValueKey('route-map-loading')), findsOneWidget);
      ready.last();
      await tester.pump();
      expect(find.byKey(const ValueKey('route-map-loading')), findsNothing);
      for (final mode in RouteTransportStyle.modes.values) {
        expect(find.text(mode.name), findsOneWidget);
      }
      expect(find.text('1. Berlin'), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(
        RouteTransportStyle.forCode('future-mode'),
        same(RouteTransportStyle.modes['other']),
      );
      expect(
        RouteTransportStyle.modes.values.map((s) => s.hex).toSet(),
        hasLength(8),
      );
    },
  );

  testWidgets('failure retries and ignores callbacks from the old attempt', (
    tester,
  ) async {
    await tester.pumpWidget(host(data()));
    final oldReady = ready.last;
    errors.last();
    await tester.pump();
    expect(find.byKey(const ValueKey('route-map-error')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('route-map-retry')));
    await tester.pump();
    oldReady();
    await tester.pump();
    expect(find.byKey(const ValueKey('route-map-loading')), findsOneWidget);
    ready.last();
    await tester.pump();
    expect(find.byKey(const ValueKey('route-map-loading')), findsNothing);
    errors.last();
    await tester.pump();
    expect(find.byKey(const ValueKey('route-map-error')), findsOneWidget);
  });

  testWidgets(
    'timeout, replacement data and disposal cancel stale loading callbacks',
    (tester) async {
      await tester.pumpWidget(
        host(data(), timeout: const Duration(seconds: 1)),
      );
      final oldReady = ready.last;
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.byKey(const ValueKey('route-map-error')), findsOneWidget);
      await tester.pumpWidget(host(data()));
      oldReady();
      await tester.pump();
      expect(find.byKey(const ValueKey('route-map-loading')), findsOneWidget);
      final callback = ready.last;
      await tester.pumpWidget(const SizedBox());
      callback();
      await tester.pump(const Duration(seconds: 40));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('legend and errors wrap on a narrow screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(host(data()));
    ready.last();
    await tester.pump();
    expect(tester.takeException(), isNull);
    errors.last();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
