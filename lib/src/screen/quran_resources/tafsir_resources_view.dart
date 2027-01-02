import "package:al_furkan/src/resources/quran_resources/models/tafsir_book_model.dart";
import "package:al_furkan/src/resources/quran_resources/tafsir_info_with_score.dart";
import "package:al_furkan/src/screen/quran_resources/widgets/managed_resources_catalog.dart";
import "package:al_furkan/src/screen/setup/cubit/resources_progress_cubit_cubit.dart";
import "package:al_furkan/src/screen/setup/cubit/resources_progress_cubit_state.dart";
import "package:al_furkan/src/utils/quran_resources/default_offline_resources.dart";
import "package:al_furkan/src/utils/quran_resources/quran_tafsir_function.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";

class TafsirResourcesView extends StatefulWidget {
  const TafsirResourcesView({super.key});

  @override
  State<TafsirResourcesView> createState() => _TafsirResourcesViewState();
}

class _TafsirResourcesViewState extends State<TafsirResourcesView> {
  List<TafsirBookModel> _allBooks = [];
  List<TafsirBookModel> _selectedBooks = [];
  List<TafsirBookModel> _downloadedBooks = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final selected = await QuranTafsirFunction.getTafsirSelections() ?? [];
    final downloaded = QuranTafsirFunction.getDownloadedTafsirBooks();

    final allBooks = <TafsirBookModel>[];
    tafsirInformationWithScore.forEach((_, books) {
      for (final book in books) {
        final model = TafsirBookModel.fromMap(book);
        if (model.name.trim() == DefaultOfflineResources.defaultTafsirSaadi.name) {
          allBooks.add(DefaultOfflineResources.defaultTafsirSaadi);
        } else {
          allBooks.add(model);
        }
      }
    });

    if (!mounted) return;
    setState(() {
      _allBooks = allBooks;
      _selectedBooks = selected;
      _downloadedBooks = downloaded;
    });
  }

  bool _isSelected(TafsirBookModel book) {
    return _selectedBooks.any((item) => item.fullPath == book.fullPath);
  }

  bool _isDownloaded(TafsirBookModel book) {
    return _downloadedBooks.any((item) => item.fullPath == book.fullPath);
  }

  Future<void> _toggleSelection(TafsirBookModel book, bool selected) async {
    if (!selected) return;
    await QuranTafsirFunction.setTafsirSelection(book);
    await _loadData();
  }

  Future<void> _downloadBook(TafsirBookModel book) async {
    final ok = await QuranTafsirFunction.downloadResources(
      context: context,
      tafsirBook: book,
    );
    if (ok) {
      await QuranTafsirFunction.setTafsirSelection(book);
    }
    await _loadData();
  }

  Future<void> _deleteBook(TafsirBookModel book) async {
    final confirmed = await confirmDeleteResourceDialog(
      context,
      title: UiL10n.t(context, "حذف التفسير"),
      content: UiL10n.fmt(
        context,
        "سيتم حذف تفسير {name} من الجهاز.",
        {"name": book.name},
      ),
    );

    if (!confirmed) return;
    await QuranTafsirFunction.removeFromListAlreadyDownloaded(book);
    await _loadData();
  }

  List<ManagedResourceItem> _buildItems(ResourcesProgressCubitState state) {
    return _allBooks.map((book) {
      final downloaded = _isDownloaded(book);
      final busy = isResourceBusy(state, book.fullPath);
      return ManagedResourceItem(
        id: book.fullPath,
        title: book.name,
        group: book.language,
        subtitle: null,
        badges: const [],
        isDownloaded: downloaded,
        isActive: _isSelected(book),
        isBusy: busy,
        progress: resourceBusyProgress(state, book.fullPath),
        sizeBytes: downloaded
            ? QuranTafsirFunction.getDownloadedTafsirSizeBytes(book.fullPath)
            : null,
        onLoadSize: downloaded
            ? null
            : () => QuranTafsirFunction.getRemoteBookSizeBytes(book),
        transferredBytes: busy ? state.transferredBytesMap[book.fullPath] : null,
        totalBytes: busy ? state.totalBytesMap[book.fullPath] : null,
        onToggleActive: downloaded
            ? (value) => _toggleSelection(book, value)
            : null,
        onDownload: downloaded ? null : () => _downloadBook(book),
        onDelete: downloaded ? () => _deleteBook(book) : null,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ResourcesProgressCubit, ResourcesProgressCubitState>(
      builder: (context, state) {
        return ManagedResourcesCatalog(
          title: UiL10n.t(context, "إدارة التفاسير"),
          description: UiL10n.zhEnabled
              ? "每次启用一本经注，点击已下载项即可切换。"
              : "اختر تفسيراً واحداً مفعّلاً في كل مرة.",
          emptyMessage: UiL10n.t(context, "لا توجد تفاسير."),
          activationBehavior: ResourceActivationBehavior.single,
          items: _buildItems(state),
          onRefresh: _loadData,
        );
      },
    );
  }
}
