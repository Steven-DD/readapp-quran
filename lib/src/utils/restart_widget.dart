import "package:flutter/material.dart";

/// Rebuilds the whole app subtree (providers, cubits, locale) on demand.
///
/// `builder` must be idempotent: it re-runs the bootstrap (Hive boxes are
/// already open, DI re-registers, preinstalled seeds skip existing boxes),
/// and reads the saved language from preferences so a language change is
/// fully applied without killing the process.
class RestartWidget extends StatefulWidget {
  const RestartWidget({super.key, required this.builder});

  final Future<Widget> Function() builder;

  /// Re-runs [builder] and swaps the app subtree.
  static void restartApp(BuildContext context) {
    final _RestartWidgetState? state =
        context.findAncestorStateOfType<_RestartWidgetState>();
    state?.restart();
  }

  @override
  State<RestartWidget> createState() => _RestartWidgetState();
}

class _RestartWidgetState extends State<RestartWidget> {
  Key _key = UniqueKey();
  Widget? _child;

  @override
  void initState() {
    super.initState();
    _rebuild();
  }

  Future<void> restart() async {
    setState(() => _child = null);
    await _rebuild();
  }

  Future<void> _rebuild() async {
    try {
      final Widget child = await widget.builder();
      if (!mounted) return;
      setState(() {
        _key = UniqueKey();
        _child = child;
      });
    } catch (_) {
      if (mounted) setState(() {}); // stay on splash; error handler logs it
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_child == null) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    return KeyedSubtree(key: _key, child: _child!);
  }
}
