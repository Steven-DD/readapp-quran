import 'package:flutter/material.dart';
import 'package:al_furkan/src/screen/smart_khatma/smart_khatma_page.dart';
import "package:al_furkan/src/utils/ui_l10n.dart";

Future<void> showKhatmaSheet({
  required BuildContext context,
  required Color bg,
  required Color onBg,
}) async {
  await showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return Directionality(
        textDirection: UiL10n.rtl(context),
        child: DraggableScrollableSheet(
          initialChildSize: 0.62,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (ctx, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: bg,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: onBg.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            UiL10n.zhEnabled ? "通读计划" : UiL10n.t(context, "الختمة"),
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: onBg,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: onBg.withValues(alpha: 0.65), size: 22),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: onBg.withValues(alpha: 0.08)),
                  const Expanded(child: SmartKhatmaPage(embeddedInSheet: true)),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}
