import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/features/home/data/trip_repository.dart';
import 'package:firefly_mobile/features/home/data/trip_draft.dart';
import 'package:firefly_mobile/features/home/data/trip_route.dart';
import 'package:firefly_mobile/features/home/presentation/trip_stages_controller.dart';
import 'package:firefly_mobile/features/home/presentation/trip_stages_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/trip_stages_test_data.dart';

const lesnicaA = PlaceSuggestion(
  name: 'Leśnica',
  formatted: 'Leśnica, Wrocław, dolnośląskie, Polska',
  latitude: 51.15,
  longitude: 16.87,
  countryCode: 'PL',
  countryName: 'Polska',
  externalPlaceId: 'osm-a',
);
const wroclaw = PlaceSuggestion(
  name: 'Wrocław',
  formatted: 'Wrocław, dolnośląskie, Polska',
  latitude: 51.1079,
  longitude: 17.0385,
  countryCode: 'PL',
  countryName: 'Polska',
  externalPlaceId: 'osm-wroclaw',
);
const lesnicaB = PlaceSuggestion(
  name: 'Leśnica',
  formatted: 'Leśnica, powiat strzelecki, opolskie, Polska',
  latitude: 50.43,
  longitude: 18.19,
  countryCode: 'PL',
  countryName: 'Polska',
  externalPlaceId: 'osm-b',
);
const lesnicaC = PlaceSuggestion(
  name: 'Leśnica',
  formatted: 'Leśnica, powiat tatrzański, małopolskie, Polska',
  latitude: 49.40,
  longitude: 20.05,
  countryCode: 'PL',
  countryName: 'Polska',
);

String suggestionJson(List<PlaceSuggestion> places) => jsonEncode({
  'attribution': 'Powered by Geoapify',
  'places': [
    for (final place in places)
      (jsonDecode(placesJson(place))['places'] as List).single,
  ],
});

