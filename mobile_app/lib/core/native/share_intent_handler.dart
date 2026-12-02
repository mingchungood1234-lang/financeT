import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Captures PDF/CSV statements or TNG QR receipt screenshots shared into FinanceT
/// via iOS Share Extension or Android SEND intent.
class ShareIntentHandler {
  final _sharedFilesController = StreamController<List<SharedMediaFile>>.broadcast();
  StreamSubscription<List<SharedMediaFile>>? _mediaSub;

  Stream<List<SharedMediaFile>> get sharedFilesStream => _sharedFilesController.stream;

  void initialize() {
    // 1. Files shared while app is already in memory
    _mediaSub = ReceiveSharingIntent.instance.getMediaStream().listen((files) {
      if (files.isNotEmpty) {
        _sharedFilesController.add(files);
      }
    });

    // 2. Files shared when app was launched cold from the Share Sheet
    ReceiveSharingIntent.instance.getInitialMedia().then((files) {
      if (files.isNotEmpty) {
        _sharedFilesController.add(files);
        ReceiveSharingIntent.instance.reset();
      }
    });
  }

  void dispose() {
    _mediaSub?.cancel();
    _sharedFilesController.close();
  }
}

final shareIntentHandlerProvider = Provider<ShareIntentHandler>((ref) {
  final handler = ShareIntentHandler();
  ref.onDispose(handler.dispose);
  return handler;
});
