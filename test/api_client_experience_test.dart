import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/services/api_client.dart';

import 'helpers.dart';

void main() {
  group('ApiClient experience', () {
    test('getExperiences membaca JSON dan mengirim filter title', () async {
      Uri? requested;
      final api = fakeApi((request) async {
        requested = request.url;
        return http.Response('[$sampleExperienceJson]', 200);
      });

      final experiences = await api.getExperiences(title: ' ristek ');

      expect(requested!.queryParameters['title'], 'ristek');
      expect(experiences.single.title, 'RISTEK Fasilkom UI');
      expect(experiences.single.categoryDisplay, 'Organization');
      expect(experiences.single.startedAt, DateTime.utc(2026, 9, 1, 3));
      expect(experiences.single.endedAt, isNull);
      expect(experiences.single.starCount, 3);
    });

    test(
      'createExperience mengirim token dan hanya field yang bisa ditulis',
      () async {
        http.Request? sent;
        final api = fakeApi((request) async {
          sent = request;
          return http.Response(sampleExperienceJson, 201);
        });

        await api.createExperience(
          Experience(
            title: 'Asdos PBP',
            description: 'Membantu lab.',
            category: 'part-time',
            endedAt: DateTime.utc(2026, 12, 9),
          ),
          token: 'abc123',
        );

        expect(sent!.headers['Authorization'], 'Token abc123');
        final body = jsonDecode(sent!.body) as Map<String, dynamic>;
        expect(body, {
          'title': 'Asdos PBP',
          'description': 'Membantu lab.',
          'category': 'part-time',
          'thumbnail': '',
          'ended_at': '2026-12-09T00:00:00.000Z',
        });
      },
    );

    test('deleteExperience memanggil DELETE ke URL detail', () async {
      http.Request? sent;
      final api = fakeApi((request) async {
        sent = request;
        return http.Response('', 204);
      });

      await api.deleteExperience('e1', token: 'abc123');

      expect(sent!.method, 'DELETE');
      expect(sent!.url.path, '/api/v1/experiences/e1/');
    });
  });

  group('ApiException.userMessage', () {
    test('merangkum error validasi DRF', () {
      const error = ApiException(400, '{"title": ["This field is required."]}');
      expect(error.userMessage, 'title: This field is required.');
    });

    test('tidak menampilkan halaman HTML mentah dari server', () {
      const error = ApiException(500, '<html>Traceback ...</html>');
      expect(error.userMessage, 'Terjadi kesalahan di server (500).');
      expect(error.userMessage, isNot(contains('<html>')));
    });

    test('membedakan 401 dan 403', () {
      expect(const ApiException(401, '').userMessage, contains('login'));
      expect(const ApiException(403, '').userMessage, contains('izin'));
    });
  });
}
