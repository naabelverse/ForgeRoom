import 'package:web/web.dart' as web;

/// Drops ?payment=… from the address bar, so a reload doesn't show the result again.
void clearUrlQuery() => web.window.history.replaceState(null, '', web.window.location.pathname);
