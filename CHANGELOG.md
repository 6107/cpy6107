# Changelog

All notable changes to this project are documented here. The version is
`<robotpy version>.postN`: `2027.1.0b1.post3` is built against, and requires, `wpilib==2027.1.0b1`
(allwpilib `v2027.1-1.0-beta`).
Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

> **Alpha history removed.** Support for the `2027.0.0a*` alpha releases was dropped, so their entries
> (`2027.0.0a8.post17` and earlier) are no longer kept here. The last version of this file that contains
> them is [commit `777634f`](https://github.com/6107/cpy6107/blob/777634f45c5f447e907b5ec4b5852ea509794ce0/CHANGELOG.md).

## [2027.1.0b1.post3] - 12/22/2026
### Fixed
- Possible deadlock when a robot was freed by the garbage collector: the binding's destructor now stops the loop and destroys the HAL notifier with the GIL released (`bindings/module.cpp`). The hang reported by pykit-6107 was intermittent and not reproduced here, so this is a mitigation; a regression test frees robots through an exception-traceback cycle under a timeout.
### Notes
- The `Failed to create alert "Loop time of ... overrun" ... Check for duplicate IDs` warning is **not** ours: it comes from the WPILib `IterativeRobotBase` constructor (alert ID `iterativerobot-loop-overrun`), which runs once for the Python `wpilib.IterativeRobotBase` base and once for the C++ engine's base, and again for every extra robot in the process. cpy6107's own overrun alert (`cpy6107-loop-overrun`) is not involved, so it cannot be fixed here; it is harmless. Needs an upstream change (see `docs/upstream-issues.md`).
### Changed
- The Python `TimedCommandRobot` attributes added in post2 are renamed with a reserved `_cpy_` prefix (`_cpy_scheduler`, `_cpy_overrun_callback`, `_cpy_periodic_callbacks`) so they cannot collide with subclass members; `_cpy_*` and `_engine` are documented as reserved.

## [2027.1.0b1.post2] - 12/22/2026
### Fixed
- nanobind reported `leaked N instances / types / functions` at interpreter exit when a `TimedCommandRobot` subclass passed a bound method of itself (or a lambda capturing `self`) to `set_scheduler()`, `set_overrun_callback()` or `add_periodic()`. The callable is now stored on the robot, where the garbage collector can see it, and the C++ engine only holds a weak trampoline, so the `robot -> engine -> callback -> robot` cycle is collectable. Reported by pykit-6107 (`docs/CPY6107-NANOBIND-LEAK.md`); added subprocess regression tests.
### Changed
- Documentation: removed the alpha-release notes from this changelog (see the note above).

## [2027.1.0b1.post1] - 12/21/2026
### Changed
- **Breaking:** hooks renamed to match the WPILib beta: `*Init`/`*_init` -> `*Start`/`*_start`, `*Exit`/`*_exit` -> `*End`/`*_end`, `SimulationInit` -> `SimulationStart`. No aliases for alpha names.
- `LoopBody()` re-synced with the beta `LoopFunc()`; the loop overrun is now reported through a `wpi::util::Alert`.
### Added
- `EnabledPeriodic()` / `enabled_periodic()` hook, run before the mode periodic while enabled.
### Changed (continued)

- Moved to the WPILib 2027.1 beta (robotpy `2027.1.0b1`); the project version now tracks the robotpy version (`<robotpy version>.postN`).
- Dropped support for robotpy / WPILib `2027.0.0a6` and `2027.0.0a8`: the beta needs the 2027.1 Systemcore image and is incompatible with alpha vendordeps. Removed the `CPY6107_WPILIB_ALPHA6` compatibility switch and the a6 CI job.
- `scripts/check_release.py` requires exactly one `wpilib==<robotpy version>` pin in both `[project] dependencies` and `[build-system] requires`; `scripts/check_loopfunc.py` maps robotpy `2027.1.0b1` to allwpilib `v2027.1-1.0-beta`.
