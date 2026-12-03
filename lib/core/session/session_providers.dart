import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ochat_session.dart';

// Transitional owner: existing screens still use OchatSession while feature
// ViewModels are migrated one at a time. Riverpod owns disposal at app exit.
final ochatSessionProvider = ChangeNotifierProvider<OchatSession>(
  (ref) => OchatSession(),
);

typedef SessionIdentity = ({String? serverUrl, String? username, int revision});

SessionIdentity sessionIdentity(OchatSession session) => (
  serverUrl: session.serverUrl,
  username: session.user?.username,
  revision: session.revision,
);

// Only identity changes invalidate feature data. Theme changes and connection
// heartbeats must not restart requests or erase a user's draft.
final sessionIdentityProvider = Provider.autoDispose
    .family<SessionIdentity, OchatSession>((ref, session) {
      final initial = sessionIdentity(session);
      void onChanged() {
        if (sessionIdentity(session) != initial) ref.invalidateSelf();
      }

      session.addListener(onChanged);
      ref.onDispose(() => session.removeListener(onChanged));
      return initial;
    });
