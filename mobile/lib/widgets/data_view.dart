import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/session.dart';
import 'empty_state.dart';
import 'notice.dart';

/// Body of a data page: loads, shows loading and error states, and reloads on pull.
/// Give it a new [key] when [load] fetches something else (another month or view).
class DataView<T> extends StatefulWidget {
  const DataView({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  @override
  State<DataView<T>> createState() => _DataViewState<T>();
}

class _DataViewState<T> extends State<DataView<T>> {
  T? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    T? data;
    String? error;
    try {
      data = await widget.load();
    } on ApiException catch (e) {
      error = e.kind == ApiErrorKind.unreachable
          ? 'Cannot reach the server. Check your Wi-Fi or VPN.'
          : 'The server refused the request. Try again later.';
    } catch (_) {
      error = 'The server sent data this app does not understand. The app may need an update.';
    }
    if (!mounted) return;
    setState(() {
      _data = data ?? _data;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final error = _error;
    if (data == null && error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (data == null)
            Center(
              child: EmptyStateCard(
                icon: LucideIcons.serverOff,
                title: 'Could not load data',
                description: error!,
                actionText: 'Try again',
                onAction: _load,
              ),
            )
          else ...[
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Notice(icon: LucideIcons.serverOff, text: error),
              ),
            widget.builder(context, data),
          ],
        ],
      ),
    );
  }
}
