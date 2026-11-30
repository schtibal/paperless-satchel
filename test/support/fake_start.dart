import 'package:paperless_satchel/core/accounts/start_state.dart';

/// Has the state that a test gives it.
class FakeStart extends StartNotifier {
  FakeStart([this._initial = const StartLoading()]);

  final StartState _initial;
  int retries = 0;

  @override
  StartState build() => _initial;

  void become(StartState value) => state = value;

  @override
  void retry() => retries++;
}
