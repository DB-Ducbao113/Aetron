import 'package:supabase_flutter/supabase_flutter.dart' show Session;

final class DataView {
  const DataView(this.ownerId, this.session, this.revision, this.ownerSegment);
  final String ownerId;
  final Session session;
  final int revision;
  final int ownerSegment;
}

abstract interface class DataViewSampler {
  DataView? sample(String featureOwner);
  bool accepts(DataView captured, String featureOwner, {String? entityOwner});
  void onSdkEvent();
}

final class LiveDataViewSampler implements DataViewSampler {
  LiveDataViewSampler(this._session, this._owner);
  final Session? Function() _session;
  final String? Function() _owner;
  Session? _observedSession;
  String? _observedOwner;
  int _revision = 0;
  int _ownerSegment = 0;

  void _observe(Session? session, String? owner) {
    if (!identical(_observedSession, session)) {
      _observedSession = session;
      _revision++;
    }
    if (_observedOwner != owner) {
      _observedOwner = owner;
      _ownerSegment++;
    }
  }

  @override
  DataView? sample(String featureOwner) {
    final session = _session();
    final owner = _owner();
    _observe(session, owner);
    if (session == null || owner == null || owner != featureOwner ||
        session.user.id != owner) {
      return null;
    }
    return DataView(owner, session, _revision, _ownerSegment);
  }

  @override
  bool accepts(DataView captured, String featureOwner, {String? entityOwner}) {
    final current = sample(featureOwner);
    return current != null && current.ownerId == captured.ownerId &&
        identical(current.session, captured.session) &&
        current.revision == captured.revision &&
        current.ownerSegment == captured.ownerSegment &&
        (entityOwner == null || entityOwner == current.ownerId);
  }

  @override
  void onSdkEvent() => _observe(_session(), _owner());
}
