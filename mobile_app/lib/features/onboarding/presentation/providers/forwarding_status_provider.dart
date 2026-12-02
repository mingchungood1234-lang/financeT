import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/onboarding_repository.dart';

/// Polls GET /api/v1/onboarding/forwarding-status every 5 seconds while active
/// so the Setup Wizard automatically flips to a green "Forwarding Connected" badge
/// as soon as Google's verification email is intercepted by the backend.
class ForwardingStatusNotifier extends StateNotifier<AsyncValue<ForwardingStatus>> {
  ForwardingStatusNotifier(this._repo) : super(const AsyncValue.loading()) {
    refresh();
    _startPolling();
  }

  final OnboardingRepository _repo;
  Timer? _timer;

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      final current = state.valueOrNull;
      if (current != null && current.verified) {
        _timer?.cancel();
        return;
      }
      refresh();
    });
  }

  Future<void> refresh() async {
    try {
      final status = await _repo.fetchForwardingStatus();
      if (!mounted) return;
      state = AsyncValue.data(status);
      if (status.verified) {
        _timer?.cancel();
      }
    } catch (e, st) {
      if (!mounted) return;
      state = AsyncValue.error(e, st);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final forwardingStatusProvider =
    StateNotifierProvider.autoDispose<ForwardingStatusNotifier, AsyncValue<ForwardingStatus>>(
  (ref) => ForwardingStatusNotifier(ref.watch(onboardingRepositoryProvider)),
);
