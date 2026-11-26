import 'package:dio/dio.dart';

class ApiKeyProvider {
  String _apiKey = 'yL2n0htqwMZFMeMlsEEVBTJcLv5HqeBbAwjjTHGN';

  String get apiKey => _apiKey;

  void setApiKey(String value) {
    _apiKey = value.trim();
  }
}

class ApiKeyInterceptor extends Interceptor {
  ApiKeyInterceptor(this._apiKeyProvider);

  final ApiKeyProvider _apiKeyProvider;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final apiKey = _apiKeyProvider.apiKey;
    if (apiKey.isNotEmpty) {
      options.headers['X-Api-Key'] = apiKey;
    }
    handler.next(options);
  }
}

class Quote {
  const Quote({
    required this.text,
    required this.author,
    required this.category,
  });

  factory Quote.fromJson(Map<String, dynamic> json) {
    return Quote(
      text: json['quote'] as String? ?? '',
      author: json['author'] as String? ?? 'Неизвестный автор',
      category: json['category'] as String? ?? '',
    );
  }

  final String text;
  final String author;
  final String category;

  @override
  bool operator ==(Object other) =>
      other is Quote && other.text == text && other.author == author;

  @override
  int get hashCode => Object.hash(text, author);
}

class QuoteService {
  QuoteService(this._dio);

  final Dio _dio;

  Future<Quote> fetchQuote() async {
    final response = await _dio.get<List<dynamic>>('/quotes');
    final quotes = response.data;
    if (quotes == null ||
        quotes.isEmpty ||
        quotes.first is! Map<String, dynamic>) {
      throw const FormatException('API не вернуло цитату. Попробуйте ещё раз.');
    }
    return Quote.fromJson(quotes.first as Map<String, dynamic>);
  }
}
