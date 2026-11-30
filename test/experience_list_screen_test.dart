import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:myportofolio_mobile/screens/experience_list_screen.dart';

import 'helpers.dart';

void main() {
  testWidgets('Kartu Lihat Experience membuka daftar dari API', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildTestApp((_) async => http.Response('[$sampleExperienceJson]', 200)),
    );
    await tester.ensureVisible(find.text('Lihat Experience'));
    await tester.tap(find.text('Lihat Experience'));
    await tester.pumpAndSettle();

    expect(find.text('Experiences'), findsOneWidget);
    expect(find.text('RISTEK Fasilkom UI'), findsOneWidget);
  });

  testWidgets('Detail menampilkan semua field experience', (
    WidgetTester tester,
  ) async {
    final api = fakeApi(
      (_) async => http.Response('[$sampleExperienceJson]', 200),
    );
    await tester.pumpWidget(wrapPage(const ExperienceListScreen(), api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('RISTEK Fasilkom UI'));
    await tester.pumpAndSettle();
    expect(find.text('Detail Experience'), findsOneWidget);
    expect(find.text('Organization'), findsOneWidget);
    expect(find.text('Sedang berlangsung'), findsOneWidget);
    expect(find.text('Game Development SIG.'), findsOneWidget);
    expect(find.text('3 (andi, budi, citra)'), findsOneWidget);
  });

  testWidgets('Daftar kosong dan error menampilkan state yang sesuai', (
    WidgetTester tester,
  ) async {
    var fail = true;
    final api = fakeApi(
      (_) async =>
          fail ? http.Response('error', 500) : http.Response('[]', 200),
    );
    await tester.pumpWidget(wrapPage(const ExperienceListScreen(), api: api));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada experience.'), findsOneWidget);
  });

  testWidgets('Pencarian memakai debounce dan parameter title', (
    WidgetTester tester,
  ) async {
    final queries = <String?>[];
    final api = fakeApi((request) async {
      queries.add(request.url.queryParameters['title']);
      return http.Response('[]', 200);
    });
    await tester.pumpWidget(wrapPage(const ExperienceListScreen(), api: api));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ris');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'ristek');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    // Satu request awal tanpa filter, lalu satu request setelah berhenti mengetik.
    expect(queries, [null, 'ristek']);
  });

  testWidgets('Tombol Tambah tanpa login membuka halaman Login', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      wrapPage(const ExperienceListScreen(), api: fakeApi()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(find.text('Username'), findsWidgets);
  });

  testWidgets('Hapus dari detail mengirim DELETE lalu daftar disegarkan', (
    WidgetTester tester,
  ) async {
    var deleted = false;
    http.Request? deleteRequest;
    final api = fakeApi((request) async {
      if (request.method == 'DELETE') {
        deleted = true;
        deleteRequest = request;
        return http.Response('', 204);
      }
      return http.Response(deleted ? '[]' : '[$sampleExperienceJson]', 200);
    });
    await tester.pumpWidget(
      wrapPage(const ExperienceListScreen(), api: api, token: 'abc123'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('RISTEK Fasilkom UI'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus experience'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(deleteRequest!.url.path, '/api/v1/experiences/e1/');
    expect(deleteRequest!.headers['Authorization'], 'Token abc123');
    expect(find.text('Belum ada experience.'), findsOneWidget);
  });
}
