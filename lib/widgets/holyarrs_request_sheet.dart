import '../i18n/strings.g.dart';
import 'package:flutter/material.dart';

import '../media/media_kind.dart';
import '../services/catalog/holyarrs_catalog_source.dart';
import '../services/holyarrs/holyarrs_client.dart';
import '../utils/dialogs.dart';
import '../utils/snackbar_helper.dart';

/// Ask HolyArrs for a movie, or a show (whole show or new seasons only),
/// showing the person's weekly allowance.
Future<void> showHolyArrsRequestSheet(
  BuildContext context, {
  required HolyArrsCatalogSource source,
  required MediaKind kind,
  required int tmdbId,
  required String title,
}) async {
  final requested = await showScopedDialog<bool>(
    context: context,
    builder: (context) => _HolyArrsRequestDialog(source: source, kind: kind, tmdbId: tmdbId, title: title),
  );
  if (requested == true && context.mounted) {
    showSuccessSnackBar(context, t.jellyfinPlus.holyarrs.requested(title: title));
  }
}

class _HolyArrsRequestDialog extends StatefulWidget {
  const _HolyArrsRequestDialog({required this.source, required this.kind, required this.tmdbId, required this.title});

  final HolyArrsCatalogSource source;
  final MediaKind kind;
  final int tmdbId;
  final String title;

  @override
  State<_HolyArrsRequestDialog> createState() => _HolyArrsRequestDialogState();
}

class _HolyArrsRequestDialogState extends State<_HolyArrsRequestDialog> {
  bool get _isShow => widget.kind == MediaKind.show;
  var _newSeasonsOnly = false;
  var _busy = false;
  String? _error;
  String? _allowance;

  /// HolyArrs has its Requests part switched off, so asking cannot work.
  var _requestsOff = false;
  final _cancelFocus = FocusNode(debugLabel: 'holyarrs-request-cancel');

  @override
  void dispose() {
    _cancelFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadAllowance();
  }

  Future<void> _loadAllowance() async {
    try {
      final limit = await widget.source.client.askLimit();
      final left = limit?.leftFor(isShow: _isShow);
      if (!mounted) return;
      setState(() {
        _allowance = left == null
            ? t.jellyfinPlus.holyarrs.noWeeklyLimit
            : '$left ${_isShow ? 'show' : 'movie'} request${left == 1 ? '' : 's'} left this week';
      });
    } on HolyArrsException catch (e) {
      if (mounted) setState(() => _applyError(e));
    } catch (_) {
      // The allowance is informational; asking still reports a refusal.
    }
  }

  void _applyError(HolyArrsException e) {
    _requestsOff = e.isPartOff;
    _error = e.isPartOff ? t.jellyfinPlus.holyarrs.requestsOff : e.message;
    // The focused Request button is about to be disabled; keep the remote
    // on something it can press.
    if (_requestsOff) WidgetsBinding.instance.addPostFrameCallback((_) => _cancelFocus.requestFocus());
  }

  Future<void> _request() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.source.client.ask(tmdbId: widget.tmdbId, isShow: _isShow, futureOnly: _newSeasonsOnly);
      if (mounted) Navigator.of(context).pop(true);
    } on HolyArrsException catch (e) {
      if (mounted) setState(() => _applyError(e));
    } catch (e) {
      if (mounted) setState(() => _error = t.jellyfinPlus.holyarrs.couldNotReach(error: '$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(t.jellyfinPlus.holyarrs.requestTitle(title: widget.title)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isShow)
            RadioGroup<bool>(
              groupValue: _newSeasonsOnly,
              onChanged: (v) {
                if (!_busy) setState(() => _newSeasonsOnly = v ?? false);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<bool>(value: false, title: Text(t.jellyfinPlus.holyarrs.wholeShow)),
                  RadioListTile<bool>(
                    value: true,
                    title: Text(t.jellyfinPlus.holyarrs.newSeasonsOnly),
                    subtitle: Text(t.jellyfinPlus.holyarrs.newSeasonsOnlyDescription),
                  ),
                ],
              ),
            ),
          if (_allowance != null) Text(_allowance!, style: theme.textTheme.bodySmall),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
        ],
      ),
      actions: [
        TextButton(
          focusNode: _cancelFocus,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(t.jellyfinPlus.holyarrs.cancel),
        ),
        FilledButton(
          autofocus: !_requestsOff,
          onPressed: _busy || _requestsOff ? null : _request,
          child: Text(t.jellyfinPlus.holyarrs.request),
        ),
      ],
    );
  }
}
