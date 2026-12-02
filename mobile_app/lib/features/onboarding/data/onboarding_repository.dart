import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/providers.dart';
import '../../../core/network/api_client.dart';

class ForwardingStatus {
  const ForwardingStatus({
    required this.verified,
    required this.inboundEmailAlias,
    required this.bankFilterQuery,
    this.confirmationCode,
  });

  final bool verified;
  final String inboundEmailAlias;
  final String bankFilterQuery;
  final String? confirmationCode;

  factory ForwardingStatus.fromJson(Map<String, dynamic> json) {
    return ForwardingStatus(
      verified: (json['forwardingVerified'] as bool?) ?? false,
      inboundEmailAlias:
          (json['inboundEmailAlias'] as String?) ?? 'u_8921@parse.yourdomain.com',
      bankFilterQuery: (json['bankFilterQuery'] as String?) ??
          ForwardingEndpoints.defaultBankFilterQuery,
      confirmationCode: json['confirmationCode'] as String?,
    );
  }
}

class OnboardingRepository {
  OnboardingRepository(this._dio);

  final Dio _dio;

  Future<ForwardingStatus> fetchForwardingStatus() async {
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/api/v1/onboarding/forwarding-status');
      final status = ForwardingStatus.fromJson(response.data!);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(ApiConfig.prefInboundAlias, status.inboundEmailAlias);
      return status;
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      final cachedAlias =
          prefs.getString(ApiConfig.prefInboundAlias) ?? 'u_8921@parse.yourdomain.com';
      return ForwardingStatus(
        verified: false,
        inboundEmailAlias: cachedAlias,
        bankFilterQuery: ForwardingEndpoints.defaultBankFilterQuery,
      );
    }
  }
}

final onboardingRepositoryProvider = Provider<OnboardingRepository>((ref) {
  return OnboardingRepository(ref.watch(apiClientProvider));
});
