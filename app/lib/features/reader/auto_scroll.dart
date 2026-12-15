/// Why auto-scroll is not running.
enum AutoScrollStop {
  /// The owner stopped it (HUD, Esc, the shortcut).
  user,

  /// The end of the book was reached.
  endOfBook,

  /// No real input (pointer or key) for [AutoScrollState.idleStop]: a forgotten auto-scroll must not invent hours of
  /// reading.
  idle,
}

/// The rules of auto-scroll as a pure value (T733): speed steps, pausing on input, resuming 1.5 s after the last
/// input, holding while the chrome or a sheet is open, and stopping by itself. Every method takes the current time
/// (a monotonic [Duration]) and returns the next state, so the rules are table-testable with no clock and no widgets.
final class AutoScrollState {
  const AutoScrollState._({
    required this.running,
    required this.step,
    required this.touching,
    required this.held,
    required this.resumeAt,
    required this.lastInput,
    required this.stopped,
  });

  /// Not running, at [step] (the persisted speed).
  const AutoScrollState.stopped({int step = defaultStep, AutoScrollStop? why})
    : this._(
        running: false,
        step: step < 0
            ? 0
            : step > _lastStep
            ? _lastStep
            : step,
        touching: false,
        held: false,
        resumeAt: null,
        lastInput: Duration.zero,
        stopped: why,
      );

  /// The speed steps, as multiples of the base speed (about one line every two seconds). Seven of them.
  static const speedSteps = <double>[0.25, 0.5, 0.75, 1, 1.5, 2, 3];

  /// The step a fresh install starts on (1x).
  static const defaultStep = 3;
  static const _lastStep = 6; // speedSteps.length - 1

  /// Scrolling resumes this long after the last input.
  static const resumeDelay = Duration(milliseconds: 1500);

  /// Auto-scroll stops after this long without any real pointer or key input.
  static const idleStop = Duration(minutes: 10);

  final bool running;

  /// Index into [speedSteps].
  final int step;

  /// A pointer is down (touch, mouse, stylus): paused until it is released.
  final bool touching;

  /// The chrome or a sheet is open: paused until it closes.
  final bool held;

  /// While not null, paused until this time (the resume delay after the last input).
  final Duration? resumeAt;

  /// The time of the last real input (or of the start).
  final Duration lastInput;

  /// Why it last stopped; null while running or before the first start.
  final AutoScrollStop? stopped;

  AutoScrollState _copy({
    bool? running,
    int? step,
    bool? touching,
    bool? held,
    Object? resumeAt = _keep,
    Duration? lastInput,
    Object? stopped = _keep,
  }) => AutoScrollState._(
    running: running ?? this.running,
    step: step ?? this.step,
    touching: touching ?? this.touching,
    held: held ?? this.held,
    resumeAt: identical(resumeAt, _keep)
        ? this.resumeAt
        : resumeAt as Duration?,
    lastInput: lastInput ?? this.lastInput,
    stopped: identical(stopped, _keep)
        ? this.stopped
        : stopped as AutoScrollStop?,
  );

  static const _keep = Object();

  /// The multiple of the base speed now selected.
  double get multiplier => speedSteps[step];

  /// Whether the content moves at [now]: running, and neither held, touched nor inside the resume delay.
  bool isMoving(Duration now) =>
      running && !held && !touching && (resumeAt == null || now >= resumeAt!);

  /// The multiple of the base speed to scroll at, [now]: 0 while paused or stopped.
  double velocity(Duration now) => isMoving(now) ? multiplier : 0;

  /// Starts at [now], at the current step. Chrome or sheet state is kept in [held] by the caller.
  AutoScrollState start(Duration now) => _copy(
    running: true,
    touching: false,
    resumeAt: null,
    lastInput: now,
    stopped: null,
  );

  /// Stops for [why]; the speed is kept.
  AutoScrollState stop(AutoScrollStop why) =>
      _copy(running: false, touching: false, resumeAt: null, stopped: why);

  /// The end of the book was reached.
  AutoScrollState reachedEnd() =>
      running ? stop(AutoScrollStop.endOfBook) : this;

  /// Selects speed [index] (clamped to the seven steps).
  AutoScrollState setStep(int index) => _copy(step: index.clamp(0, _lastStep));

  AutoScrollState faster() => setStep(step + 1);

  AutoScrollState slower() => setStep(step - 1);

  /// A pointer went down (touch, mouse press, stylus, selection start): paused until [pointerUp].
  AutoScrollState pointerDown(Duration now) =>
      running ? _copy(touching: true, resumeAt: null, lastInput: now) : this;

  /// The pointer was released: scrolling resumes [resumeDelay] later.
  AutoScrollState pointerUp(Duration now) => running
      ? _copy(touching: false, resumeAt: now + resumeDelay, lastInput: now)
      : this;

  /// An instant input (wheel, key): paused for [resumeDelay].
  AutoScrollState nudge(Duration now) =>
      running ? _copy(resumeAt: now + resumeDelay, lastInput: now) : this;

  /// The chrome or a sheet opened ([held] true) or closed. Opening counts as input; closing resumes after the delay.
  AutoScrollState setHeld(bool held, Duration now) {
    if (!running || held == this.held) return _copy(held: held);
    return held
        ? _copy(held: true, lastInput: now)
        : _copy(held: false, resumeAt: now + resumeDelay, lastInput: now);
  }

  /// Applies the time-based rules: the idle stop. Call on every frame (cheap).
  AutoScrollState tick(Duration now) =>
      running && now - lastInput >= idleStop ? stop(AutoScrollStop.idle) : this;
}

/// Pixels per second for the speed [multiplier]: the base speed is one line of text every two seconds, so it scales
/// with the font size and the line height.
double autoScrollPixelsPerSecond({
  required double multiplier,
  required double fontSizePx,
  required double lineHeight,
}) => multiplier * fontSizePx * lineHeight / 2;
