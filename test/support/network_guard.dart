import 'dart:io';

/// Thrown when a test tries to use the network.
class NetworkBlockedError extends Error {
  NetworkBlockedError(this.target);

  final String target;

  @override
  String toString() =>
      'Tests must not use the network, but one tried to reach $target. '
      'Use a fake, or put it in contract_test/.';
}

/// Blocks HTTP, sockets and local servers. Returns a function that restores
/// the previous state.
///
/// Dart cannot intercept RawSocket or SecureSocket. An architecture test bans
/// those in lib/ instead.
void Function() installNetworkGuard() {
  final previousHttp = HttpOverrides.current;
  final previousIo = IOOverrides.current;
  HttpOverrides.global = _BlockedHttp();
  IOOverrides.global = _BlockedSockets();
  return () {
    HttpOverrides.global = previousHttp;
    IOOverrides.global = previousIo;
  };
}

class _BlockedHttp extends HttpOverrides {
  // Creating a client is harmless and some packages do it early, so only
  // connecting fails.
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..connectionFactory = (url, proxyHost, proxyPort) =>
          Future.error(NetworkBlockedError('$url'), StackTrace.current);
  }
}

final class _BlockedSockets extends IOOverrides {
  @override
  Future<Socket> socketConnect(
    dynamic host,
    int port, {
    dynamic sourceAddress,
    int sourcePort = 0,
    Duration? timeout,
  }) {
    throw NetworkBlockedError('$host:$port');
  }

  @override
  Future<ConnectionTask<Socket>> socketStartConnect(
    dynamic host,
    int port, {
    dynamic sourceAddress,
    int sourcePort = 0,
  }) {
    throw NetworkBlockedError('$host:$port');
  }

  @override
  Future<ServerSocket> serverSocketBind(
    dynamic address,
    int port, {
    int backlog = 0,
    bool v6Only = false,
    bool shared = false,
  }) {
    throw NetworkBlockedError('a local server on $address:$port');
  }
}
