# Changelog

All notable changes to this project are documented here. The version is
`<robotpy version>.postN`: `2027.1.0b1.post1` is built against, and requires, `wpilib==2027.1.0b1`
(allwpilib `v2027.1-1.0-beta`).
Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [2027.1.0b1.post1] - 12/21githbuy/2026
### Changed
- **Breaking:** hooks renamed to match the WPILib beta: `*Init`/`*_init` -> `*Start`/`*_start`, `*Exit`/`*_exit` -> `*End`/`*_end`, `SimulationInit` -> `SimulationStart`. No aliases for alpha names.
- `LoopBody()` re-synced with the beta `LoopFunc()`; the loop overrun is now reported through a `wpi::util::Alert`.
### Added
- `EnabledPeriodic()` / `enabled_periodic()` hook, run before the mode periodic while enabled.
### Changed (continued)

- Moved to the WPILib 2027.1 beta (robotpy `2027.1.0b1`); the project version now tracks the robotpy version (`<robotpy version>.postN`).
- Dropped support for robotpy / WPILib `2027.0.0a6` and `2027.0.0a8`: the beta needs the 2027.1 Systemcore image and is incompatible with alpha vendordeps. Removed the `CPY6107_WPILIB_ALPHA6` compatibility switch and the a6 CI job.
- `scripts/check_release.py` requires exactly one `wpilib==<robotpy version>` pin in both `[project] dependencies` and `[build-system] requires`; `scripts/check_loopfunc.py` maps robotpy `2027.1.0b1` to allwpilib `v2027.1-1.0-beta`.

## [2027.0.0a8.post17] - 12/8/2026

### Added

- Precompiled windows-x64, linux-x86_64, and linux-arm64 wheels.

## [2027.0.0a8.post16] - 12/7/2026

Previously reported in .post16, the arm64 wheels were not fully built. This release corrects that issue. In addition it brings in python 3.15 support as well.

### Changed

- Added aarch64 robotpy-native libraries for a SystemCore-arm64 target. This allows the C++ library to be built and tested on aarch64 hardware (such as the Raspberry Pi CM5) and for the Python package to be built and tested on aarch64 hardware. The aarch64 libraries are built in Docker and are included in the Python package.

- Ran tests on a Raspberry Pi CM5 and verified that the C++ library and Python package work correctly on aarch64 hardware. The tests were run in Docker on the Raspberry Pi CM5 and all tests passed.

### Added

- Python 3.15 support (which is only what will be on the SystemCore-arm64 target)
- Per-interpreter wheels (`cp314`, `cp315`) instead of abi3; `release.yml` builds a Python matrix. `bindings/module.cpp` includes nanobind first (Python 3.15 `_POSIX_C_SOURCE` redefinition). Verified with `docker/run.sh --python 3.15` and `docker/test-wheel.sh 3.15`.

## [2027.0.0a8.post15] - 12/6/2026

### Changed
- Added python free-threaded support for the C++ library. The C++ library can now be used in a multi-threaded python application without the need to acquire the GIL (Global Interpreter Lock) when calling into the C++ library. This allows for better performance and scalability in multi-threaded applications. Note at the time of this creation, one or more of the robotpy related modules (nt4core, wpilib, ...) that are common to all python-based robots projects do not provide a cp314t wheel, so a truly free-threaded robotpy project is a future goal.

### Added
- Added start of doxygen-based commenting and documentation for the C++ code. This is a work in progress and will be expanded in future releases to auto-build user documentation from the C++ code. The doxygen comments are in the C++ header files and will be used to generate user documentation for the C++ library.

## [2027.0.0a8.post14] - 11/17/2026
First clean build and import into a robotpy project and debuggable during simulation. See our
[2027 Tuner-X](https://github.com/6107/2027-tuner-x) project on github for a working example of this library in action. 2027-tuner-x in turns uses our [lib-6107](https://github.com/6107/frclib-6107) python library that imports the C++ library and provides a pythonic interface to it on top of other things.

### Changed
- `TimedCommandRobot` is now a Python subclass of `wpilib.IterativeRobotBase` (isinstance checks and
  WPILib APIs work) that delegates the loop to a private C++ engine (`python/cpy6107/_robot.py`).

- Python method names are snake_case (`robot_periodic`, `set_watchdog_timeout`, `before_user_loop`, ...) to match robotpy 2027; the camelCase names are gone.

### Added
- Hook error policy (`HookErrorPolicy`, default `LOG_AND_CONTINUE`) for `before_user_loop`,
  `after_user_loop` and the overrun callback; `get_hook_error_count()`.
- Overrun callback (`set_overrun_callback`, `OverrunInfo`) in C++ and Python.
- `linux-asan` / `linux-tsan` presets (`CPY6107_SANITIZE`) and a `bench` jitter target.
- `TimedCommandRobot`: C++23 timed robot for robotpy with a settable loop watchdog, a separate
  scheduler slot at a configurable offset, `BeforeUserLoop`/`AfterUserLoop` hooks and extra
  periodic callbacks.
- nanobind Python module `cpy6107` with generated type stubs.
- Support for WPILib 2027 alpha-8 (primary) and alpha-6 (development only).
- `RobotBase` state queries (`is_disabled()`, `is_simulation()`, ...) on `TimedCommandRobot`.
- `examples/command_robot`, `docs/LIB_6107_INTEGRATION.md`, `docker/test-lib6107.sh`.
- `docs/GETTING-STARTED.md`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, issue forms and a PR template.
- CMake dev targets (`dev`, `format`, `lint`, `check`), workflow presets, Docker build image.
