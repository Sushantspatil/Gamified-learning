import '../models/spin_result_model.dart';
import '../models/spin_wheel_segment_model.dart';

/// Implemented by [SpinWheelRemoteDatasource]: the server picks and pays the
/// prize, never the UI. The spin wheel screen does not use it yet.
abstract class SpinWheelDatasource {
  Future<List<SpinWheelSegmentModel>> getSegments();

  Future<bool> isSpinAvailable(String userId);

  Future<SpinResultModel> spin(String userId);
}
