import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/session.dart';
import '../format.dart';
import 'empty_state.dart';
import 'notice.dart';

/// Body of a data page: shows the saved data at once, then loads fresh data, again on resume and on pull.
/// Give it a new [key] when [load] fetches something else (another month or view).
class DataView<T> extends StatefulWidget {
  const DataView({super.key, required this.session, required this.load, required this.builder});

  final Session session;
  final Future<T> Function(Fetch get) load;
  final Widget Function(BuildContext context, T data) builder;

  @override
  State<DataView<T>> createState() => _DataViewState<T>();
}

class _DataViewState<T> extends State<DataView<T>> {
  T? _data;
  DateTime? _updated;
  String? _error;
  bool _offline = false;
  // A lost connection takes seconds to notice: until then, saved data must not look current.
  bool _slow = false;
  Future<void>? _running;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resume);
    _run(() async {
      await _showSaved();
      await _fetch();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) => _running ??= task().whenComplete(() => _running = null);

  Future<void> _refresh() => _run(_fetch);

  // A request from before the pause may still fail, for example because the VPN was off: ask again after it.
  Future<void> _resume() async {
    await _running;
    await _refresh();
  }

  Future<void> _showSaved() async {
    DateTime? oldest;
    try {
      final data = await widget.load((path) async {
        final hit = await widget.session.saved(path);
        if (hit == null) throw StateError('Not saved');
        if (oldest == null || hit.savedAt.isBefore(oldest!)) oldest = hit.savedAt;
        return hit.data;
      });
      if (!mounted || oldest == null) return;
      setState(() {
        _data = data;
        _updated = oldest;
      });
    } catch (_) {
      // Missing or unreadable saved data: wait for the server.
    }
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    T? data;
    String? error;
    var offline = false;
    final slow = Timer(const Duration(seconds: 1), () {
      if (mounted) setState(() => _slow = true);
    });
    try {
      data = await widget.load(widget.session.get);
    } on ApiException catch (e) {
      offline = e.kind == ApiErrorKind.unreachable;
      error = offline ? 'Offline' : 'The server refused the request. Try again later.';
    } catch (_) {
      error = 'The server sent data this app does not understand. The app may need an update.';
    }
    slow.cancel();
    if (!mounted) return;
    setState(() {
      _slow = false;
      if (error == null) {
        _data = data;
        _updated = DateTime.now();
      }
      _error = error;
      _offline = offline;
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
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (data == null)
            Center(
              child: EmptyStateCard(
                icon: LucideIcons.serverOff,
                title: 'Could not load data',
                description: _offline
                    ? 'Cannot reach the server, and this page has no saved data yet. Check your Wi-Fi or VPN.'
                    : error!,
                actionText: 'Try again',
                onAction: _refresh,
              ),
            )
          else ...[
            if (error != null || _slow)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Notice(
                  icon: error == null ? LucideIcons.refreshCw : LucideIcons.serverOff,
                  text: '${error ?? 'Connecting'} · Updated ${formatUpdated(_updated!)}',
                ),
              ),
            widget.builder(context, data),
          ],
        ],
      ),
    );
  }
}
