import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/campus_notification.dart';
import '../providers/notification_provider.dart';
import '../routes.dart';
import '../widgets/notification_item.dart';

class NotificationPage extends ConsumerStatefulWidget {
  const NotificationPage({super.key});

  @override
  ConsumerState<NotificationPage> createState() =>
      _NotificationPageState();
}

class _NotificationPageState
    extends ConsumerState<NotificationPage> {
  static const int _pageSize = 10;

  final ScrollController _scrollController =
      ScrollController();

  int _visibleCount = _pageSize;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  // Mendeteksi posisi scroll pengguna.
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    if (_scrollController.position.extentAfter <= 200) {
      _loadMore();
    }
  }

  // Menampilkan 10 notifikasi berikutnya.
  void _loadMore() {
    if (!mounted) return;

    final totalItems = ref
        .read(notificationRepositoryProvider)
        .items
        .length;

    if (_visibleCount >= totalItems) return;

    setState(() {
      _visibleCount += _pageSize;
    });
  }

  // Membuka detail notifikasi.
  Future<void> _openNotification(
    CampusNotification notice,
  ) async {
    await ref
        .read(manageNotificationsProvider)
        .markAsRead(notice.id);

    if (!mounted) return;

    context.push(
      _routeFor(notice),
      extra: notice,
    );
  }

  String _routeFor(CampusNotification notice) =>
      notice.route == '/'
          ? Routes.announcementOf(notice.id)
          : notice.route;

  // Membersihkan controller ketika halaman ditutup.
  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notices = ref
        .watch(notificationRepositoryProvider)
        .items;

    final visibleNotices =
        notices.take(_visibleCount).toList();

    final hasMore =
        visibleNotices.length < notices.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
      ),
      body: notices.isEmpty
          ? const Center(
              child: Text('Belum ada notifikasi baru.'),
            )
          : Column(
              children: [
                // Indikator jumlah data pagination.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    16, 12, 16, 4,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Menampilkan ${visibleNotices.length} '
                      'dari ${notices.length} notifikasi',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium,
                    ),
                  ),
                ),

                // Lazy loading menggunakan ListView.builder.
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: visibleNotices.length +
                        (hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == visibleNotices.length) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: Center(
                            child: TextButton(
                              onPressed: _loadMore,
                              child: const Text(
                                'Tampilkan notifikasi lainnya',
                              ),
                            ),
                          ),
                        );
                      }

                      final notice = visibleNotices[index];

                      return NotificationItem(
                        key: ValueKey(notice.id),
                        notice: notice,
                        onTap: () =>
                            _openNotification(notice),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}