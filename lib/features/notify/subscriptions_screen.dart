import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/announce/announcement.dart';
import '../../core/app_mode.dart';
import '../../core/di/injector.dart';
import '../../core/models/media_item.dart';
import '../../core/models/provider_info.dart';
import '../../core/notify/cs_notify.dart';
import '../../core/notify/subscription_checker.dart';
import '../../core/notify/subscription_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/aura_chrome.dart';
import '../../core/ui/states.dart';
import '../announce/announcement_sheet.dart';
import '../detail/detail_screen.dart';
import 'subscriptions_screen_tv.dart';
import '../../l10n/l10n.dart';

/// The Notifications screen: developer announcements (history) on top, then the
/// "new episode" subscriptions (the shows the bell on Detail subscribed to).
/// Opening it clears the announcement badge.
class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({super.key});

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  SubscriptionStore get _store => sl<SubscriptionStore>();
  AnnouncementStore get _announcements => sl<AnnouncementStore>();

  @override
  void initState() {
    super.initState();
    _announcements.markAllSeen();
  }

  Future<void> _openDetail(Subscription s) async {
    await Navigator.of(context).push(
      DetailScreen.route(
        MediaItem(
          id: s.url,
          title: s.title,
          url: s.url,
          type: ProviderType.anime,
          sourceId: s.sourceId,
          cover: s.cover,
          coverHeaders: s.coverHeaders,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _remove(Subscription s) async {
    await _store.remove(s.sourceId, s.url);
    await CsNotify.sync(_store.all());
    if (mounted) setState(() {});
  }

  Future<void> _checkNow() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text(context.l10n.checkingForNewEpisodes)),
    );
    await sl<SubscriptionChecker>().checkAll();
    await CsNotify.checkNow();
    if (mounted) setState(() {});
  }

  String _sourceLabel(String sourceId) =>
      sourceId.startsWith('cs:') ? sourceId.substring(3) : sourceId;

  @override
  Widget build(BuildContext context) {
    if (sl<AppMode>().isTv) return const SubscriptionsScreenTv();
    final subs = _store.all();
    final announcements = _announcements.all();
    final empty = subs.isEmpty && announcements.isEmpty;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AuraAmbientCanvas(
        child: Column(
          children: [
            AuraPageHeader(
              eyebrow: 'UPDATES',
              title: context.l10n.notifications,
              showBack: true,
              actions: [
                if (subs.isNotEmpty)
                  AuraActionPill(
                    icon: Icons.refresh_rounded,
                    tooltip: context.l10n.checkNow,
                    onTap: _checkNow,
                  ),
              ],
            ),
            Expanded(
              child: empty
                  ? EmptyState(
                      icon: Icons.notifications_none_rounded,
                      message: context.l10n.noNotificationsYet,
                    )
                  : ListView(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        MediaQuery.paddingOf(context).bottom + 24,
                      ),
                      children: [
                        if (announcements.isNotEmpty) ...[
                          _header(context.l10n.announcements),
                          for (final a in announcements) ...[
                            _announcementTile(a),
                            const SizedBox(height: 8),
                          ],
                        ],
                        if (subs.isNotEmpty) ...[
                          if (announcements.isNotEmpty)
                            const SizedBox(height: 12),
                          _header(context.l10n.subscribedShows),
                          for (final s in subs) ...[
                            _subscriptionTile(s),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
    child: Text(
      label.toUpperCase(),
      style: AppText.caption.copyWith(
        color: AppColors.auraAmber,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    ),
  );

  Widget _announcementTile(Announcement a) {
    final (icon, tint) = switch (a.type) {
      'warning' => (Icons.warning_amber_rounded, AppColors.auraAmber),
      'update' => (Icons.system_update_rounded, AppColors.auraIndigo),
      _ => (Icons.campaign_rounded, AppColors.auraAmber),
    };
    final iconAvatar = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tint.withValues(alpha: 0.28)),
      ),
      child: Icon(icon, color: tint, size: 20),
    );
    final hasImage = a.imageUrl != null && a.imageUrl!.isNotEmpty;
    return AuraSurfaceCard(
      onTap: () => showAnnouncementSheet(context, a),
      borderRadius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          hasImage
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: CachedNetworkImage(
                      imageUrl: a.imageUrl!,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => iconAvatar,
                    ),
                  ),
                )
              : iconAvatar,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (a.body.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    a.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _subscriptionTile(Subscription s) => AuraSurfaceCard(
    onTap: () => _openDetail(s),
    borderRadius: 16,
    padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 44,
            height: 62,
            child: (s.cover != null && s.cover!.isNotEmpty)
                ? CachedNetworkImage(
                    imageUrl: s.cover!,
                    httpHeaders: s.coverHeaders,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) =>
                        ColoredBox(color: AppColors.surface2),
                  )
                : ColoredBox(color: AppColors.surface2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(_sourceLabel(s.sourceId), style: AppText.caption),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(
            Icons.notifications_off_outlined,
            color: AppColors.textSecondary,
          ),
          tooltip: context.l10n.turnOff,
          onPressed: () => _remove(s),
        ),
      ],
    ),
  );
}
