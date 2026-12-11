import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:geolocator/geolocator.dart';

/// Raw GPS capture ownership for a single recording.
/// Admission, filtering and local persistence remain separate.
final class RecordGpsEvidence {
  final List<Position> _rawPositions = [];
  int _sequence = 0;
  StreamingTrajectoryPreprocessor? _streamingProcessor;

  int get count => _rawPositions.length;
  int nextSequence() => _sequence++;
  void append(Position position) => _rawPositions.add(position);
  List<Position> snapshot() => List<Position>.unmodifiable(_rawPositions);

  bool get hasStreamingProcessor => _streamingProcessor != null;

  void installStreamingProcessor(StreamingTrajectoryPreprocessor processor) {
    _streamingProcessor = processor;
  }

  ProcessedTrajectoryPoint? process(TrajectoryRawSample sample) =>
      _streamingProcessor?.processSample(sample);

  void resetStreamingProcessor() => _streamingProcessor?.reset();

  void reset() {
    _rawPositions.clear();
    _sequence = 0;
    _streamingProcessor?.reset();
    _streamingProcessor = null;
  }
}
