import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:html/parser.dart' as parser;

final dio = Dio(
  BaseOptions(
    baseUrl: 'https://m.clien.net',
    headers: {
      'User-Agent':
          'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1',
    },
  ),
);

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clien Minimal',
      theme: ThemeData(
        brightness: Brightness.dark, // 클리앙 느낌 + 한 손 어두운 모드 선호
        primarySwatch: Colors.blueGrey,
        scaffoldBackgroundColor: Colors.grey[900],
      ),
      home: const ParkScreen(),
    );
  }
}

class ParkScreen extends StatefulWidget {
  const ParkScreen({super.key});

  @override
  State<ParkScreen> createState() => _ParkScreenState();
}

class _ParkScreenState extends State<ParkScreen> {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://m.clien.net',
      headers: {
        'User-Agent':
            'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1',
      },
    ),
  );

  List<Map<String, dynamic>> articles = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchParkList();
  }

  Future<void> fetchParkList() async {
    try {
      print("Fetching data from Clien...");
      final response = await dio.get('/service/board/park?po=0');

      if (response.statusCode == 200) {
        final document = parser.parse(response.data);

        // TEMPORARY DEBUG: Print the first 500 characters of the response body
        // This will help us find the correct class name!
        print(
          "Article HTML snippet: ${response.data.toString().substring(0, 500)}...",
        );

        // 1. Try multiple possible row selectors (Clien sometimes changes these)
        final items = document.querySelectorAll(
          '.list_item, .item, [data-role="list-item"]',
        );
        print("Found ${items.length} potential rows");

        final List<Map<String, dynamic>> fetchedArticles = [];

        for (var item in items) {
          // 1. Only look for rows that contain a 'list_subject'
          final subjectElem = item.querySelector('.list_subject');

          // If this row doesn't have a subject, skip it entirely (it's likely a count/like row)
          if (subjectElem == null) continue;

          // 2. Extract the text (the title)
          String titleText = subjectElem.text.trim();

          // 3. Extract the link (it's the parent 'a' tag of the subject)
          // Based on your HTML snippet, the structure looks like:
          // <a href="..."> <div class="list_subject"> Title </div> </a>
          final parentAnchor = item.querySelector('a');
          final href = parentAnchor?.attributes['href'] ?? '';

          // 4. Clean up
          if (titleText.isEmpty) continue;

          fetchedArticles.add({
            'title': titleText,
            'author': item.querySelector('.nickname')?.text.trim() ?? '익명',
            'time': item.querySelector('.time')?.text.trim() ?? '',
            'link': href.startsWith('http') ? href : 'https://m.clien.net$href',
          });
        }

        print("Successfully parsed ${fetchedArticles.length} articles");

        setState(() {
          articles = fetchedArticles;
          isLoading = false;
        });
      }
    } catch (e) {
      print("CRITICAL ERROR: $e");
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('모두의공원'),
        centerTitle: true,
        elevation: 0,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: fetchParkList,
              child: ListView.builder(
                itemCount: articles.length,
                itemBuilder: (context, index) {
                  final article = articles[index];

                  // Use ?? to provide a default empty string instead of crashing
                  final title = article['title'] ?? '제목 없음';
                  final author = article['author'] ?? '익명';
                  final time = article['time'] ?? '';
                  final link = article['link'] ?? '';
                  final comment = article['comment'] ?? '0';
                  final recommend = article['recommend'] ?? '0';

                  return ListTile(
                    title: Text(
                      title, // No ! operator here
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Text(
                            author,
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 13,
                            ),
                          ), // No !
                          const SizedBox(width: 8),
                          Text(
                            time,
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 12,
                            ),
                          ), // No !
                          // ... rest of your code
                        ],
                      ),
                    ),
                    onTap: () {
                      // Debug print here to see if the link is valid before clicking
                      print("DEBUG: Tapped link: ${article['link']}");

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ArticleScreen(
                            title: article['title'] ?? '제목 없음',
                            url:
                                article['link'] ??
                                '', // Ensure this is not null
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
    );
  }
}

class ArticleScreen extends StatefulWidget {
  final String title;
  final String url; // Make sure this exists!

  const ArticleScreen({super.key, required this.title, required this.url});

  @override
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen> {
  String? bodyHtml;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadArticle();
  }

  Future<void> loadArticle() async {
    setState(() {
      loading = true;
    });

    try {
      // 1. Construct the absolute URL
      // If widget.url is "/service/board/park/12345", this ensures it becomes the full URL
      final String baseUrl = "https://m.clien.net";
      final String fullUrl = widget.url.startsWith('http')
          ? widget.url
          : '$baseUrl${widget.url}';

      print("DEBUG: Fetching URL -> $fullUrl");

      // 2. Fetch with updated headers to mimic a real mobile browser
      final response = await dio.get(
        fullUrl,
        options: Options(
          headers: {
            'User-Agent':
                'Mozilla/5.0 (iPhone; CPU iPhone OS 15_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.0 Mobile/15E148 Safari/604.1',
          },
        ),
      );

      final document = parser.parse(response.data);

      // 3. Search for the content container
      // We look for these containers in order of likelihood
      final bodySelectors = [
        '.post_article',
        '.view_content',
        '#write_view',
        '.post_content',
      ];

      String? html;
      for (var sel in bodySelectors) {
        final node = document.querySelector(sel);
        if (node != null && node.innerHtml.trim().isNotEmpty) {
          html = node.innerHtml;
          break;
        }
      }

      // 4. Update UI
      setState(() {
        if (html != null) {
          bodyHtml = html;
        } else {
          // If html is null, print the page title to see if we landed on the right page
          print(
            "DEBUG: Page title found: ${document.querySelector('title')?.text}",
          );
          bodyHtml = '<p>본문을 불러올 수 없습니다. (구조를 찾지 못함)</p>';
        }
        loading = false;
      });
    } catch (e) {
      print("DEBUG: Error loading article: $e");
      setState(() {
        bodyHtml = '<p>오류 발생: $e</p>';
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, overflow: TextOverflow.ellipsis),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Html(
                data: bodyHtml,
                style: {
                  'body': Style(
                    margin: Margins.zero,
                    padding: HtmlPaddings.all(0),
                  ),
                  'p': Style(
                    fontSize: FontSize(15),
                    lineHeight: LineHeight(1.5),
                  ),
                  'img': Style(width: Width.auto(), height: Height.auto()),
                  'a': Style(color: Colors.blueAccent),
                },
                onLinkTap: (url, _, __) {
                  if (url != null) {
                    // url_launcher로 외부 브라우저 열기 (필요 시)
                  }
                },
                extensions: [], // 유튜브 등 필요 시 나중에 추가
              ),
            ),
    );
  }
}
