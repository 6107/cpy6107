# Upstream WPILib issue drafts

Re-checked against `v2027.1-1.0-beta` (open item 8e). Both points still apply.

## 1. `IterativeRobotBase` members are private

`m_watchdog`, `m_loopOverrunAlert`, `m_lastMode`, `m_calledDsConnected` and `m_period` are private, so a
subclass that overrides `LoopFunc()` must duplicate them. cpy6107 keeps its own copies, and its alert uses
the ID `cpy6107-loop-overrun` to avoid colliding with the base's `iterativerobot-loop-overrun`.

Request: make the watchdog (and ideally `LoopFunc()` steps) protected or provide a protected accessor.

## 2. `Tracer` allocates in the periodic loop

Verified against `wpilibc/src/main/native/cpp/system/Tracer.cpp` at `v2027.1-1.0-beta`:

* `Tracer` stores epochs in `wpi::util::StringMap<std::chrono::nanoseconds> m_epochs`.
* `AddEpoch(name)` does `m_epochs[name] = ...`, which allocates a hash-map node (and copies the key) for every name not already present.
* `ClearEpochs()` calls `m_epochs.clear()`, and `Watchdog::Reset()` calls it at the start of every cycle, so each cycle re-allocates one node per epoch (about 7 in `LoopFunc()`; measured earlier, see `docs/TODO.md`).
* `PrintEpochs()` also uses `std::format` and `SmallString`, but only when an overrun is printed.

Request: keep the map across `ClearEpochs()` and only zero the values, or use a fixed-capacity store keyed by the (static) epoch name. Epoch names are string literals, so a `string_view`-keyed container would also avoid copying.

## 3. `IterativeRobotBase` registers its loop-overrun alert with a fixed ID per instance

Every `IterativeRobotBase` constructor creates a `wpi::util::Alert` with the ID `iterativerobot-loop-overrun`, so constructing a second robot in one process (unit tests, or a Python robot plus a native engine base) prints `Failed to create alert ... Check for duplicate IDs`. Seen with robotpy `2027.1.0b1`; harmless but noisy.

Request: make the alert unique per instance (or share one), or skip the warning for a repeated identical registration.
