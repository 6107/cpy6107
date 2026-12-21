# TODO — Improvements and Future Work

Status of the initial work (steps 1–6 in `docs/PLAN.md`) and everything that is not done yet.
The actionable, ordered version of this list is [PLAN-2.md](PLAN-2.md); this file holds the
reasoning and background.

## 1. Build, lint and test ergonomics (requested)

| Item | Notes |
| --- | --- |
| One-command build of everything | Add a CMake `all-checks` / `dev` aggregate target and a `workflow` preset (CMake ≥ 3.25) so `cmake --workflow --preset linux-ci` configures, builds, tests and lints. |
| Lint and unit tests as CMake targets | `lint` (clang-format `--dry-run --Werror` + clang-tidy), `format` (in-place), `pycheck` (ruff check, ruff format --check, mypy), `check` (lint + ctest + pytest). Targets must locate tools from the active venv, so they behave the same on Linux and Windows. |
| Windows command line | Presets `windows-debug` / `windows-release` (MSVC `/W4 /WX`) do not exist yet; `AGENTS.md` already references them. Provide PowerShell equivalents of every command in `docs/INSTALL.md`. Blocked on a Windows build of the robotpy-native libraries (they exist as wheels for Windows; not yet tested here). |
| `Makefile` / task runner | lib_6107 uses a `Makefile` (`make lint`, `make test`). A thin top-level wrapper calling the CMake targets would give the same habit; optional, since Windows has no `make`. |

## 2. Distribution (requested)

* **Is it a PyPI module?** It can be, but with caveats. The package is a compiled nanobind
  extension that links against WPILib shared libraries supplied by the `robotpy-native-*`
  wheels, so a wheel is only valid for one WPILib release and one platform.
* The package name `cpy6107` should be checked for availability on PyPI/TestPyPI.
  lib_6107 is published to PyPI today (`make publish`), so the same account/process applies.
* Wheels: built per WPILib release in the project's Debian 13 Docker image with
  `auditwheel repair --exclude <robotpy libs>` (`docker/build-dist.sh`); no cibuildwheel
  (no `manylinux_2_41` image exists). Linux x86_64 is done; `linux_aarch64`, `win_amd64`,
  `macosx_*` are deferred (PLAN-2 steps 7, 8f). See `docs/RELEASING.md`.
* **glibc.** robotpy 2027 a8 `wpihal` needs glibc >= 2.41 (Ubuntu 24.04 has 2.39), so a8 builds
  and tests run in the Docker image; the wheel itself is tagged for 2_39/2_41.
* Version scheme: follow lib_6107 (`2027.0.0.N`, year first) and tie the wheel to the exact
  `wpilib` version it was built against (`wpilib==2027.0.0aN` in `dependencies` and `build-system.requires`; done, a8).
* Release flow: tag → CI builds wheels → TestPyPI → PyPI via trusted publishing (OIDC), no
  tokens in the repo. Remember the rule "no pushes to origin" applies to the agent; a human
  performs releases.
* Alternatives if PyPI is undesirable: GitHub Releases artifacts, or a private index
  (Artifactory) for team use.

## 3. Using it from lib_6107 (requested)

Findings from `../lib_6107`:

* lib_6107 depends on `wpilib >= 2027.0.0a8`, `robotpy-commands-v2 >= 2027.0.0a8` etc. cpy6107
  now builds and tests against **a8** (Docker) and a6 (host).
* lib_6107 has `lib_6107/pykit/loggedrobot.py` (`LoggedRobot`, derived from `wpilib.IterativeRobotBase`, with its own `Watchdog`).
  Its watchdog code has no effect because `IterativeRobotBase::m_watchdog` is private.
  Two integration styles:
  1. **Dependency only** — add `cpy6107` to lib_6107's `dependencies`, and have
     `LoggedRobot` derive from `cpy6107.TimedCommandRobot` (it replaces the `IterativeRobotBase` + own loop code) (move `loopFunc` logging into
     `beforeUserLoop` / `afterUserLoop`, schedule commands with `setScheduler`).
  2. **Optional extra** — `pip install lib_6107[cpp]`, falling back to the current pure-Python `LoggedRobot` when the
     extension cannot be imported (e.g. sim on an unsupported OS). Recommended while the
     wheel matrix is incomplete.
* Needed documentation: a "Using cpy6107 from lib_6107" page: dependency line, version pin
  policy, the new `LoggedRobot` base class, an example `robot.py`, how to build both
  projects in one venv (`pip install -e ../cpy6107` then `-e .`), and how to run both test
  suites.
* lib_6107 changes (suggestions only; do not edit that repo from here): see section 9.

## 4. WPILib compatibility

* **robotpy a8 support: done** via `wpilib_compat.hpp` (a6 and a8 both build; see PLAN-2 step 8).
* Support a *range* of WPILib versions via the compat header, or one wheel per release.
* **Upstream request:** a protected `IterativeRobotBase::SetWatchdogTimeout()` / accessor (or
  make `m_watchdog` protected) so this class can disappear. Draft an issue for
  `wpilibsuite/allwpilib`. Our `LoopBody()` duplicates upstream `LoopFunc()` and must be
  re-synced on every WPILib upgrade (a diff-check script would help).
