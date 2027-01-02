import "package:al_furkan/src/screen/location_handler/model/lat_lon.dart";
import "package:al_furkan/src/screen/prayer_time/services/map_app_launcher.dart";
import "package:al_furkan/src/screen/prayer_time/services/nearby_mosques_service.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:flutter/material.dart";
import "package:gap/gap.dart";

/// Inline card inside Prayer Times showing up to 5 closest mosques via the
/// bundled AMap Web Service POI API with local Hive caching and one-tap navigation.
class NearbyMosquesCard extends StatefulWidget {
  final LatLon? latLon;
  final bool isDark;
  final bool isLocating;

  const NearbyMosquesCard({
    super.key,
    required this.latLon,
    required this.isDark,
    this.isLocating = false,
  });

  @override
  State<NearbyMosquesCard> createState() => _NearbyMosquesCardState();
}

class _NearbyMosquesCardState extends State<NearbyMosquesCard> {
  static const Color _cardDark = AppColors.darkCard;
  static const Color _cardLight = AppColors.lightCard;
  static const Color _accent = AppColors.lightPrimary;

  bool _loading = false;
  NearbyMosquesResult? _result;
  String? _errorMessage;
  LatLon? _lastFetchedLatLon;

  @override
  void initState() {
    super.initState();
    if (widget.latLon != null && !widget.isLocating) {
      _load(forceRefresh: false);
    }
  }

