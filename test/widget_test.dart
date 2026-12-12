import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lingkungan_sehat/models/weather.dart';
import 'package:lingkungan_sehat/screens/home.dart';
import 'package:lingkungan_sehat/screens/information.dart';
import 'package:lingkungan_sehat/services/environment.dart';
import 'package:lingkungan_sehat/services/pwa_install.dart';
import 'package:lingkungan_sehat/widgets/install_banner.dart';

void main() {
  const environment = EnvData(
    location: 'Ciledug 1',
    localTime: '14:40',
    weather: Weather(
      ispu: 108,
      aqi: 134,
      uv: 6.1,
      temp: 32.9,
      humidity: 68,
      condition: 'Light rain',
      conditionCode: 1183,
    ),
    status: EnvironmentStatus.success,
  );

  Future<void> pumpHome(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          environmentLoader: ({String? query}) async => environment,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders environment overview', (WidgetTester tester) async {
    await pumpHome(tester);

    expect(find.text('LingkunganSehat'), findsOneWidget);
    expect(find.text('Ciledug 1'), findsOneWidget);
    expect(find.text('Kondisi Lingkungan Saat Ini'), findsOneWidget);
    expect(find.text('Saran untuk Anda'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.byKey(const Key('recommendations-list')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('recommendations-list')),
        matching: find.byIcon(Icons.chevron_right),
      ),
      findsNothing,
    );
  });

  testWidgets(
    'submits a manual location without a controller lifecycle error',
    (WidgetTester tester) async {
      final queries = <String?>[];
      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            environmentLoader: ({String? query}) async {
              queries.add(query);
              return environment;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ciledug 1'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '  Bandung  ');
      await tester.tap(find.widgetWithText(FilledButton, 'Cari'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(queries, contains('Bandung'));
    },
  );

  testWidgets('smoky haze with complete core readings is not incomplete', (
    WidgetTester tester,
  ) async {
    const smokyHazeEnvironment = EnvData(
      location: 'Karetsemanggi',
      localTime: '22:16',
      weather: Weather(
        ispu: 156,
        aqi: 205,
        uv: 0,
        temp: 28.6,
        humidity: 66,
        condition: 'Smoky haze',
        conditionCode: 1036,
      ),
      status: EnvironmentStatus.success,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          environmentLoader: ({String? query}) async => smokyHazeEnvironment,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tinggi'), findsOneWidget);
    expect(find.text('Data belum lengkap'), findsNothing);
    expect(find.text('Hati-hati'), findsOneWidget);
  });

  for (final size in <Size>[
    const Size(320, 700),
    const Size(375, 667),
    const Size(390, 844),
    const Size(407, 904),
    const Size(768, 900),
    const Size(1024, 768),
    const Size(1440, 900),
  ]) {
    testWidgets('server config failure fits at ${size.width}x${size.height}', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            environmentLoader: ({String? query}) async => const EnvData(
              location: 'Bandung',
              weather: Weather.emptyWeather,
              status: EnvironmentStatus.serverMisconfigured,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Bandung'), findsOneWidget);
      expect(find.text('Layanan belum dikonfigurasi'), findsOneWidget);
      expect(
        find.textContaining('Konfigurasi layanan bermasalah'),
        findsOneWidget,
      );
      expect(find.text('Lokasi otomatis gagal.'), findsNothing);
      expect(find.text('Coba lagi'), findsNothing);
      expect(find.text('Belum diketahui'), findsNothing);
    });
  }

  testWidgets('failed refresh keeps data and reuses active query', (
    WidgetTester tester,
  ) async {
    final key = GlobalKey<HomeScreenState>();
    final queries = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          key: key,
          environmentLoader: ({String? query}) async {
            queries.add(query);
            if (query == null) return environment;
            return EnvData(
              location: query,
              weather: Weather.emptyWeather,
              status: EnvironmentStatus.networkError,
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await key.currentState!.initializeEnvironment(query: 'Bandung');
    await tester.pumpAndSettle();

    expect(find.text('Ciledug 1'), findsOneWidget);
    expect(find.textContaining('Koneksi gagal'), findsOneWidget);

    await key.currentState!.initializeEnvironment();
    await tester.pumpAndSettle();

    expect(queries.sublist(queries.length - 2), ['Bandung', 'Bandung']);
    expect(find.text('Ciledug 1'), findsOneWidget);
  });

  testWidgets('unexpected loader exception becomes failure state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          environmentLoader: ({String? query}) async {
            throw StateError('unexpected');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Data lingkungan tidak tersedia'), findsOneWidget);
    expect(find.textContaining('Koneksi gagal'), findsOneWidget);
  });

  for (final size in <Size>[
    const Size(320, 700),
    const Size(375, 667),
    const Size(390, 844),
    const Size(407, 904),
    const Size(768, 900),
    const Size(1024, 768),
    const Size(1440, 900),
  ]) {
    testWidgets('renders dashboard at ${size.width}x${size.height}', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await pumpHome(tester);

      expect(tester.takeException(), isNull);
      expect(
        find.text('Kondisi Lingkungan Saat Ini'),
        size.width < 600 ? findsNothing : findsOneWidget,
      );
      if (size.width < 600) {
        expect(find.text('Risiko'), findsOneWidget);
      }
      expect(find.text('Saran untuk Anda'), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  }

  for (final size in <Size>[const Size(320, 700), const Size(1024, 768)]) {
    testWidgets('whole page scrolls at ${size.width}x${size.height}', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await pumpHome(tester);

      final pageScrollable = find.ancestor(
        of: find.byKey(const Key('recommendations-list')),
        matching: find.byType(Scrollable),
      );
      expect(pageScrollable, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('recommendations-list')),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );
      final scrollable = tester.state<ScrollableState>(pageScrollable);
      expect(scrollable.position.maxScrollExtent, greaterThan(0));

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();

      expect(scrollable.position.pixels, greaterThan(0));
    });
  }

  testWidgets('metric dialogs show ranges and highlight current category', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(407, 904));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await pumpHome(tester);

    await tester.tap(find.text('ISPU'));
    await tester.pumpAndSettle();
    expect(find.text('Kualitas udara (ISPU)'), findsOneWidget);
    expect(find.text('101-200'), findsOneWidget);
    expect(find.text('Tidak sehat · risiko Tinggi'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Tidak sehat · risiko Tinggi')).dy,
      greaterThan(tester.getTopLeft(find.text('108 ISPU · AQI US EPA 134')).dy),
    );
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('UV'));
    await tester.pumpAndSettle();
    expect(find.text('Indeks UV'), findsOneWidget);
    expect(find.text('6-7'), findsOneWidget);
    expect(find.text('Tinggi'), findsWidgets);
    expect(find.text('Tinggi · risiko Sedang'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('WHO: Indeks UV'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Sumber'), findsOneWidget);
    expect(find.text('WHO: Indeks UV'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Suhu'));
    await tester.pumpAndSettle();
    expect(find.text('Suhu & indeks panas'), findsOneWidget);
    expect(find.textContaining('terasa'), findsWidgets);
    expect(find.text('39,4–51,7°C'), findsOneWidget);
    expect(find.text('Bahaya'), findsWidgets);
  });

  testWidgets('fractional UV aligns card and dialog category with risk level', (
    WidgetTester tester,
  ) async {
    const lowDecimalUv = EnvData(
      location: 'Jakarta',
      localTime: '09:00',
      weather: Weather(ispu: 30, uv: 2.5, temp: 25, humidity: 50),
      status: EnvironmentStatus.success,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          key: const ValueKey('uv-low-decimal'),
          environmentLoader: ({String? query}) async => lowDecimalUv,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('UV'));
    await tester.pumpAndSettle();
    expect(find.text('2.5'), findsWidgets);
    expect(find.text('Rendah'), findsWidgets);
    expect(find.text('Sedang'), findsNothing);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    const highModerateDecimalUv = EnvData(
      location: 'Jakarta',
      localTime: '11:30',
      weather: Weather(ispu: 30, uv: 7.5, temp: 25, humidity: 50),
      status: EnvironmentStatus.success,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          key: const ValueKey('uv-moderate-decimal'),
          environmentLoader: ({String? query}) async => highModerateDecimalUv,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('UV'));
    await tester.pumpAndSettle();
    expect(find.text('7.5'), findsWidgets);
    expect(find.text('Tinggi'), findsWidgets);
    expect(find.text('Sangat tinggi'), findsNothing);
  });

  testWidgets('settings opens location search and omits read-only chevrons', (
    WidgetTester tester,
  ) async {
    final queries = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          environmentLoader: ({String? query}) async {
            queries.add(query);
            return environment;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Pengaturan'));
    await tester.pumpAndSettle();

    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);

    await tester.tap(find.text('Lokasi saat ini'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Surabaya');
    await tester.tap(find.widgetWithText(FilledButton, 'Cari'));
    await tester.pumpAndSettle();

    expect(queries, contains('Surabaya'));
  });

  testWidgets('swipe reveals weather and humidity metrics on mobile', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await pumpHome(tester);

    expect(find.text('ISPU'), findsOneWidget);
    expect(find.text('Cuaca'), findsNothing);

    await tester.drag(
      find.byKey(const Key('environment-stats-pager')),
      const Offset(-320, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cuaca'), findsOneWidget);
    expect(find.text('Hujan'), findsOneWidget);
    expect(find.text('Kelembapan'), findsOneWidget);
    expect(find.text('68%'), findsOneWidget);

    await tester.tap(find.text('Kelembapan'));
    await tester.pumpAndSettle();
    expect(find.text('Kelembapan udara'), findsOneWidget);
    expect(find.text('≥18,3°C'), findsOneWidget);
    expect(find.text('Gerah'), findsWidgets);
    expect(find.textContaining('titik embun'), findsWidgets);
  });

  testWidgets('information screen shows disclaimer and sources', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: InformationScreen()));

    await tester.scrollUntilVisible(find.text('Bukan saran medis'), 200);
    expect(find.text('Bukan saran medis'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('BMKG: peringatan dini cuaca resmi'),
      200,
    );
    expect(find.text('Sumber & metode'), findsOneWidget);
    expect(find.text('NOAA/NWS: klasifikasi indeks panas'), findsOneWidget);
    expect(find.text('BMKG: peringatan dini cuaca resmi'), findsOneWidget);
  });

  testWidgets('install banner stays hidden outside the browser', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: InstallBanner())),
    );
    expect(find.byKey(const Key('install-banner')), findsNothing);
  });

  group('install button', () {
    // Outside the browser the install state is a plain ValueNotifier; tests
    // switch it to simulate a browser that allows installing.
    final installState = pwaInstallMode as ValueNotifier<PwaInstallMode>;
    tearDown(() => installState.value = PwaInstallMode.none);

    // Width → header button size: small phones trade 4 px for title room,
    // the rest keep the 44 px touch target.
    const buttonSizes = [
      (Size(320, 700), 40.0),
      (Size(360, 740), 40.0),
      (Size(375, 667), 40.0),
      (Size(390, 844), 44.0),
      (Size(412, 915), 44.0),
    ];
    for (final (size, buttonSize) in buttonSizes) {
      testWidgets('header shows install button without overflow at $size', (
        WidgetTester tester,
      ) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        installState.value = PwaInstallMode.prompt;

        await pumpHome(tester);

        expect(find.byTooltip('Pasang aplikasi'), findsOneWidget);
        expect(find.text('LingkunganSehat'), findsOneWidget);
        for (final tooltip in ['Pasang aplikasi', 'Bagikan', 'Pengaturan']) {
          expect(
            tester.getSize(find.byTooltip(tooltip)),
            Size.square(buttonSize),
          );
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('banner offers install and hides after closing', (
      WidgetTester tester,
    ) async {
      installState.value = PwaInstallMode.prompt;
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: InstallBanner())),
      );

      expect(find.byKey(const Key('install-banner')), findsOneWidget);
      expect(find.text('Pasang'), findsOneWidget);

      await tester.tap(find.byTooltip('Tutup'));
      await tester.pump();
      expect(find.byKey(const Key('install-banner')), findsNothing);
    });

    testWidgets('banner on iPhone shows the steps instead of a button', (
      WidgetTester tester,
    ) async {
      installState.value = PwaInstallMode.iosHint;
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: InstallBanner())),
      );

      expect(find.byKey(const Key('install-banner')), findsOneWidget);
      expect(find.textContaining('Tambah ke Layar Utama'), findsOneWidget);
      expect(find.text('Pasang'), findsNothing);
    });

    testWidgets('header has no install button when not installable', (
      WidgetTester tester,
    ) async {
      await pumpHome(tester);
      expect(find.byTooltip('Pasang aplikasi'), findsNothing);
    });

    testWidgets('on iPhone the install button explains the steps', (
      WidgetTester tester,
    ) async {
      installState.value = PwaInstallMode.iosHint;
      await pumpHome(tester);

      await tester.tap(find.byTooltip('Pasang aplikasi'));
      await tester.pumpAndSettle();

      expect(find.text('Mengerti'), findsOneWidget);
      expect(find.textContaining('Tambah ke Layar Utama'), findsWidgets);
    });
  });
}
