import Testing

/// Suites that need the main thread for themselves. The case reports keep it busy for minutes, and a video cannot start meanwhile.
/// Everything else goes on in parallel.
@Suite(.serialized)
enum OneAtATime {}