  @override
  void didUpdateWidget(covariant NearbyMosquesCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLocating) return;
    final newLoc = widget.latLon;
    if (newLoc == null) return;
    final lastLoc = _lastFetchedLatLon;
    if (oldWidget.isLocating ||
        lastLoc == null ||
        haversineDistanceMeters(
              lastLoc.latitude,
              lastLoc.longitude,
              newLoc.latitude,
              newLoc.longitude,
            ) >
            10.0) {
      _load(forceRefresh: false);
    }
  }

  Future<void> _load({required bool forceRefresh}) async {
    final loc = widget.latLon;
    if (loc == null) return;
    _lastFetchedLatLon = loc;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final result = await NearbyMosquesService.fetchNearbyMosques(
        wgsLat: loc.latitude,
        wgsLon: loc.longitude,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } on NearbyMosquesException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = "检索失败：$e";
        _loading = false;
      });
    }
  }

  String _formatAge(DateTime fetchedAt) {
    final diff = DateTime.now().difference(fetchedAt);
    if (diff.inSeconds < 60) return "刚刚";
    if (diff.inMinutes < 60) return "${diff.inMinutes} 分钟前";
    if (diff.inHours < 24) return "${diff.inHours} 小时前";
    return "${diff.inDays} 天前";
  }

  String _statusSubtitle() {
    if (widget.isLocating) return "等待定位完成...";
    final result = _result;
    if (_loading && result == null) return "正在检索最近 5 座...";
    if (result != null && result.mosques.isNotEmpty) {
      if (result.fromCache) {
        final age = result.fetchedAt != null
            ? " · ${_formatAge(result.fetchedAt!)}"
            : "";
        return "最近 ${result.mosques.length} 座 · 本地缓存$age";
      }
      return "最近 ${result.mosques.length} 座 · 实时数据";
    }
    return "最近 5 座 · 高德地图";
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final textPrimary =
        isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final accent = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? _cardDark : _cardLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.mosque_outlined,
                  color: accent,
                  size: 20,
                ),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "附近清真寺",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      _statusSubtitle(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: "刷新列表",
                onPressed: widget.latLon == null || _loading || widget.isLocating
                    ? null
                    : () => _load(forceRefresh: true),
                icon: (_loading || widget.isLocating)
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _accent,
                        ),
                      )
                    : const Icon(
                        Icons.refresh_rounded,
                        color: _accent,
                        size: 22,
                      ),
              ),
            ],
          ),
          if (_result?.warningMessage != null) ...[
            const Gap(12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withValues(
                  alpha: isDark ? 0.14 : 0.10,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: Color(0xFFD97706),
                  ),
                  const Gap(8),
                  Expanded(
                    child: Text(
                      _result!.warningMessage!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFD97706),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const Gap(14),
          _buildContent(
            isDark: isDark,
            textPrimary: textPrimary,
            textSecondary: textSecondary,
          ),
        ],
      ),
    );
  }

  Widget _buildContent({
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    if (widget.isLocating) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: _accent,
              ),
            ),
            const Gap(10),
            Text(
              "正在等待定位完成，稍后自动检索附近清真寺...",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 12.5,
                color: textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final loc = widget.latLon;
    if (loc == null) {
      return _buildCompactState(
        icon: Icons.location_off_rounded,
        message: "尚未获取位置，请先授权定位或手动选择城市。",
        textSecondary: textSecondary,
      );
    }

    if (_loading && (_result == null || _result!.mosques.isEmpty)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: _accent,
              ),
            ),
            const Gap(10),
            Text(
              "正在检索附近清真寺...",
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 12.5,
                color: textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final result = _result;
    if (result != null && result.mosques.isNotEmpty) {
      return Column(
        children: [
          for (int i = 0; i < result.mosques.length; i++) ...[
            if (i > 0) const Gap(10),
            _buildMosqueTile(
              rank: i + 1,
              mosque: result.mosques[i],
              isDark: isDark,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
          ],
        ],
      );
    }

    if (result != null && result.missingApiKey) {
      return _buildCompactState(
        icon: Icons.map_outlined,
        message: "当前安装包未内置高德地图检索服务，可直接打开本机地图搜索附近清真寺。",
        textSecondary: textSecondary,
        secondaryLabel: "用本机地图搜附近清真寺",
        onSecondary: () => MapAppLauncher.openNearbyMosquesSearch(
          context,
          wgsLat: loc.latitude,
          wgsLon: loc.longitude,
        ),
      );
    }

    if (_errorMessage != null) {
      return _buildCompactState(
        icon: Icons.wifi_off_rounded,
        message: _errorMessage!,
        textSecondary: textSecondary,
        primaryLabel: "重试",
        onPrimary: () => _load(forceRefresh: true),
        secondaryLabel: "用本机地图搜附近清真寺",
        onSecondary: () => MapAppLauncher.openNearbyMosquesSearch(
          context,
          wgsLat: loc.latitude,
          wgsLon: loc.longitude,
        ),
      );
    }

    return _buildCompactState(
      icon: Icons.search_off_rounded,
      message: "20 公里内未检索到清真寺。",
      textSecondary: textSecondary,
      primaryLabel: "重新检索",
      onPrimary: () => _load(forceRefresh: true),
      secondaryLabel: "用本机地图搜索",
      onSecondary: () => MapAppLauncher.openNearbyMosquesSearch(
        context,
        wgsLat: loc.latitude,
        wgsLon: loc.longitude,
      ),
    );
  }

  Widget _buildMosqueTile({
    required int rank,
    required NearbyMosque mosque,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Material(
      color: isDark
          ? Colors.white.withValues(alpha: 0.04)
          : Colors.black.withValues(alpha: 0.025),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => MapAppLauncher.openMosque(context, mosque),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.07)
                  : Colors.black.withValues(alpha: 0.05),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: rank == 1
                      ? _accent
                      : _accent.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  "$rank",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: rank == 1 ? Colors.white : _accent,
                  ),
                ),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mosque.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const Gap(4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            mosque.formattedDistance(),
                            style: const TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _accent,
                            ),
                          ),
                        ),
                        if (mosque.tel != null && mosque.tel!.isNotEmpty)
                          Text(
                            mosque.tel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 11,
                              color: textSecondary,
                            ),
                          ),
                      ],
                    ),
                    if (mosque.address.isNotEmpty) ...[
                      const Gap(4),
                      Text(
                        mosque.address,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 12,
                          height: 1.35,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Gap(8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.directions_rounded,
                  color: _accent,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactState({
    required IconData icon,
    required String message,
    required Color textSecondary,
    String? primaryLabel,
    VoidCallback? onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Column(
        children: [
          Icon(icon, size: 32, color: _accent),
          const Gap(8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 12.5,
              height: 1.5,
              color: textSecondary,
            ),
          ),
          if (primaryLabel != null && onPrimary != null) ...[
            const Gap(12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: onPrimary,
                child: Text(
                  primaryLabel,
                  style: const TextStyle(
                    fontFamily: "NotoSans",
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
          if (secondaryLabel != null && onSecondary != null) ...[
            const Gap(8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: BorderSide(color: _accent.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: onSecondary,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(
                  secondaryLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: "NotoSans",
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
