/// Whether background transfers are allowed right now.
abstract interface class NetworkStatusService {
  /// True on Wi-Fi or Ethernet, false on mobile data or offline.
  Future<bool> isOnUnmeteredNetwork();
}
