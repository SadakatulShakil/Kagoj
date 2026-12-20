import '../error/app_exception.dart';

/// What a screen is currently showing. Controllers expose
/// `Rx<ViewState<T>>`; pages render it with `AsyncStateBuilder`.
sealed class ViewState<T> {
  const ViewState();

  const factory ViewState.loading() = LoadingState<T>;
  const factory ViewState.empty() = EmptyState<T>;
  const factory ViewState.offline() = OfflineState<T>;
  const factory ViewState.error(AppException error) = ErrorState<T>;
  const factory ViewState.data(T value) = DataState<T>;

  /// Data, or empty when [isEmpty] says so (default: empty Iterable/Map).
  factory ViewState.fromValue(T value, {bool Function(T value)? isEmpty}) {
    final empty =
        isEmpty?.call(value) ??
        switch (value) {
          final Iterable<Object?> it => it.isEmpty,
          final Map<Object?, Object?> m => m.isEmpty,
          null => true,
          _ => false,
        };
    return empty ? EmptyState<T>() : DataState<T>(value);
  }

  T? get valueOrNull => switch (this) {
    DataState(:final value) => value,
    _ => null,
  };

  bool get isLoading => this is LoadingState<T>;
}

final class LoadingState<T> extends ViewState<T> {
  const LoadingState();
}

final class EmptyState<T> extends ViewState<T> {
  const EmptyState();
}

final class OfflineState<T> extends ViewState<T> {
  const OfflineState();
}

final class ErrorState<T> extends ViewState<T> {
  const ErrorState(this.error);
  final AppException error;
}

final class DataState<T> extends ViewState<T> {
  const DataState(this.value);
  final T value;
}
