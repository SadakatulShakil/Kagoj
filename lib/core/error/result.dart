import 'app_exception.dart';

/// Outcome of an operation that can fail with an [AppException].
///
/// Repositories return `Result<T>` instead of throwing, so controllers must
/// handle failure explicitly:
/// ```dart
/// final r = await repo.load();
/// r.when(success: (v) => ..., failure: (e) => ...);
/// ```
sealed class Result<T> {
  const Result();

  const factory Result.success(T value) = Success<T>;
  const factory Result.failure(AppException error) = Failure<T>;

  /// Runs [body] and captures any thrown error as a [Failure].
  static Future<Result<T>> guard<T>(Future<T> Function() body) async {
    try {
      return Success(await body());
    } catch (e, s) {
      return Failure(AppException.from(e, s));
    }
  }

  /// Synchronous variant of [guard].
  static Result<T> guardSync<T>(T Function() body) {
    try {
      return Success(body());
    } catch (e, s) {
      return Failure(AppException.from(e, s));
    }
  }

  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;

  T? get valueOrNull => switch (this) {
    Success(:final value) => value,
    Failure() => null,
  };

  AppException? get errorOrNull => switch (this) {
    Success() => null,
    Failure(:final error) => error,
  };

  R when<R>({
    required R Function(T value) success,
    required R Function(AppException error) failure,
  }) => switch (this) {
    Success(:final value) => success(value),
    Failure(:final error) => failure(error),
  };

  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Success(:final value) => Success(transform(value)),
    Failure(:final error) => Failure(error),
  };

  Future<Result<R>> flatMap<R>(
    Future<Result<R>> Function(T value) next,
  ) async => switch (this) {
    Success(:final value) => next(value),
    Failure(:final error) => Failure(error),
  };

  /// Returns the value or throws the contained [AppException].
  T getOrThrow() => switch (this) {
    Success(:final value) => value,
    Failure(:final error) => throw error,
  };
}

final class Success<T> extends Result<T> {
  const Success(this.value);
  final T value;

  @override
  bool operator ==(Object other) => other is Success<T> && other.value == value;
  @override
  int get hashCode => value.hashCode;
  @override
  String toString() => 'Success($value)';
}

final class Failure<T> extends Result<T> {
  const Failure(this.error);
  final AppException error;

  @override
  String toString() => 'Failure($error)';
}
