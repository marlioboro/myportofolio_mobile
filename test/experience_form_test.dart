import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myportofolio_mobile/screens/experience_form.dart';

import 'helpers.dart';

const formTitle = 'Add Experience Form';
const menuGreeting = 'Selamat datang di MyPortfolio Mobile!';

/// Urutan TextFormField di form: judul, deskripsi, thumbnail.
Finder field(int index) => find.byType(TextFormField).at(index);

/// Mencari teks hanya di dalam dialog, supaya isi TextFormField di belakang
/// dialog tidak ikut terhitung. Text.rich ikut dicocokkan lewat TextSpan-nya.
Finder inDialog(String text) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.textContaining(text),
);

Future<void> tapSave(WidgetTester tester) async {
  final save = find.text('Simpan');
  await tester.ensureVisible(save);
  await tester.tap(save);
  await tester.pumpAndSettle();
}

/// Form yang dibuka langsung dalam keadaan sudah login.
Future<void> pumpLoggedInForm(
  WidgetTester tester,
  MockClientHandler handler,
) async {
  await tester.pumpWidget(
    wrapPage(
      const ExperienceFormPage(),
      api: fakeApi(handler),
      token: 'abc123',
    ),
  );
}

Future<void> fillValidForm(WidgetTester tester) async {
  await tester.enterText(field(0), '<b>RISTEK Fasilkom UI</b>');
  await tester.enterText(field(1), 'Game Development SIG.');
  await tester.enterText(field(2), 'https://ristek.cs.ui.ac.id/logo.png');
}

void main() {
  group('Navigasi dan login', () {
    testWidgets('Kartu Tambah Experience meminta login, lalu membuka form', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        buildTestApp(withLogin((_) async => http.Response('[]', 200))),
      );
      await tester.ensureVisible(find.text('Tambah Experience'));
      await tester.tap(find.text('Tambah Experience'));
      await tester.pumpAndSettle();
      expect(find.text('Username'), findsWidgets);
      expect(find.text(formTitle), findsNothing);

      await loginThroughScreen(tester);
      expect(find.text(formTitle), findsOneWidget);

      // Form punya drawer, jadi AppBar menampilkan ikon menu, bukan tombol
      // back. Ini mensimulasikan tombol Back bawaan perangkat/browser.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(menuGreeting), findsOneWidget);
    });

    testWidgets('Drawer: Experiences publik, Add Experience minta login', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        buildTestApp(
          withLogin((_) async => http.Response('[$sampleExperienceJson]', 200)),
        ),
      );

      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experiences'));
      await tester.pumpAndSettle();
      expect(find.text('RISTEK Fasilkom UI'), findsOneWidget);

      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Experience'));
      await tester.pumpAndSettle();
      await loginThroughScreen(tester);
      expect(find.text(formTitle), findsOneWidget);

      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.text('Logout'), findsOneWidget);
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text(menuGreeting), findsOneWidget);
    });
  });

  group('Validasi lokal', () {
    testWidgets('Isian kosong, spasi, atau tag saja ditolak tanpa request', (
      WidgetTester tester,
    ) async {
      var requests = 0;
      await pumpLoggedInForm(tester, (_) async {
        requests++;
        return http.Response(sampleExperienceJson, 201);
      });

      await tapSave(tester);
      expect(find.text('Judul experience tidak boleh kosong!'), findsOneWidget);
      expect(
        find.text('Deskripsi experience tidak boleh kosong!'),
        findsOneWidget,
      );

      await tester.enterText(field(0), '   ');
      await tester.enterText(field(1), '<p></p>');
      await tapSave(tester);
      expect(find.text('Judul experience tidak boleh kosong!'), findsOneWidget);
      expect(requests, 0);
    });

    testWidgets('URL thumbnail dan tanggal selesai ikut divalidasi', (
      WidgetTester tester,
    ) async {
      var requests = 0;
      await pumpLoggedInForm(tester, (_) async {
        requests++;
        return http.Response(sampleExperienceJson, 201);
      });
      await tester.enterText(field(0), 'RISTEK Fasilkom UI');
      await tester.enterText(field(1), 'Game Development SIG.');
      await tester.enterText(field(2), 'bukan-url');

      // Matikan "Masih berlangsung" tanpa memilih tanggal selesai.
      await tester.ensureVisible(find.text('Masih berlangsung'));
      await tester.tap(find.text('Masih berlangsung'));
      await tester.pumpAndSettle();

      await tapSave(tester);
      expect(
        find.text('Masukkan URL valid yang diawali http:// atau https://'),
        findsOneWidget,
      );
      expect(
        find.text('Pilih tanggal selesai, atau aktifkan "Masih berlangsung".'),
        findsOneWidget,
      );
      expect(requests, 0);
    });
  });

  group('POST ke API', () {
    testWidgets('Isian valid dikirim dengan token lalu ringkasan muncul', (
      WidgetTester tester,
    ) async {
      http.Request? sent;
      await pumpLoggedInForm(tester, (request) async {
        sent = request;
        return http.Response(sampleExperienceJson, 201);
      });
      await fillValidForm(tester);
      await tapSave(tester);

      expect(sent!.method, 'POST');
      expect(sent!.url.path, '/api/v1/experiences/');
      expect(sent!.headers['Authorization'], 'Token abc123');
      final body = jsonDecode(sent!.body) as Map<String, dynamic>;
      expect(body['title'], 'RISTEK Fasilkom UI');
      expect(body['category'], 'full-time');
      expect(body.containsKey('ended_at'), isTrue);
      expect(body['ended_at'], isNull);
      // Field yang ditetapkan server tidak ikut dikirim.
      for (final key in ['id', 'started_at', 'star_count', 'is_ongoing']) {
        expect(body.containsKey(key), isFalse, reason: key);
      }

      expect(find.text('Experience berhasil disimpan!'), findsOneWidget);
      expect(inDialog('Organization'), findsOneWidget);
      expect(inDialog('Sedang berlangsung'), findsOneWidget);

      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(formTitle), findsOneWidget);
      // Form dikosongkan lagi untuk entri berikutnya.
      expect(find.text('<b>RISTEK Fasilkom UI</b>'), findsNothing);
    });

    testWidgets('Status 401 menghapus sesi lalu meminta login ulang', (
      WidgetTester tester,
    ) async {
      await pumpLoggedInForm(
        tester,
        (_) async => http.Response('{"detail": "Invalid token."}', 401),
      );
      await fillValidForm(tester);
      await tapSave(tester);

      expect(
        find.text('Sesi login habis. Silakan login lagi.'),
        findsOneWidget,
      );
      expect(find.text('Username'), findsWidgets);
    });

    testWidgets('Status 400 menampilkan pesan validasi dari server', (
      WidgetTester tester,
    ) async {
      await pumpLoggedInForm(
        tester,
        (_) async =>
            http.Response('{"thumbnail": ["Enter a valid URL."]}', 400),
      );
      await fillValidForm(tester);
      await tapSave(tester);

      expect(find.text('thumbnail: Enter a valid URL.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
