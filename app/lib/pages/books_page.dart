import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// 图书商城：列表 / 详情，购买为预留（明示标注，无下单接口）。
class BooksPage extends StatefulWidget {
  const BooksPage({super.key});

  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage> {
  late Future<List<Book>> _future;

  @override
  void initState() {
    super.initState();
    _future = appState.api.books();
  }

  void _retry() => setState(() => _future = appState.api.books());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('图书商城')),
      body: AsyncView<List<Book>>(
        future: _future,
        onRetry: _retry,
        isEmpty: (list) => list.isEmpty,
        emptyMessage: '暂无图书上架，敬请期待',
        emptyIcon: Icons.menu_book_outlined,
        builder: (books) => RefreshIndicator(
          onRefresh: () async => _retry(),
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.72,
            ),
            itemCount: books.length,
            itemBuilder: (context, i) {
              final book = books[i];
              return Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => pushPage(context, Routes.bookDetail,
                      BookDetailPage(bookId: book.id, title: book.title)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: CoverImage(
                            url: book.coverUrl,
                            width: double.infinity,
                            icon: Icons.menu_book_outlined,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(book.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        if (book.author.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(book.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary)),
                        ],
                        const SizedBox(height: 6),
                        Text(fenToYuan(book.priceFen),
                            style: const TextStyle(
                                color: AppColors.amberDark,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class BookDetailPage extends StatefulWidget {
  const BookDetailPage({super.key, required this.bookId, this.title = '图书详情'});
  final int bookId;
  final String title;

  @override
  State<BookDetailPage> createState() => _BookDetailPageState();
}

class _BookDetailPageState extends State<BookDetailPage> {
  late Future<Book> _future;

  @override
  void initState() {
    super.initState();
    _future = appState.api.book(widget.bookId);
  }

  void _retry() => setState(() => _future = appState.api.book(widget.bookId));

  void _buyReserved() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('购买预留'),
        content: const Text(
            '图书购买为后期预留功能，本期尚未开通，不会产生订单或收费。可先通过机构报名咨询教材。'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: '分享图书',
            onPressed: () => SharePlus.instance.share(ShareParams(text: '【电工通】图书：${widget.title}')),
          ),
        ],
      ),
      body: AsyncView<Book>(
        future: _future,
        onRetry: _retry,
        builder: (book) => Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: CoverImage(
                      url: book.coverUrl,
                      width: 180,
                      height: 240,
                      icon: Icons.menu_book_outlined,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(book.title,
                      style: const TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (book.author.isNotEmpty)
                        TagChip(label: '作者：${book.author}'),
                      TagChip(
                          label: book.stock > 0 ? '库存 ${book.stock}' : '库存待补充'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(fenToYuan(book.priceFen),
                      style: const TextStyle(
                          fontSize: 20,
                          color: AppColors.amberDark,
                          fontWeight: FontWeight.w800)),
                  if (book.intro.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(book.intro, style: const TextStyle(height: 1.6)),
                  ],
                ],
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.shopping_cart_outlined),
                    label: const Text('购买（预留，后期开通）'),
                    onPressed: _buyReserved,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
