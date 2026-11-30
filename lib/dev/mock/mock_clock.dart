import '../../core/clock.dart';
import 'mock_server_controls.dart';

final class MockClock implements Clock {
  const MockClock(this._base, this._controls);

  final Clock _base;
  final MockServerControls _controls;

  @override
  DateTime now() => _base.now().add(_controls.clockOffset);
}
