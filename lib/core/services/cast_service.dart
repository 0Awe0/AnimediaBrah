import 'dart:io';

import 'package:flutter_chrome_cast/flutter_chrome_cast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A Cast receiver found on the local network.
class CastDeviceInfo {
  const CastDeviceInfo({required this.id, required this.name});

  final String id;
  final String name;
}

/// A thin seam over the Google Cast SDK so the player stays testable.
abstract interface class CastService {
  bool get isSupported;

  Stream<List<CastDeviceInfo>> get devices;

  Future<void> startDiscovery();

  Future<void> stopDiscovery();

  Future<void> connect(CastDeviceInfo device);

  Future<void> cast(
    Uri url, {
    required String title,
    required String subtitle,
    String? contentType,
  });

  Future<void> stopCasting();
}

/// Google Cast implementation, active on Android and iOS only.
class GoogleCastService implements CastService {
  final Map<String, GoogleCastDevice> _nativeDevices = {};
  bool _ready = false;

  @override
  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  @override
  Stream<List<CastDeviceInfo>> get devices {
    if (!isSupported) {
      return Stream.value(const []);
    }
    return GoogleCastDiscoveryManager.instance.devicesStream.map((list) {
      _nativeDevices
        ..clear()
        ..addEntries(list.map((device) => MapEntry(device.deviceID, device)));
      return [
        for (final device in list)
          CastDeviceInfo(id: device.deviceID, name: device.friendlyName),
      ];
    });
  }

  Future<void> _ensureReady() async {
    if (!isSupported || _ready) {
      return;
    }
    await GoogleCastContext.instance.setSharedInstanceWithOptions(
      GoogleCastOptionsAndroid(
        appId: GoogleCastDiscoveryCriteria.kDefaultApplicationId,
      ),
    );
    _ready = true;
  }

  @override
  Future<void> startDiscovery() async {
    if (!isSupported) {
      return;
    }
    await _ensureReady();
    await GoogleCastDiscoveryManager.instance.startDiscovery(activeScan: true);
  }

  @override
  Future<void> stopDiscovery() async {
    if (!isSupported) {
      return;
    }
    await GoogleCastDiscoveryManager.instance.stopDiscovery();
  }

  @override
  Future<void> connect(CastDeviceInfo device) async {
    final native = _nativeDevices[device.id];
    if (native == null) {
      throw StateError('That Cast device is no longer nearby.');
    }
    await _ensureReady();
    await GoogleCastSessionManager.instance.startSessionWithDevice(native);
  }

  @override
  Future<void> cast(
    Uri url, {
    required String title,
    required String subtitle,
    String? contentType,
  }) async {
    final type = contentType ?? _inferContentType(url);
    await GoogleCastRemoteMediaClient.instance.loadMedia(
      GoogleCastMediaInformation(
        contentId: url.toString(),
        streamType: CastMediaStreamType.buffered,
        contentType: type,
        contentUrl: url,
        metadata: GoogleCastMovieMediaMetadata(
          title: title,
          subtitle: subtitle,
        ),
      ),
    );
  }

  @override
  Future<void> stopCasting() async {
    if (!isSupported) {
      return;
    }
    await GoogleCastSessionManager.instance.endSessionAndStopCasting();
  }

  String _inferContentType(Uri url) {
    final path = url.path.toLowerCase();
    if (path.endsWith('.m3u8')) {
      return 'application/x-mpegURL';
    }
    if (path.endsWith('.mpd')) {
      return 'application/dash+xml';
    }
    if (path.endsWith('.webm')) {
      return 'video/webm';
    }
    return 'video/mp4';
  }
}

final castServiceProvider = Provider<CastService>((ref) => GoogleCastService());
