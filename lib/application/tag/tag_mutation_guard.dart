import 'package:pomodoro_app/application/timer/timer_occupancy.dart';
import 'package:pomodoro_app/domain/common/app_error.dart';

/// BR-TAG-005 — one policy for whether Tag CRUD / config persist may run.
class TagMutationGuard {
  TagMutationGuard({required this._timerOccupancy});

  final TimerOccupancy _timerOccupancy;

  static const ConflictError blockedError = ConflictError(
    code: 'TAG_EDIT_BLOCKED_ACTIVE',
    message: 'Tidak dapat mengubah tag saat sesi aktif.',
  );

  /// Runtime occupancy only; [isBlocked] also checks durable active Session rows.
  bool get isBlockedInMemory => _timerOccupancy.isOccupiedInMemory;

  Future<bool> isBlocked() => _timerOccupancy.isTimerOccupied();

  Future<AppError?> violationIfBlocked() async {
    if (await isBlocked()) {
      return blockedError;
    }
    return null;
  }
}