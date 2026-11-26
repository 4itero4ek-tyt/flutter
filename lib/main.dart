import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import 'api_ninjas.dart';

final getIt = GetIt.instance;

void configureDependencies() {
  if (getIt.isRegistered<QuoteService>()) return;

  final apiKeyProvider = ApiKeyProvider();
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.api-ninjas.com/v1',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  )..interceptors.add(ApiKeyInterceptor(apiKeyProvider));

  if (kDebugMode) {
    dio.interceptors.add(
      PrettyDioLogger(
        requestHeader: false,
        responseHeader: false,
        requestBody: false,
      ),
    );
  }

  getIt
    ..registerSingleton<ApiKeyProvider>(apiKeyProvider)
    ..registerSingleton<Dio>(dio)
    ..registerSingleton<QuoteService>(QuoteService(dio));
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  configureDependencies();
  runApp(const QuoteExplorerApp());
}

class QuoteExplorerApp extends StatelessWidget {
  const QuoteExplorerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Цитаты',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5846A8)),
        useMaterial3: true,
      ),
      home: const QuotesPage(),
    );
  }
}

class QuotesPage extends StatefulWidget {
  const QuotesPage({super.key});

  @override
  State<QuotesPage> createState() => _QuotesPageState();
}

class _QuotesPageState extends State<QuotesPage> {
  final _apiKeyProvider = getIt<ApiKeyProvider>();
  final _quoteService = getIt<QuoteService>();
  final _favorites = <Quote>[];

  Quote? _quote;
  String? _error;
  bool _loading = false;
  int _page = 0;

  Future<void> _loadQuote() async {
    if (_apiKeyProvider.apiKey.isEmpty) {
      await _showApiKeyDialog();
      if (_apiKeyProvider.apiKey.isEmpty) return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final quote = await _quoteService.fetchQuote();
      if (!mounted) return;
      setState(() => _quote = quote);
    } on DioException catch (error) {
      if (!mounted) return;
      final status = error.response?.statusCode;
      setState(() {
        _error = switch (status) {
          401 || 403 => 'Проверьте API-ключ: сервис его не принял.',
          429 => 'Превышен лимит запросов. Попробуйте позже.',
          _ => 'Не удалось загрузить цитату. Проверьте интернет и повторите.',
        };
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Что-то пошло не так. Попробуйте ещё раз.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showApiKeyDialog() async {
    final controller = TextEditingController(text: _apiKeyProvider.apiKey);
    final key = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('API-ключ'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Ключ API Ninjas',
            hintText: 'Введите ваш API-ключ',
          ),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (key != null && key.trim().isNotEmpty) {
      _apiKeyProvider.setApiKey(key);
    }
  }

  void _toggleFavorite(Quote quote) {
    setState(() {
      if (_favorites.contains(quote)) {
        _favorites.remove(quote);
      } else {
        _favorites.add(quote);
      }
    });
  }

  Future<void> _copyQuote(Quote quote) async {
    await Clipboard.setData(
      ClipboardData(text: '«${quote.text}» — ${quote.author}'),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Цитата скопирована')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Цитаты'),
        actions: [
          IconButton(
            tooltip: 'Настроить API-ключ',
            onPressed: () async {
              await _showApiKeyDialog();
              if (_apiKeyProvider.apiKey.isNotEmpty) _loadQuote();
            },
            icon: const Icon(Icons.key),
          ),
        ],
      ),
      body: SafeArea(child: _page == 0 ? _buildDiscover() : _buildFavorites()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _page,
        onDestinationSelected: (index) => setState(() => _page = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Открыть',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_outline),
            selectedIcon: Icon(Icons.favorite),
            label: 'Избранное',
          ),
        ],
      ),
    );
  }

  Widget _buildDiscover() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Новая мысль — новый взгляд',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Получайте случайные цитаты, сохраняйте избранное и копируйте понравившиеся.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 24),
        if (_apiKeyProvider.apiKey.isEmpty)
          _buildMessageCard(
            icon: Icons.vpn_key_outlined,
            message: 'Добавьте API-ключ API Ninjas, чтобы получать цитаты.',
            action: OutlinedButton.icon(
              onPressed: () async {
                await _showApiKeyDialog();
                if (_apiKeyProvider.apiKey.isNotEmpty) _loadQuote();
              },
              icon: const Icon(Icons.key),
              label: const Text('Ввести ключ'),
            ),
          )
        else if (_loading)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          _buildMessageCard(
            icon: Icons.cloud_off_outlined,
            message: _error!,
            action: FilledButton.icon(
              onPressed: _loadQuote,
              icon: const Icon(Icons.refresh),
              label: const Text('Повторить'),
            ),
          )
        else if (_quote == null)
          _buildMessageCard(
            icon: Icons.format_quote,
            message: 'Загрузите случайную цитату.',
            action: FilledButton.icon(
              onPressed: _loadQuote,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Получить цитату'),
            ),
          )
        else
          _buildQuoteCard(_quote!),
      ],
    );
  }

  Widget _buildQuoteCard(Quote quote) {
    final isFavorite = _favorites.contains(quote);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.format_quote, size: 36),
            const SizedBox(height: 12),
            Text(
              quote.text,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(height: 1.4, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 20),
            Text(
              '— ${quote.author}',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (quote.category.isNotEmpty) ...[
              const SizedBox(height: 12),
              Chip(label: Text(quote.category)),
            ],
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _toggleFavorite(quote),
                  icon: Icon(
                    isFavorite ? Icons.favorite : Icons.favorite_border,
                  ),
                  label: Text(isFavorite ? 'В избранном' : 'В избранное'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _copyQuote(quote),
                  icon: const Icon(Icons.copy),
                  label: const Text('Копировать'),
                ),
                FilledButton.tonalIcon(
                  onPressed: _loadQuote,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Ещё'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFavorites() {
    if (_favorites.isEmpty) {
      return _buildMessageCard(
        icon: Icons.favorite_border,
        message: 'Здесь появятся цитаты, которые вы сохраните.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _favorites.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final quote = _favorites[index];
        return Card(
          child: ListTile(
            title: Text('“${quote.text}”'),
            subtitle: Text('— ${quote.author}'),
            trailing: IconButton(
              tooltip: 'Удалить из избранного',
              onPressed: () => _toggleFavorite(quote),
              icon: const Icon(Icons.delete_outline),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMessageCard({
    required IconData icon,
    required String message,
    Widget? action,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 40),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 16), action],
          ],
        ),
      ),
    );
  }
}
