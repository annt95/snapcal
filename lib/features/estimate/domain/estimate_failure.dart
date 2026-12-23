enum EstimateFailureKind {
  /// No connection to the proxy.
  network,

  /// The proxy or the model took too long.
  timeout,

  /// The model says the photo is not food, or the photo was blocked or not
  /// recognised.
  notFood,

  /// No scans left (free daily limit now, server quota in Phase 3).
  quota,

  /// Play Integrity could not vouch for this install or device.
  integrity,

  /// Any other proxy failure or a response the app cannot trust.
  server,

  /// This build has no estimator (release builds before the proxy ships).
  unavailable,
}

class EstimateFailure implements Exception {
  const EstimateFailure(this.kind);

  final EstimateFailureKind kind;

  @override
  String toString() => 'EstimateFailure($kind)';
}