* Upstream: `wpi::Tracer::AddEpoch` allocates per epoch (about 7 allocations per cycle), which
  conflicts with the repo's no-allocation-in-periodic rule. Report upstream or avoid epochs.

## 5. Documentation and end-user onboarding (requested)

* **Team-facing guide** (for other FRC teams, separate from `USER-GUIDE.md`): what the library
  is, prerequisites, three-line install, minimal robot, `robotpy sync`/deploy considerations
  (extension modules must be in the robot's `requirements`, aarch64 wheel needed), and
  troubleshooting (`ImportError: libwpilibc.so`, glibc errors, version mismatch).
* **Contributing and bug reports:** `CONTRIBUTING.md`, GitHub issue templates (bug, feature
  request / change request), PR template, `SECURITY.md`, `CODE_OF_CONDUCT.md`, a
  `CHANGELOG.md`, and a support policy (which WPILib versions, response expectations).
* Render and check the mermaid diagrams in `USER-GUIDE.md` (not rendered yet); consider
  publishing the docs with GitHub Pages / mkdocs.
* API reference generated from the `.pyi` stub.
* `README.md` should link to every document above.

## 6. Testing and quality

* `bindings/module.cpp` is exercised by pytest but not measured; add an optional gcov build of
  the extension to measure it.
* Python coverage is 72.7% of a thin shim; add tests that go through `wpilib.run`
  (`RobotStarter`) and a simulated robot in a subprocess.
* Sanitizer presets (ASan/UBSan/TSan) and a stress test running for minutes to confirm the
  loop timing and shutdown behaviour.
* Timing tests are tolerant (wide bounds); add a benchmark target for loop jitter.
* Verify the three CI workflows actually run (none have). Add Python 3.14 matrix.
* Hook exceptions: today a Python exception stops the loop. Offer a policy (log and continue
  vs. stop) and test it.
* An overrun callback (user hook invoked on overrun) instead of only printing.
* Expose `SchedulerHook` to Python or Python-side `LoopTiming` histograms.
* `TimedCommandRobot` is not a `wpilib.TimedRobot`; evaluate pybind11-compatible bindings so
  `isinstance` checks and `wpilib` APIs taking a robot work.

## 7. Python asyncio (future)

* Run an event loop on a secondary thread, with `TimedCommandRobot` exposing a
  `run_coroutine_threadsafe`-style helper (`addPeriodicAsync(coro_fn, period)`).
* Keep the real-time loop on its own thread and never block it on the event loop; use a
  bounded queue for hand-off.
* Possible `asyncio` integration of the scheduler slot: an `async def` hook awaited by a
  loop-owned task with a deadline, falling back to an overrun report.
* A cancellation-safe `endCompetition()` for tasks in flight.
* Design constraint to keep today: all Python calls from C++ already go through a single
  GIL-acquire helper in `bindings/module.cpp`, which is the one place to change.

## 8. Python free-threading (3.14t) (in progress)

Done: the extension is built with nanobind `FREE_THREADED` (the GIL stays disabled after import);
the hook error policy and count are relaxed atomics; `python/cpy6107/_robot.py` only mutates
module state at import and per-instance state before the loop starts, so it needs no locking.
`scripts/check_freethreaded.sh` builds and tests the bare extension on 3.14t against the
`robotpy-native` wheels. Scheduler, periodic and watchdog-timeout setup stay pre-start only
(`wpi::Watchdog::SetTimeout` races its watchdog thread).

Open:
* robotpy `wpilib` has no cp314t wheels (a8), so the full package cannot run on 3.14t yet.
* Add a 3.14t CI job once wheels for dependencies exist.

## 9. Suggestions for other repositories (do not modify from here)

**lib_6107**

* Raise `LoggedRobot` to derive from `cpy6107.TimedCommandRobot` and delete the ineffective
  watchdog code: drafted and tested in `docs/LIB_6107_INTEGRATION.md` / `docs/lib_6107-proposed/`.
* Add a `cpy6107` optional extra and pin `cpy6107` to the same WPILib alpha as `wpilib`.
* lib_6107's own `Makefile` targets (`lint`, `test`, `release-check`) are a good model for
  cpy6107's CMake target names.
* Document the interaction between AdvantageKit-style logging and `afterUserLoop` timing.

**allwpilib** — protected watchdog accessor; fewer allocations in `Tracer`.

## 10. Stale / deprecated items

Cleanup done (steps in this session): `docs/DEPRECATED-PLAN.md`, `cmake/FetchWPILib.cmake`,
`networktables.json` and `docs/COPILOT_GUIDE.md` were deleted by the maintainer;
`docs/INSTALL.md`, `README.md`, `AGENTS.md` and `.github/copilot-instructions.md` were updated to match the real presets;
`security.yml` was fixed to install the WPILib libraries before its CodeQL C++ build (not run);
the "no `using namespace` in headers" rule was added to `cpp23.instructions.md`; no C++26
references exist outside the requirements text.

Remaining:

| Item | Status |
| --- | --- |
| `.vscode/` | Kept: marked "untested starter" (CLion is the tested IDE); its presets (`sim-debug`) exist. |
| `pyproject.toml` cibuildwheel block | Removed (PLAN-2 step 3). |
| `systemcore-arm64` preset | Core only until aarch64 WPILib libs exist (PLAN-2 step 7). |
| Windows/macOS presets | Do not exist (PLAN-2 steps 2d, 7b). |
