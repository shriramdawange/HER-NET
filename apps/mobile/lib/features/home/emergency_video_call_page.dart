import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/app_theme.dart';
import '../../data/hernet_repository.dart';

/// A participant can enter only after the server verifies their relationship
/// to the active incident. The room name is never constructed from an
/// untrusted notification payload on the client.
class EmergencyVideoCallPage extends StatefulWidget {
  const EmergencyVideoCallPage({
    required this.incidentId,
    super.key,
  });

  final String incidentId;

  @override
  State<EmergencyVideoCallPage> createState() => _EmergencyVideoCallPageState();
}

class _EmergencyVideoCallPageState extends State<EmergencyVideoCallPage> {
  final _repository = HerNetRepository();
  InAppWebViewController? _webView;
  String? _roomName;
  String? _error;
  bool _loading = true;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    unawaited(_prepareCall());
  }

  Future<void> _prepareCall() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final room = await _repository.getEmergencyVideoRoom(widget.incidentId);
      if (!mounted) return;
      setState(() {
        _roomName = room;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<PermissionResponse> _handleMediaPermission(
    InAppWebViewController controller,
    PermissionRequest request,
  ) async {
    final grantedResources = <PermissionResourceType>[];
    final asksForCombined = request.resources.contains(
      PermissionResourceType.CAMERA_AND_MICROPHONE,
    );

    if (asksForCombined) {
      final camera = await Permission.camera.request();
      final microphone = await Permission.microphone.request();
      if (camera.isGranted && microphone.isGranted) {
        grantedResources.add(PermissionResourceType.CAMERA_AND_MICROPHONE);
      }
    } else {
      if (request.resources.contains(PermissionResourceType.CAMERA)) {
        final camera = await Permission.camera.request();
        if (camera.isGranted) {
          grantedResources.add(PermissionResourceType.CAMERA);
        }
      }
      if (request.resources.contains(PermissionResourceType.MICROPHONE)) {
        final microphone = await Permission.microphone.request();
        if (microphone.isGranted) {
          grantedResources.add(PermissionResourceType.MICROPHONE);
        }
      }
    }

    return PermissionResponse(
      resources: grantedResources,
      action: grantedResources.isEmpty
          ? PermissionResponseAction.DENY
          : PermissionResponseAction.GRANT,
    );
  }

  Future<void> _leaveCall() async {
    try {
      await _webView?.evaluateJavascript(
        source: "if (window.APP && window.APP.conference) window.APP.conference.hangup();",
      );
    } catch (_) {
      // Closing the WebView still ends this participant's local session.
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final room = _roomName;
    return PopScope(
      canPop: room == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && room != null) unawaited(_leaveCall());
      },
      child: Scaffold(
        backgroundColor: AppTheme.ink,
        appBar: AppBar(
          backgroundColor: AppTheme.ink,
          foregroundColor: Colors.white,
          title: const Text('Emergency video call'),
          actions: [
            IconButton(
              tooltip: 'End call',
              onPressed: _leaveCall,
              icon: const Icon(Icons.call_end_rounded, color: Colors.redAccent),
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: AppTheme.brand),
                )
              : _error != null
                  ? _CallError(message: _error!, onRetry: _prepareCall)
                  : room == null
                      ? const _CallError(message: 'The call room could not be opened.')
                      : Column(
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              color: AppTheme.ink,
                              child: const Text(
                                'Share only what is necessary. This call uses Jitsi Meet. HER-NET does not record the call.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            Expanded(
                              child: InAppWebView(
                                initialUrlRequest: URLRequest(
                                  url: WebUri(
                                    'https://meet.jit.si/$room#config.prejoinPageEnabled=false&config.startWithAudioMuted=false&config.startWithVideoMuted=false&config.disableDeepLinking=true',
                                  ),
                                ),
                                initialSettings: InAppWebViewSettings(
                                  javaScriptEnabled: true,
                                  mediaPlaybackRequiresUserGesture: false,
                                  allowsInlineMediaPlayback: true,
                                  iframeAllow:
                                      'camera; microphone; fullscreen; display-capture; autoplay',
                                  useShouldOverrideUrlLoading: true,
                                  supportZoom: false,
                                ),
                                onWebViewCreated: (controller) {
                                  _webView = controller;
                                },
                                onPermissionRequest: _handleMediaPermission,
                                onLoadStart: (_, __) {
                                  if (mounted) setState(() => _joining = true);
                                },
                                onLoadStop: (_, __) {
                                  if (mounted) setState(() => _joining = false);
                                },
                                onReceivedError: (_, request, error) {
                                  if (request.isForMainFrame == true && mounted) {
                                    setState(() {
                                      _joining = false;
                                      _error = 'Could not connect to the video service. Check your internet connection and retry.';
                                    });
                                  }
                                },
                              ),
                            ),
                            if (_joining)
                              const LinearProgressIndicator(
                                minHeight: 2,
                                color: AppTheme.brand,
                              ),
                          ],
                        ),
        ),
      ),
    );
  }
}

class _CallError extends StatelessWidget {
  const _CallError({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_rounded,
                  color: Colors.white70, size: 48),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onRetry,
                  child: const Text('Try again'),
                ),
              ],
            ],
          ),
        ),
      );
}
