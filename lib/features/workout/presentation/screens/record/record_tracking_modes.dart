const String kOutdoorMode = 'outdoor';
const String kIndoorMode = 'indoor';
const String kAutoTrackingMode = 'auto';

bool requiresGpsTracking(String activityType) => const {
  'running',
  'walking',
  'cycling',
}.contains(activityType.toLowerCase());
