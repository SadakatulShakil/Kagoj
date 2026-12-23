import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../ai/worker_ai_provider.dart';

/// This month's use of one quota.
@immutable
class QuotaUse {
  const QuotaUse({required this.used, required this.limit});

  final int used;
  final int limit;

  static QuotaUse? fromJson(Object? json) => json is Map
      ? QuotaUse(
          used: (json['used'] as num?)?.toInt() ?? 0,
          limit: (json['limit'] as num?)?.toInt() ?? 0,
        )
      : null;
}

/// The user's plan as the Worker sees it (D1 is the source of truth).
@immutable
class PremiumStatus {
  const PremiumStatus({
    required this.premium,
    this.premiumUntil,
    this.productId,
    this.autoRenewing = false,
    this.state,
    this.reads,
    this.asks,
  });

  final bool premium;
  final DateTime? premiumUntil;
  final String? productId;
  final bool autoRenewing;

  /// Google's subscription state (verify only), e.g. `..._EXPIRED`.
  final String? state;
  final QuotaUse? reads;
  final QuotaUse? asks;

  factory PremiumStatus.fromJson(Map<String, dynamic> json) => PremiumStatus(
    premium: json['premium'] == true,
    premiumUntil: json['premiumUntil'] is String
        ? DateTime.tryParse(json['premiumUntil'] as String)?.toLocal()
        : null,
    productId: json['productId'] as String?,
    autoRenewing: json['autoRenewing'] == true,
    state: json['state'] as String?,
    reads: QuotaUse.fromJson(json['reads']),
    asks: QuotaUse.fromJson(json['asks']),
  );
}

/// The Worker's premium endpoints (`/v1/premium/*`). Errors are the usual
/// `AppException`s, plus `PurchaseInvalidException`.
abstract interface class PremiumApi {
  Future<PremiumStatus> verify({
    required String productId,
    required String purchaseToken,
  });

  Future<PremiumStatus> status();
}

class WorkerPremiumApi implements PremiumApi {
  WorkerPremiumApi(this._worker);

  final WorkerAiProvider _worker;

  @override
  Future<PremiumStatus> verify({
    required String productId,
    required String purchaseToken,
  }) => _worker.call(
    '/v1/premium/verify',
    jsonEncode({
      'platform': 'android',
      'productId': productId,
      'purchaseToken': purchaseToken,
    }),
    PremiumStatus.fromJson,
    requireAi: false,
  );

  @override
  Future<PremiumStatus> status() => _worker.call(
    '/v1/premium/status',
    null,
    PremiumStatus.fromJson,
    requireAi: false,
  );
}
