import 'package:flutter/foundation.dart';

/// Base class for all view models.
///
/// Guards against `notifyListeners()` being called after the view (and its
/// view model) has been disposed while an async call was still in flight.
abstract class BaseViewModel extends ChangeNotifier {
  bool _disposed = false;

  bool get isDisposed => _disposed;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
