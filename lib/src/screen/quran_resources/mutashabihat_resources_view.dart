import "package:al_furkan/src/resources/quran_resources/models/mutashabihat_book_model.dart";
import "package:al_furkan/src/resources/quran_resources/mutashabihat_resources.dart";
import "package:al_furkan/src/screen/quran_resources/widgets/managed_resources_catalog.dart";
import "package:al_furkan/src/screen/setup/cubit/resources_progress_cubit_cubit.dart";
import "package:al_furkan/src/screen/setup/cubit/resources_progress_cubit_state.dart";
import "package:al_furkan/src/utils/quran_resources/quran_mutashabihat_function.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";

class MutashabihatResourcesView extends StatefulWidget {
  const MutashabihatResourcesView({super.key});

  @override
  State<MutashabihatResourcesView> createState() =>
      _MutashabihatResourcesViewState();
}

class _MutashabihatResourcesViewState
    extends State<MutashabihatResourcesView> {
  List<MutashabihatBookModel> _allBooks = [];
  List<MutashabihatBookModel> _selectedBooks = [];
  List<MutashabihatBookModel> _downloadedBooks = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final selected =
        await QuranMutashabihatFunction.getMutashabihatSelections() ?? [];
    final downloaded =
        QuranMutashabihatFunction.getDownloadedMutashabihatBooks();

    final allBooks = <MutashabihatBookModel>[];
    mutashabihatResources.forEach((_, books) {
      for (final book in books) {
        allBooks.add(MutashabihatBookModel.fromMap(book));
      }
    });

    if (!mounted) return;
    setState(() {
      _allBooks = allBooks;
      _selectedBooks = selected;
      _downloadedBooks = downloaded;
    });
  }

  bool _isSelected(MutashabihatBookModel book) {
    return _selectedBooks.any((item) => item.fullPath == book.fullPath);
  }

  bool _isDownloaded(MutashabihatBookModel book) {
    return _downloadedBooks.any((item) => item.fullPath == book.fullPath);
  }

  Future<void> _toggleSelection(
    MutashabihatBookModel book,
    bool selected,
  ) async {
    if (!selected) return;
    await QuranMutashabihatFunction.setMutashabihatSelection(book);
    await _loadData();
  }

  Future<void> _downloadBook(MutashabihatBookModel book) async {
    final ok = await QuranMutashabihatFunction.downloadResources(
      context: context,
      mutashabihatBook: book,
    );
    if (ok) {
      await QuranMutashabihatFunction.setMutashabihatSelection(book);
    }
    await _loadData();
  }

  Future<void> _deleteBook(MutashabihatBookModel book) async {
    final confirmed = await confirmDeleteResourceDialog(
      context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1E1E1E)
          : Colors.white,
      title: UiL10n.t(context, "حذف المورد"),
      content: UiL10n.fmt(
        context,
        "سيتم حذف {name} من الجهاز.",
        {"name": book.name},
      ),
    );

    if (!confirmed) return;
    await QuranMutashabihatFunction.removeFromListAlreadyDownloaded(book);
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
        subtitle: book.description.isNotEmpty ? book.description : null,
        badges: downloaded
            ? []
            : [
                UiL10n.fmt(context, "{count} مدخل", {"count": book.totalEntries}),
              ],
        isDownloaded: downloaded,
        isActive: _isSelected(book),
        isBusy: busy,
        progress: resourceBusyProgress(state, book.fullPath),
        sizeBytes: downloaded
            ? QuranMutashabihatFunction.getDownloadedMutashabihatSizeBytes(
                book.fullPath,
              )
            : null,
        onLoadSize: downloaded
            ? null
            : () => QuranMutashabihatFunction.getRemoteBookSizeBytes(book),
        transferredBytes:
            busy ? state.transferredBytesMap[book.fullPath] : null,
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
          title: UiL10n.t(context, "إدارة المتشابهات"),
          description: UiL10n.zhEnabled
              ? "收录 3,185 节在词句、语义或语境上相似的经文对照。"
              : "آيات متشابهة في اللفظ أو المعنى أو السياق.",
          emptyMessage: UiL10n.t(context, "لا توجد متشابهات."),
          activationBehavior: ResourceActivationBehavior.single,
          items: _buildItems(state),
          onRefresh: _loadData,
        );
      },
    );
  }
}
