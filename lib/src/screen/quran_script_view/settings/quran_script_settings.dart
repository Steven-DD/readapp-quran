import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/screen/quran_script_view/cubit/ayah_by_ayah_in_scroll_info_cubit.dart";
import "package:al_furkan/src/widget/theme/theme_icon_button.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:fluttertoast/fluttertoast.dart";
import "package:gap/gap.dart";

import "../../settings/cubit/quran_script_view_cubit.dart";
import "../../settings/cubit/quran_script_view_state.dart";

class QuranScriptSettings extends StatelessWidget {
  final bool asPage;

  const QuranScriptSettings({super.key, this.asPage = false});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations appLocalizations = AppLocalizations.of(context);

    final Widget bodyWidget = BlocBuilder<QuranViewCubit, QuranViewState>(
      builder: (context, quranViewState) {
        return Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Gap(10),
            BlocBuilder<QuranViewCubit, QuranViewState>(
              builder: (context, quranViewState) {
                return SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(appLocalizations.scrollWithRecitation),
                  subtitle: Text(appLocalizations.scrollWithRecitationDesc),
                  thumbIcon: WidgetStateProperty.resolveWith<Icon?>((
                    Set<WidgetState> states,
                  ) {
                    return Icon(
                      states.contains(WidgetState.selected)
                          ? Icons.done_rounded
                          : Icons.close_rounded,
                    );
                  }),

                  value: quranViewState.scrollWithRecitation,
                  onChanged: (value) async {
                    final didUpdate = await context
                        .read<QuranViewCubit>()
                        .setViewOptions(scrollWithRecitation: value);
                    if (!didUpdate && context.mounted) {
                      Fluttertoast.showToast(
                        msg:
                            appLocalizations.quranTranslationAyahOneMustEnabled,
                      );
                    }
                  },
                );
              },
            ),
            const Gap(10),
            BlocBuilder<
              AyahByAyahInScrollInfoCubit,
              AyahByAyahInScrollInfoState
            >(
              builder: (context, scrollInfoState) {
                final int merge = scrollInfoState.paragraphMergeCount;
                final String modeLabel = switch (merge) {
                  1 => appLocalizations.paragraphModeOff,
                  -1 => appLocalizations.paragraphModePage,
                  _ => appLocalizations.paragraphModeAyahs(merge),
                };
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(appLocalizations.paragraphMode),
                  subtitle: Text(modeLabel),
                  trailing: const Icon(Icons.format_align_center_rounded),
                  onTap: () {
                    const List<int> cycle = [1, 5, 10, 20, -1];
                    final int next =
                        cycle[(cycle.indexOf(merge) + 1) % cycle.length];
                    context
                        .read<AyahByAyahInScrollInfoCubit>()
                        .setParagraphMergeCount(next);
                  },
                );
              },
            ),
            const Gap(10),
          ],
        );
      },
    );

    return asPage
        ? Scaffold(
            extendBodyBehindAppBar: true,
            appBar: AppBar(
              title: Text(appLocalizations.quranScriptSettings),
              actions: [themeIconButton(context)],
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.only(
                left: 10,
                right: 10,
                top: 10,
                bottom: 60,
              ),
              child: SafeArea(child: bodyWidget),
            ),
          )
        : bodyWidget;
  }
}