void main() {
  late Dio dio;
  late TripRepository repository;
  late TripStagesController controller;
  late AuthTestBackend backend;
  var results = <PlaceSuggestion>[];

  setUp(() {
    results = [lesnicaA, lesnicaB, lesnicaC, lesnicaA];
    dio = Dio(BaseOptions(baseUrl: 'https://firefly.test/api/'));
    repository = TripRepository(dio: dio);
    dio.httpClientAdapter = backend = AuthTestBackend(
      (request) async => AuthTestBackend.json(
        request.path == 'trips/transport-modes'
            ? transportJson()
            : request.path == 'trips/route-preview'
            ? previewJson()
            : request.path == 'trips'
            ? '{}'
            : suggestionJson(results),
        request.path == 'trips' ? 201 : 200,
      ),
    );
    controller = TripStagesController(
      repository,
      initialStops: [
        const TripStopDraft(localId: 0, place: wroclaw),
        const TripStopDraft(localId: 1),
      ],
    );
  });
  tearDown(() {
    controller.dispose();
    dio.close(force: true);
  });

  Finder field(int id) => find.byKey(ValueKey('stage-place-$id'));
  Finder suggestion(String formatted) =>
      find.widgetWithText(TextButton, formatted);

  Future<void> start(WidgetTester tester) async {
    await tester.runAsync(() => controller.loadModes());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: TripStagesEditor(controller: controller, locked: false),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query, {int id = 1}) async {
    await Scrollable.ensureVisible(tester.element(field(id)));
    await tester.pumpAndSettle();
    await tester.enterText(field(id), query);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
  }

  Future<void> tapSuggestion(
    WidgetTester tester,
    String formatted, {
    int occurrence = 0,
  }) async {
    final target = suggestion(formatted).at(occurrence);
    await Scrollable.ensureVisible(tester.element(target));
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('all eight backend transport codes have the intended icons', (
    tester,
  ) async {
    final codes = [
      'car',
      'walk',
      'bike',
      'bus',
      'train',
      'plane',
      'ferry',
      'other',
    ];
    final modes = [
      for (var i = 0; i < codes.length; i++)
        {
          'id': '00000000-0000-4000-8000-00000000000${i + 1}',
          'code': codes[i],
          'name': codes[i],
        },
    ];
    dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json(jsonEncode(modes)),
    );
    await start(tester);
    for (final (code, icon) in [
      ('walk', Icons.directions_walk_outlined),
      ('bike', Icons.directions_bike_outlined),
      ('bus', Icons.directions_bus_outlined),
      ('ferry', Icons.directions_boat_outlined),
    ]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('stage-mode-1-$code')),
          matching: find.byIcon(icon),
        ),
        findsOneWidget,
      );
    }
    for (final code in codes) {
      expect(find.byKey(ValueKey('stage-mode-1-$code')), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'same-name places and repeated results have unique keys and remain selectable',
    (tester) async {
      await start(tester);
      await search(tester, 'legnica');
      expect(tester.takeException(), isNull);
      expect(suggestion(lesnicaA.formatted), findsNWidgets(2));
      expect(suggestion(lesnicaB.formatted), findsOneWidget);
      expect(suggestion(lesnicaC.formatted), findsOneWidget);
      final buttons = [
        for (final place in [lesnicaA, lesnicaB, lesnicaC])
          ...tester.widgetList<TextButton>(suggestion(place.formatted)),
      ];
      expect(buttons.map((b) => b.key).toSet(), hasLength(4));
      await tapSuggestion(tester, lesnicaB.formatted);
      expect(controller.stops.last.place!.externalPlaceId, 'osm-b');
      expect(controller.stops.last.place!.latitude, lesnicaB.latitude);
      await search(tester, 'legnica');
      await tapSuggestion(tester, lesnicaA.formatted, occurrence: 1);
      expect(controller.stops.last.place!.externalPlaceId, 'osm-a');
      await search(tester, 'legnica');
      await tapSuggestion(tester, lesnicaC.formatted);
      expect(controller.stops.last.place!.externalPlaceId, isNull);
      expect(controller.stops.last.place!.longitude, lesnicaC.longitude);
    },
  );

  testWidgets(
    'suggestion identities survive provider reordering and include coordinates',
    (tester) async {
      results = [lesnicaA, lesnicaB, lesnicaC];
      await start(tester);
      await search(tester, 'lesnica');
      final before = {
        for (final place in results)
          place.formatted: tester
              .widget<TextButton>(suggestion(place.formatted))
              .key,
      };
      results = [lesnicaC, lesnicaA, lesnicaB];
      await search(tester, 'lesnica ');
      for (final place in results) {
        expect(
          tester.widget<TextButton>(suggestion(place.formatted)).key,
          before[place.formatted],
        );
      }
      results = [
        lesnicaA,
        PlaceSuggestion(
          name: lesnicaA.name,
          formatted: lesnicaA.formatted,
          latitude: 51.16,
          longitude: lesnicaA.longitude,
          countryCode: 'PL',
          countryName: 'Polska',
          externalPlaceId: 'osm-a',
        ),
      ];
      await search(tester, 'lesnica  ');
      final keys = tester
          .widgetList<TextButton>(suggestion(lesnicaA.formatted))
          .map((w) => w.key)
          .toSet();
      expect(keys, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'fast input discards old responses and disposing a pending field is safe',
    (tester) async {
      final old = Completer<ResponseBody>();
      dio.httpClientAdapter = backend = AuthTestBackend(
        (request) => request.path == 'trips/transport-modes'
            ? Future.value(AuthTestBackend.json(transportJson()))
            : request.queryParameters['query'] == 'leg'
            ? old.future
            : Future.value(AuthTestBackend.json(suggestionJson([lesnicaB]))),
      );
      await start(tester);
      await tester.enterText(field(1), 'leg');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      await tester.enterText(field(1), 'legnica');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      old.complete(AuthTestBackend.json(suggestionJson([lesnicaA])));
      await tester.pumpAndSettle();
      expect(suggestion(lesnicaA.formatted), findsNothing);
      expect(suggestion(lesnicaB.formatted), findsOneWidget);
      await tester.enterText(field(1), 'pending');
      controller.remove(1);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        backend.requests.where((r) => r.queryParameters['query'] == 'pending'),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'focused pending search follows its point when reordered and cancels on removal',
    (tester) async {
      final pending = Completer<ResponseBody>();
      dio.httpClientAdapter = AuthTestBackend(
        (request) => request.path == 'trips/transport-modes'
            ? Future.value(AuthTestBackend.json(transportJson()))
            : pending.future,
      );
      await start(tester);
      await tester.enterText(field(1), 'legnica');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      final textController = tester.widget<TextField>(field(1)).controller;
      final focusNode = tester.widget<TextField>(field(1)).focusNode;
      controller.move(1, 0);
      await tester.pump();
      expect(
        tester.widget<TextField>(field(1)).controller,
        same(textController),
      );
      expect(tester.widget<TextField>(field(1)).focusNode, same(focusNode));
      expect(
        tester.widget<TextField>(field(1)).decoration!.labelText,
        'Punkt 1',
      );
      controller.remove(0);
      await tester.pump();
      pending.complete(AuthTestBackend.json(suggestionJson([lesnicaA])));
      await tester.pumpAndSettle();
      expect(field(1), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'long full locations fit with keyboard and selected duplicate supports preview and save',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester);
      await search(tester, 'legnica');
      await tapSuggestion(tester, lesnicaB.formatted);
      controller.setTransport(1, carMode);
      final calculated = controller.calculate();
      await tester.pumpAndSettle();
      await calculated;
      expect(controller.preview!.distanceMeters, 680000);
      await tester.runAsync(
        () => repository.create(
          TripDraft(
            title: 'Regression',
            startDate: DateTime(2026, 12, 18),
            endDate: DateTime(2026, 12, 18),
            stops: controller.stops,
          ),
        ),
      );
      final body = backend.requests.last.data as Map;
      expect(body['stops'][1]['latitude'], lesnicaB.latitude);
      expect(body['stops'][1]['locationName'], lesnicaB.formatted);
      expect(tester.takeException(), isNull);
    },
  );
}
