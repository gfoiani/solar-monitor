/// Remembers, even after the app is closed, that SolarEdge refused these credentials.
/// Android closes apps often: without it every start would send the wrong password again.
abstract interface class RejectionMemory {
  Future<bool> isRejected();
  Future<void> remember();
}
