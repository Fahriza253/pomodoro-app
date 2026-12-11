import 'package:pomodoro_app/application/timer/session_runtime_context.dart';
import 'package:pomodoro_app/data/repositories/session_repository.dart';
import 'package:pomodoro_app/domain/common/app_error.dart';
import 'package:pomodoro_app/domain/common/enums.dart';

/// Cross-checks in-memory timer state and durable active Session rows.
///
/// Single seam for "is the timer holding a Session?" used by lifecycle start
/// guards and Tag mutation blocks.
class TimerOccupancy {
  TimerOccupancy({
    required this._context,
    required this._currentPhase,
    required this._sessionRepository,
  });

  final SessionRuntimeContext _context;
  final EnginePhase Function() _currentPhase;
  final SessionRepository _sessionRepository;

  static const _activeSessionMessage =
      'Sesi timer sedang berjalan. Selesaikan atau hentikan dulu.';

  static const _noActiveSessionMessage = 'Tidak ada sesi aktif.';

  String? get activeSessionId => _context.sessionId;

  String? get activeTagId => _context.tagId;

  /// Runtime Session id bound, or engine outside idle / session-complete.
  bool get isOccupiedInMemory {
    if (_context.hasActiveSession) {
      return true;
    }
    final phase = _currentPhase();
    return phase != EnginePhase.idle && phase != EnginePhase.sessionComplete;
  }

  /// Runtime or durable active Session row.
  Future<bool> isTimerOccupied() async {
    if (isOccupiedInMemory) {
      return true;
    }
    return await _sessionRepository.getActiveSession() != null;
  }

  Future<void> guardVacant() async {
    if (isOccupiedInMemory) {
      throw const ConflictError(
        code: 'TIMER_ACTIVE_SESSION',
        message: _activeSessionMessage,
      );
    }
    final durable = await _sessionRepository.getActiveSession();
    if (durable != null) {
      throw const ConflictError(
        code: 'TIMER_ACTIVE_SESSION',
        message: _activeSessionMessage,
      );
    }
  }

  Future<void> guardEngaged() async {
    if (_context.sessionId == null && _currentPhase() == EnginePhase.idle) {
      throw const ConflictError(
        code: 'TIMER_NO_ACTIVE_SESSION',
        message: _noActiveSessionMessage,
      );
    }
  }
}