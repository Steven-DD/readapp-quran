import "package:al_furkan/src/resources/quran_resources/models/translation_book_model.dart";
import "package:al_furkan/src/resources/quran_resources/translation_resources.dart";
import "package:al_furkan/src/screen/quran_resources/widgets/managed_resources_catalog.dart";
import "package:al_furkan/src/screen/setup/cubit/resources_progress_cubit_cubit.dart";
import "package:al_furkan/src/screen/setup/cubit/resources_progress_cubit_state.dart";
import "package:al_furkan/src/utils/quran_resources/quran_translation_function.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";

class TranslationResourcesView extends StatefulWidget {
  const TranslationResourcesView({super.key});

  @override
  State<TranslationResourcesView> createState() =>
      _TranslationResourcesViewState();
}

class _TranslationResourcesViewState extends State<TranslationResourcesView> {
  List<TranslationBookModel> _allBooks = [];
  List<TranslationBookModel> _selectedBooks = [];
  List<TranslationBookModel> _downloadedBooks = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final selected =
        await QuranTranslationFunction.getTranslationSelections() ?? [];
    final downloaded = QuranTranslationFunction.getDownloadedTranslationBooks();

    final allBooks = <TranslationBookModel>[];
    translationResources.forEach((_, books) {
      for (final book in books) {
        allBooks.add(TranslationBookModel.fromMap(book));
      }
    });

    if (!mounted) return;
    setState(() {
      _allBooks = allBooks;
      _selectedBooks = selected;
      _downloadedBooks = downloaded;
    });
  }

  bool _isSelected(TranslationBookModel book) {
    return _selectedBooks.any((item) => item.fullPath == book.fullPath);
  }

  bool _isDownloaded(TranslationBookModel book) {
    return _downloadedBooks.any((item) => item.fullPath == book.fullPath);
  }

  Future<void> _toggleSelection(
    TranslationBookModel book,
    bool selected,
  ) async {
    if (!selected) return;
    await QuranTranslationFunction.setTranslationSelection(book);
    await _loadData();
  }

  Future<void> _downloadBook(TranslationBookModel book) async {
    final ok = await QuranTranslationFunction.downloadResources(
      context: context,
      translationBook: book,
    );
    if (ok) {
      await QuranTranslationFunction.setTranslationSelection(book);
    }
    await _loadData();
  }

  Future<void> _deleteBook(TranslationBookModel book) async {
    final confirmed = await confirmDeleteResourceDialog(
      context,
      title: UiL10n.t(context, "حذف الترجمة"),
      content: UiL10n.fmt(
        context,
        "سيتم حذف ترجمة {name} من الجهاز.",
        {"name": book.name},
      ),
    );

    if (!confirmed) return;
    await QuranTranslationFunction.removeFromListAlreadyDownloaded(book);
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
            ? QuranTranslationFunction.getDownloadedTranslationSizeBytes(
                book.fullPath,
              )
            : null,
        onLoadSize: downloaded
            ? null
            : () => QuranTranslationFunction.getRemoteBookSizeBytes(book),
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
          title: UiL10n.t(context, "إدارة الترجمات"),
          description: UiL10n.zhEnabled
              ? "每次启用一本译文，点击已下载项即可切换。"
              : "اختر ترجمة واحدة مفعّلة في كل مرة.",
          emptyMessage: UiL10n.t(context, "لا توجد ترجمات."),
          activationBehavior: ResourceActivationBehavior.single,
          items: _buildItems(state),
          onRefresh: _loadData,
        );
      },
    );
  }
}
