import 'package:connectivity_plus/connectivity_plus.dart';

import '../../domain/services/network_status_service.dart';

/// Checks connectivity through the platform plugin.
class ConnectivityNetworkStatus implements NetworkStatusService {
  ConnectivityNetworkStatus({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<bool> isOnUnmeteredNetwork() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet) ||
          results.contains(ConnectivityResult.vpn);
    } catch (_) {
      // If the platform can't answer, let the download try rather than block.
      return true;
    }
  }
}
