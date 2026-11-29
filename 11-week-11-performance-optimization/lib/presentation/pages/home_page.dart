import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/profile_cache_repository.dart';
import '../providers/api_errors.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/push_provider.dart';
import '../routes.dart';
import '../widgets/home_welcome_section.dart';
import '../widgets/notification_bell.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  void _openNotifications(BuildContext context) {
    context.push(Routes.notifications);
  }

  Future<void> _logout(WidgetRef ref) async {
    await ref.read(authStateProvider.notifier).logout();
  }

  Future<void> _sendDemo(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(pushDataSourceProvider).sendDemoNotification();
      if (context.mounted) {
        _snack(
          context,
          'Notifikasi contoh terkirim. Periksa banner dari atas layar.',
        );
      }
    } catch (error) {
      if (context.mounted) {
        _snack(
          context,
          'Notifikasi tersimpan, banner belum tampil: '
          '${friendlyErrorMessage(error)}',
        );
      }
    }
  }

  void _snack(BuildContext context, String text) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengumuman Kampus'),
        actions: [
          NotificationBell(onPressed: () => _openNotifications(context)),
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () => _logout(ref),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const RepaintBoundary(child: HomeWelcomeSection()),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _sendDemo(context, ref),
            icon: const Icon(Icons.add_alert),
            label: const Text('Tes notifikasi pop-up'),
          ),
          const SizedBox(height: 16),
          const _NotificationSection(),
          const SizedBox(height: 20),
          const _ApiFirebaseSection(),
        ],
      ),
    );
  }
}

class _NotificationSection extends ConsumerWidget {
  const _NotificationSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(notificationRepositoryProvider);
    final items = inbox.items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Notifikasi belum dibaca (${inbox.unreadCount})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.notifications),
        ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Belum ada notifikasi masuk.'),
          )
        else
          for (final notice in items.take(3))
            Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: Text(notice.title),
                subtitle: Text(notice.body),
                onTap: () async {
                  await ref
                      .read(manageNotificationsProvider)
                      .markAsRead(notice.id);
                  if (context.mounted) {
                    context.push(
                      notice.route == '/'
                          ? Routes.announcementOf(notice.id)
                          : notice.route,
                      extra: notice,
                    );
                  }
                },
              ),
            ),
      ],
    );
  }
}

class _ApiFirebaseSection extends ConsumerStatefulWidget {
  const _ApiFirebaseSection();

  @override
  ConsumerState<_ApiFirebaseSection> createState() =>
      _ApiFirebaseSectionState();
}

class _ApiFirebaseSectionState extends ConsumerState<_ApiFirebaseSection>
    with AutomaticKeepAliveClientMixin<_ApiFirebaseSection> {
  bool _subscribed = true;
  bool _isApiLoading = false;
  String? _apiMessage;
  late final ProfileCacheRepository _profileRepository;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _profileRepository = ProfileCacheRepository(
      ref.read(apiClientProvider),
      ref.read(tokenLocalDataSourceProvider),
    );
  }

  @override
  void dispose() {
    _profileRepository.dispose();
    super.dispose();
  }

  Future<void> _toggleTopic(bool value) async {
    final push = ref.read(pushDataSourceProvider);
    try {
      if (value) {
        await push.subscribeTopic();
      } else {
        await push.unsubscribeTopic();
      }
      if (mounted) setState(() => _subscribed = value);
    } catch (error) {
      _snack('Gagal mengubah topik: ${friendlyErrorMessage(error)}');
    }
  }

  Future<void> _callApi() async {
    if (_isApiLoading) return;
    setState(() {
      _isApiLoading = true;
      _apiMessage = 'Memanggil API...';
    });
    try {
      final result = await _profileRepository.getProfile(
        onCached: (username) {
          if (!mounted) return;
          setState(
            () => _apiMessage = 'Cache: $username (memperbarui data...)',
          );
        },
      );
      if (!mounted) return;
      setState(() {
        _apiMessage = result.fromCache
            ? 'Cache: ${result.username} (jaringan gagal, data terakhir)'
            : 'Login API berhasil: ${result.username} (Network)';
      });
    } catch (error) {
      if (mounted) setState(() => _apiMessage = friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isApiLoading = false);
    }
  }

  void _retryFcm() => ref.invalidate(pushSetupProvider);

  Future<void> _copyToken(String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    _snack('Token FCM lengkap sudah disalin.');
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final push = ref.watch(pushSetupProvider);
    final pushDataSource = ref.watch(pushDataSourceProvider);
    final ready = push.value == PushStatus.ready;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pengujian API & Firebase',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Status FCM: ${push.when(data: (status) => switch (status) {
                    PushStatus.ready => 'siap',
                    PushStatus.permissionDenied => 'izin notifikasi ditolak',
                    PushStatus.firebaseNotConfigured => 'Firebase belum dikonfigurasi',
                  }, loading: () => 'menyiapkan...', error: (error, _) => 'gagal: ${friendlyErrorMessage(error)}')}',
                ),
                const SizedBox(height: 4),
                ValueListenableBuilder<String?>(
                  valueListenable: pushDataSource.latestFcmToken,
                  builder: (context, token, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('FCM token: ${maskFcmToken(token)}'),
                      const SizedBox(height: 4),
                      OutlinedButton.icon(
                        onPressed: token == null || token.isEmpty
                            ? null
                            : () => _copyToken(token),
                        icon: const Icon(Icons.copy),
                        label: const Text('Salin token FCM'),
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Topik ${pushDataSource.topicName}'),
                  value: _subscribed,
                  onChanged: ready ? _toggleTopic : null,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _isApiLoading ? null : _callApi,
                      child: Text(
                        _isApiLoading ? 'Memperbarui...' : 'Cek login API',
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _retryFcm,
                      child: const Text('Ulangi setup FCM'),
                    ),
                  ],
                ),
                if (_apiMessage != null) Text('API: $_apiMessage'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
