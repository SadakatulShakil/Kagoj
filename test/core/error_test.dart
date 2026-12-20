import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/error/result.dart';
import 'package:kagoj/core/localization/app_translations.dart';

void main() {
  group('AppException.from', () {
    test('maps platform errors to typed exceptions', () {
      expect(
        AppException.from(const SocketException('x')),
        isA<NetworkException>(),
      );
      expect(AppException.from(TimeoutException('x')), isA<NetworkException>());
      expect(
        AppException.from(const FileSystemException('x')),
        isA<StorageException>(),
      );
      expect(
        AppException.from(const FormatException('x')),
        isA<InvalidAiResponseException>(),
      );
      expect(AppException.from(StateError('x')), isA<UnknownException>());
    });

    test('passes AppExceptions through and keeps the cause', () {
      const original = QuotaExceededException(isUserQuota: true);
      expect(identical(AppException.from(original), original), isTrue);
      final err = StateError('boom');
      expect(AppException.from(err).cause, same(err));
    });

    test('retryability matches queue semantics', () {
      expect(const OfflineException().isRetryable, isTrue);
      expect(const QuotaExceededException().isRetryable, isTrue);
      expect(const InvalidAiResponseException().isRetryable, isTrue);
      expect(const AiSafetyBlockedException().isRetryable, isFalse);
      expect(const StorageException().isRetryable, isFalse);
    });

    test('every message key is translated in bn and en', () {
      const all = <AppException>[
        OfflineException(),
        NetworkException(),
        QuotaExceededException(),
        QuotaExceededException(isUserQuota: true),
        AiSafetyBlockedException(),
        InvalidAiResponseException(),
        AiDisabledException(),
        StorageException(),
        DatabaseException(),
        PermissionException(),
        PermissionException(permanentlyDenied: true),
        UnknownException(),
      ];
      for (final e in all) {
        expect(
          AppTranslations.bnStrings,
          contains(e.messageKey),
          reason: e.messageKey,
        );
        expect(
          AppTranslations.enStrings,
          contains(e.messageKey),
          reason: e.messageKey,
        );
      }
    });
  });

  group('Result', () {
    test('guard captures success and failure', () async {
      final ok = await Result.guard(() async => 42);
      expect(ok, const Success(42));
      expect(ok.valueOrNull, 42);

      final bad = await Result.guard<int>(
        () async => throw const SocketException('down'),
      );
      expect(bad.isFailure, isTrue);
      expect(bad.errorOrNull, isA<NetworkException>());
      expect(() => bad.getOrThrow(), throwsA(isA<NetworkException>()));
    });

    test('map / flatMap / when', () async {
      const Result<int> ok = Success(2);
      expect(ok.map((v) => v * 10).valueOrNull, 20);
      final chained = await ok.flatMap((v) async => Result.success('$v!'));
      expect(chained.valueOrNull, '2!');

      const Result<int> bad = Failure(OfflineException());
      expect(bad.map((v) => v * 10).errorOrNull, isA<OfflineException>());
      expect(
        bad.when(success: (_) => 'ok', failure: (e) => e.messageKey),
        'error.offline',
      );
    });

    test('guardSync', () {
      expect(Result.guardSync(() => 'x').valueOrNull, 'x');
      expect(
        Result.guardSync<int>(() => throw StateError('x')).isFailure,
        isTrue,
      );
    });
  });
}
