import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quote_explorer/api_ninjas.dart';

void main() {
  test('adds the API key to request headers', () async {
    final receivedHeader = Completer<String?>();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final subscription = server.listen((request) async {
      receivedHeader.complete(request.headers.value('X-Api-Key'));
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': true}));
      await request.response.close();
    });

    final provider = ApiKeyProvider()..setApiKey('test-key');
    final dio = Dio(
      BaseOptions(baseUrl: 'http://${server.address.address}:${server.port}'),
    )..interceptors.add(ApiKeyInterceptor(provider));

    try {
      await dio.get<void>('/');
      expect(await receivedHeader.future, 'test-key');
    } finally {
      await subscription.cancel();
      await server.close(force: true);
    }
  });
}
