# PLAN-3 — Beta (`2027.1.0b1.post1`) and beyond

Supersedes [PLAN-2.md](PLAN-2.md), which is retired (its completed work is summarised at the end).
Same rules as before: one unchecked step per request unless told otherwise, consult
`REQUIREMENTS.md`, keep changes scoped, tick boxes, record verification. Legend: `[x]` done,
`[~]` partly done / unverified, `[ ]` not started, **(maintainer)** needs a human outside this repo.

Order: **1 WPILib beta** → **2 Python 3.15** → **3 SystemCore, Windows, macOS and release rehearsal**
→ **4 asyncio** → **5 free-threading**. Steps 4 and 5 are parked and may not be touched for a while.
Dependencies between steps are listed at the end.

## Facts this plan is based on (checked 2026-12-21)
- WPILib `v2027.1-1.0-beta` (2026-12-19). Its version is `<image 2027.1>-<major.minor 1.0>-beta`.
- robotpy version for it is **`2027.1.0b1`** (`robotpy/mostrobotpy` `rdev.toml`: WPILib
  `YEAR.IMAGE-MAJOR.MINOR` → RobotPy `YEAR.MAJOR.MINOR`, betas PEP 440 style; patches are
  `2027.1.0b1.postN`). It is **published on PyPI**:
  - `wpilib-2027.1.0b1`: cp312–cp315 for linux x86_64/aarch64 (`manylinux_2_39`), `win_amd64`,
    macOS arm64/x86_64. No free-threaded (cp3xxt) wheels.
  - `robotpy-native-wpihal-2027.1.0b1`: `manylinux_2_41` x86_64/aarch64, `win_amd64`,
    `macosx_13_0_universal2`. So glibc >= 2.41 is still needed for the full set (Docker/trixie).
- Needs the Systemcore 2027.1.0-beta image; incompatible with alpha-8 vendordeps.
- Upstream API changes that touch us (allwpilib release notes + `IterativeRobotBase` at the tag):
  - every `*Init` / `*Exit` hook is now `*Start` / `*End`; `SimulationInit` → `SimulationStart`;
  - new `EnabledPeriodic()`: called first while enabled, before the mode periodic;
  - `LoopFunc()` calls `TunableRegistry::Update()` directly and sets a loop-overrun
    `wpi::util::Alert` (`m_loopOverrunAlert`) each loop;
  - RoboRIO sim APIs renamed to Systemcore, NI DS removed (not used here);
  - robotpy `2027-beta` moves bindings to native Python enums and semiwrap 0.10 (check our Python
    tests for enum assumptions).
  - Not used by this repo (confirm only by compiling): `Encoder` → `QuadratureEncoder`,
    `Units` → `UnitConversions`, MotorSafety, OpModeRobot, analog/DutyCycle moves.

## Audit of the uncommitted beta edits (made by the maintainer, not yet checked in)
Historical: this is the audit as found; the fixes were applied in steps 1a–1f (done). The audit rows
that say `2027.0.0b1.post1` are superseded by the version decision below.
Reviewed with `git diff`. Nothing was changed while auditing; fixes are tracked in step 1.

| File | What was changed | Verdict |
|---|---|---|
| `include/cpy6107/core/version.hpp` | `kVersion = "2027.0.0b1.post1"` | Correct |
| `pyproject.toml` `version`, classifier | `2027.0.0b1.post1`, `Development Status :: 4 - Beta` | Correct |
| `pyproject.toml` `dependencies` and `build-system.requires` | `wpilib==2027.1-1.0-beta` | **Wrong**: not a PEP 440 version, pip cannot resolve it. Use `wpilib==2027.1.0b1` (exists on PyPI) |
| `.github/workflows/ci.yml` (3 places), `docker/Dockerfile` (`ARG WPILIB_VERSION`, comment), `docker/run.sh` (`wpilib=`), `cmake/FindRobotpyNative.cmake` message, `docs/INSTALL.md`, `docs/GETTING-STARTED.md` | `2027.1-1.0-beta` | **Wrong value**, right places. Same fix: `2027.1.0b1` (also `fetch_aarch64_native.sh <ver>` argument in ci.yml and INSTALL.md) |
| `docker/test-lib6107.sh` | image tag `cpy6107-dev:2027.0.0b1` | **Wrong**: `run.sh` builds `cpy6107-dev:<wpilib><suffix>` so the tag must be `cpy6107-dev:2027.1.0b1` or the script rebuilds the image under the wrong name |
| `scripts/check_release.py` | docstring example only | **Incomplete / will fail**: it derives the required pin from the project version (`2027.0.0b1` ⇒ `wpilib==2027.0.0b1`), which no longer matches `wpilib==2027.1.0b1`. Logic must change (see 1b) |
| `CHANGELOG.md` | new `[2027.0.0b1.post1] - 12/20/2026` section, intro line | **Broken**: stray line `2027.0.0b1.post1`, empty `### Added`, and the `## [2027.0.0a8.post17] - 12/8/2026` heading was deleted, so its entries (`Added precompiled windows-x64, linux-x86_64, and linux-arm64 wheels`) now sit under b1. Intro still says `requires wpilib==2027.1-1.0-beta` |
| `README.md` | status `beta`, WPILib badge | **Badge broken**: `shields.io` needs `-` written `--`, and it shows `2027.1-1.0-beta`; use `2027.1.0b1`. Python badge still says 3.14 only; status line still says Linux x86_64 only |
| `.github/ISSUE_TEMPLATE/bug_report.yml` | placeholders `2027.0.0b1.post1` / `2027.0.0b1` | cpy6107 placeholder correct; wpilib placeholder **wrong** (`2027.1.0b1`) |
| `.github/ISSUE_TEMPLATE/change_request.yml` | `2027.0.0b1.post1 / 2027.1-1.0-beta` | wpilib part **wrong** (`2027.1.0b1`) |
| `docs/RELEASING.md` | version example changed to `2027.1-1.0-beta ... wpilib==2027.1-1.0-beta` | **Wrong**: the example must show our version (`2027.0.0b1.post1`) against the pin |
| `docs/GETTING-STARTED.md` | "`2027.0.0b1.post1` ... pip refuses a mismatch" | Correct example, but the "pip refuses" claim needs re-checking once pins are fixed; "One WPILib alpha at a time" wording is stale |

**Not yet touched (needed):** `scripts/fetch_aarch64_native.sh` default (`2027.0.0a8`),
`scripts/check_loopfunc.py` (`default_tag()` only maps `aN` → `-alpha-N`), `wpilib_compat.hpp`
(`CPY6107_WPILIB_ALPHA6` switch, a6/a8 comment), `src/framework/timed_command_robot.{hpp,cpp}`,
`bindings/module.cpp`, `python/cpy6107/_robot.py` and `_cpy6107.pyi`, `tests/python`,
`examples/command_robot`, `docs/lib_6107-proposed/`, `docs/USER-GUIDE.md`, `docs/UPSTREAM-SYNC.md`,
`docs/LIB_6107_INTEGRATION.md`, `AGENTS.md` / `.github/copilot-instructions.md` (a6/a8 wording,
`--wpilib 2027.0.0a6` examples), `ci.yml` `python-package` job (pins `wpilib==2027.0.0a6` on the
host runner) and the `pyproject.toml` comment "robotpy/WPILib 2027 releases are alphas".

**Design decision (resolved 2026-12-21):** the project version is `<robotpy version>.postN`, i.e.
`2027.1.0b1.post1`, so the upper components track robotpy. We need not release for every robotpy
beta or minor version.

## Step 1 — WPILib 2027.1.0b1 (beta) and documentation
Prerequisites: none (robotpy wheels are published).

### 1.1 Pins, versions and tooling (do first; everything else builds on these)
- [x] 1a Replaced every `2027.1-1.0-beta` pin with `2027.1.0b1` (pyproject ×2, ci.yml, Dockerfile, run.sh, FindRobotpyNative, INSTALL, GETTING-STARTED, USER-GUIDE, AGENTS, copilot-instructions, README badge/status, issue templates, `fetch_aarch64_native.sh` and `check_freethreaded.sh` defaults, `test-lib6107.sh` tag). **Version changed to `2027.1.0b1.post1`** (`<robotpy version>.postN`) in `pyproject.toml`, `version.hpp`, CHANGELOG, README, RELEASING, templates. The upstream tag `v2027.1-1.0-beta` remains only where an allwpilib tag is meant
- [x] 1b `scripts/check_release.py`: with the new scheme the pin derives directly from the version (strip `.postN`); the check now also requires exactly one `wpilib==<pin>` in both `[project] dependencies` and `[build-system] requires`. Docstring and `docs/RELEASING.md` updated. `check_release.py v2027.1.0b1.post1` → OK (run in Docker)
- [x] 1c `scripts/check_loopfunc.py`: `default_tag()` maps robotpy `YEAR.MAJOR.MINORbN` → `vYEAR.1-MAJOR.MINOR-beta[-N]` (image number assumed 1; pass a tag otherwise). `check_loopfunc.py` with no argument resolves `v2027.1-1.0-beta` and fetches it; the remaining diff is the 1h work
- [x] 1d Repaired `CHANGELOG.md`: intro, b1 `Changed` section (beta, version scheme, a6/a8 dropped, script changes), restored `## [2027.0.0a8.post17] - 12/8/2026`
- [x] 1e Beta only: removed `CPY6107_WPILIB_ALPHA6` (`wpilib_compat.hpp`, `timed_command_robot.cpp`, `test_main.cpp`, `jitter_bench.cpp`; `MonotonicDuration` is fixed to nanoseconds), the SmartDashboard path and the `host-simulation` (a6) CI job. Because the beta needs glibc 2.41, the remaining host-runner jobs were moved: `coverage` and `python-package` (now a 3.14/3.15 matrix: `build-dist.sh` + `test-wheel.sh`) use Docker; `lint.yml` `cpp-lint` and the `security.yml` C++ CodeQL job run in a `python:3.14-trixie` container (**unverified on GitHub**, CodeQL in a container job in particular). Docs: AGENTS, copilot-instructions, INSTALL, USER-GUIDE, GETTING-STARTED, RELEASING. Resolves PLAN-2 8g
- [x] 1f Docker: `run.sh` default `--wpilib 2027.1.0b1`, Dockerfile `WPILIB_VERSION=2027.1.0b1`, `test-lib6107.sh` tag `cpy6107-dev:2027.1.0b1`. Image rebuilt (`docker/run.sh --rebuild true`): every robotpy 2027.1.0b1 wheel, including `robotpy-commands-v2`, installs on trixie (glibc 2.41). CMake configures against the beta headers; the build now stops only at the expected `*Init`/`*Exit` → `*Start`/`*End` override errors in `tests/cpp/test_timed_command_robot.cpp` and the framework (step 1h). The glibc requirement is unchanged (wpihal is still `manylinux_2_41`)

### 1.2 Code (after 1.1)
- [x] 1g `wpilib_compat.hpp` / includes: build against the beta headers; fix every moved/renamed header or symbol the compiler reports (`DriverStationBackend`, `ControlWord`, `RobotMode`, `HAL_ObserveUserProgram`, `RobotController`, tunables/telemetry) - **Done:** built against beta headers; only `ObserveUserProgramStarting` moved (`wpi::RobotState`)
- [x] 1h `timed_command_robot.{hpp,cpp}`: rename hooks `*Init`/`*Exit` → `*Start`/`*End`, `SimulationInit` → `SimulationStart`; add `EnabledPeriodic()`; re-sync `LoopBody()` with the beta `LoopFunc()` (`EnabledPeriodic` first while enabled, `TunableRegistry::Update()` epoch, overrun `Alert`); update Doxygen with the `document-api` skill - **Done:** hooks renamed, `EnabledPeriodic` + overrun `Alert` added, `check_loopfunc.py` clean
- [x] 1i Python: `bindings/module.cpp` trampolines and defaults, `python/cpy6107/_robot.py` hook list, regenerated `_cpy6107.pyi`: `*_init` → `*_start`, `*_exit` → `*_end`, `simulation_init` → `simulation_start`, new `enabled_periodic`. Decide hard rename vs one-release deprecated aliases (breaking for users; lib_6107 uses these names) - **Done:** hard rename (user decision: no alpha compatibility aliases)
- [x] 1j Tests/examples for the new names and for `enabled_periodic` ordering; check Python tests against robotpy's native enums; update `examples/command_robot/` - **Done:** C++ + Python tests updated; `linux-ci` passes
- [x] 1k Re-check open item 8e (protected watchdog accessor, `Tracer` allocations) against the beta; the `Alert`-based overrun may change what is needed. Draft `docs/upstream-issues.md` if still relevant - **Done:** still relevant; drafted `docs/upstream-issues.md`

### 1.3 Verification (after 1.2)
- [x] 1l `python scripts/check_loopfunc.py v2027.1-1.0-beta` clean (differences listed in `docs/UPSTREAM-SYNC.md`); `docker/run.sh cmake --workflow --preset linux-ci` and `linux-clang-ci` pass with zero warnings; `linux-coverage-ci` ≥ 70%; sanitizer presets; `python scripts/check_release.py` OK - **Done:** check_loopfunc clean; `linux-ci` (3.14 and 3.15), `linux-clang-ci`, `linux-asan-ci` pass with zero warnings; `linux-coverage-ci` 83% (C++ gate: pytest >= 70%); `check_release.py` OK. **TSan not run:** Docker Desktop/WSL2 refuses `setarch -R` even with `--privileged`/`seccomp=unconfined`; run `linux-tsan-ci` on a native Linux host or CI - **TSan now done** on a native x86_64 Ubuntu 24.04 host (`supermicro`) with `CPY6107_DOCKER_ARGS="--security-opt seccomp=unconfined" docker/run.sh --python 3.14|3.15 cmake --workflow --preset linux-tsan-ci`: smoke and framework tests pass with no TSan reports (the default Docker seccomp profile alone blocks `setarch -R`)
- [ ] 1m **(blocked)** `docker/test-lib6107.sh` against lib_6107 on the beta (see 1n) - `docker/test-lib6107.sh` now takes `--python 3.15` (lib_6107 needs >= 3.15) and the 3.15 wheel builds, but on 3.15 `pathplannerlib>=2027.0.0.0a8` has no installable wheel, so lib_6107 cannot be installed in the image. Retry once it publishes cp315 wheels, or run on your host

### 1.4 Documentation and maintainer tasks (parallel with 1.2 once 1a–1d are done)
- [ ] 1n **(partly done)** docs updated (hook renames, `cpy6107 == 2027.1.0b1.post1`); lib_6107 itself must pin the beta and rename its hooks (**maintainer**). lib_6107: 4g is done (the `LoggedRobot` change works in lib_6107). Update `docs/lib_6107-proposed/` and `docs/LIB_6107_INTEGRATION.md` for the beta and renamed hooks; lib_6107 itself must pin the beta (**maintainer**)
- [x] 1o Docs: `README.md` (badge, status, platforms), `docs/INSTALL.md`, `docs/GETTING-STARTED.md` (remove "alpha"/"pip refuses" wording), `docs/USER-GUIDE.md` (hooks, loop order incl. `EnabledPeriodic`), `docs/UPSTREAM-SYNC.md`, `docs/RELEASING.md`, `AGENTS.md`, `.github/copilot-instructions.md` (a6/a8 text and `--wpilib` examples), `.github/instructions/*`, `docs/REQUIREMENTS.md`/`PLAN.md` references, `pyproject.toml` alpha comment - **Done:** README, INSTALL, GETTING-STARTED, USER-GUIDE (hooks table, `enabled_periodic`, flowcharts), RELEASING, AGENTS, copilot-instructions now point at PLAN-3 and the beta; `docs/UPSTREAM-SYNC.md` created
- [x] 1p 5f **(maintainer, done 2026-12-21)**: enable private vulnerability reporting, create the `bug` / `enhancement` labels, confirm a contact for conduct reports; then check the issue templates render on GitHub (5c)
- [x] 1q 2027.1.0b1.post2 (2026-12-22): fixed the nanobind leaked-instances report from pykit-6107 (docs/CPY6107-NANOBIND-LEAK.md): callbacks passed to set_scheduler / set_overrun_callback / dd_periodic are kept on the robot and the C++ engine holds only weak trampolines (python/cpy6107/_robot.py); subprocess regression tests in 	ests/python/test_bindings.py; windows-ci passes on 3.14 (3/3); version bumped everywhere; alpha history removed from CHANGELOG with a link to the last commit that has it. Not yet run on Linux or Python 3.15

## Step 2 — Python 3.15 (3.14 still supported)
Prerequisite: Step 1 through 1f (pins and Docker image), so CI jobs use the beta. Already done in
PLAN-2: per-interpreter wheels (no `STABLE_ABI`), `release.yml` Python matrix, `docker/run.sh
--python`, Docker 3.14/3.15 CI matrix, 3.15 classifier, include-order fix; verified on a8.
- [x] 2a Re-verify 3.14 and 3.15 on the beta: `docker/run.sh --python 3.15 cmake --workflow --preset linux-ci` (and clang), wheel build + `docker/test-wheel.sh 3.14|3.15` (cp315 `wpilib` 2027.1.0b1 wheels exist) - **Done:** `linux-ci` and `linux-clang-ci` on 3.15, `linux-ci` on 3.14, `build-dist.sh` + `test-wheel.sh` for 3.14 and 3.15 (36 passed, 2 skipped each)
- [x] 2b `ci.yml`: Python matrix `["3.14","3.15"]` for any remaining host-based Python job (after 1e removes the a6 host job, the macOS job and any new host job); check `actions/setup-python` offers 3.15 - **Done:** `macos-simulation` and `docker-simulation-arm64` now run a 3.14/3.15 matrix (other jobs were already Docker-based); `setup-python` "3.15" not verifiable until the macOS job runs
- [x] 2c `lint.yml` and `security.yml`: run on 3.15 too, or document why 3.14 only - **Done:** `python-lint` runs 3.14 and 3.15; `cpp-lint` and both CodeQL jobs stay 3.14 with a comment explaining why (source analysis only)
- [x] 2d `[tool.mypy] python_version` (3.14): decide floor 3.14 vs 3.15; mypy already passes on a 3.15 interpreter - **Done:** kept `python_version = "3.14"` = the supported floor (`requires-python`); mypy also passes on 3.15 (3.15 lint job)
- [x] 2e Pin a minimum `nanobind` that supports 3.15 (currently `>=2.4.0`; 2.4.1 works in Docker) - **Done:** floor is now `nanobind>=3.1.0` (what CI builds and tests with). A compile-only check also built the extension on 3.15.2 with nanobind 2.4.0 and 2.9.2, but only 3.1.0 is tested at runtime
- [x] 2f aarch64 for 3.15: `scripts/fetch_aarch64_native.sh` hard-codes `--python-version 3.14`; add a parameter; `docker-simulation-arm64` and the release arm64 wheels for 3.15 - **Done:** `fetch_aarch64_native.sh` takes a 3rd argument (Python version, default 3.14); the SystemCore cross-compile job passes 3.15; `docker-simulation-arm64` runs 3.14 and 3.15 (release arm64 wheels were already 3.14/3.15). The new CI jobs have not run on GitHub
- [x] 2g README/INSTALL: Python 3.14 and 3.15 stated as supported; 3.15 focus noted - **Done:** README, INSTALL, GETTING-STARTED state 3.14 and 3.15 (3.15 primary)

## Step 3 — SystemCore, Windows, macOS and release rehearsal
Prerequisites: Step 1 (beta wheels, `fetch_aarch64_native.sh` updated) and Step 2f for 3.15 on arm64.
- [x] 3a Re-run `systemcore-arm64` cross-compile (core + framework) against the beta (`scripts/fetch_aarch64_native.sh 2027.1.0b1`); the CI job failed earlier only because the script was uncommitted: commit `scripts/fetch_aarch64_native.sh` and `scripts/check_freethreaded.sh` (**maintainer**) - **Done:** cross-compile (core + framework) built in Docker against the 2027.1.0b1 aarch64 wheels (g++-14-aarch64-linux-gnu, Python 3.15 argument). Scripts are committed. The GitHub job itself has not run
- [ ] 3b 7c: run `linux-ci` natively on the Raspberry Pi CM5 (`pivision`) with the beta, then on a real SystemCore image once the 2027.1.0-beta image is available (**maintainer** for hardware); previously passed 3/3 on a8 - **CM5 part done** (Debian 13, kernel 6.18 aarch64, glibc 2.41, GCC 14.2, 4 cores; user `cboling`, key login): `cmake --workflow --preset linux-ci` passes on Python 3.14.10 and 3.15.2 against `wpilib==2027.1.0b1` (3/3 tests each). `linux-tsan-ci` cannot run there: "ThreadSanitizer: unsupported VMA range" (kernel uses a 47-bit address space; TSan supports 39/42/48), so TSan still needs an x86_64 Linux host or CI. Still open: a real SystemCore image (hardware). **x86_64 Linux** (`supermicro`, Ubuntu 24.04 host, glibc 2.39, builds in the glibc 2.41 Docker image): `linux-ci` 3.14 and 3.15, `linux-clang-ci`, `linux-asan-ci` and `linux-tsan-ci` all pass (3/3, 3/3, 3/3, 3/3, 2/2); the `cp314` and `cp315` x86_64 wheels (`manylinux_2_41_x86_64`) plus the sdist build and pass `docker/test-wheel.sh` (36 passed, 2 skipped each)
- [x] 3c 7b macOS: verify `macos-debug/release/ci` presets and the non-blocking `macos-simulation` CI job on a Mac (Apple Silicon; SSH access to the Mac still needs fixing); set the extension rpath for robotpy libs on macOS (currently only `UNIX AND NOT APPLE`); beta wheels exist (`macosx_13_0_universal2`) - **Python 3.14 done, 3.15 blocked** (logs `macos-logs/20261221-135234`: macOS 26.7.4 arm64, Apple clang 21, Homebrew Python 3.14.0, `uv` Python 3.15.0b1). Python 3.14: `macos-debug` and `macos-release` workflows pass (3/3 tests), the extension links the robotpy dylibs, the wheel builds, and the clean-venv install and pytest pass; the `@loader_path` rpath is therefore verified for the wheel. Problems found and fixed from the Mac runs: (1) `NB_TRAMPOLINE(TimedCommandRobot, 19)` fails Apple clang `-Werror` because nanobind 3.1 deprecates the size argument; `bindings/module.cpp` now uses `NB_TRAMPOLINE(TimedCommandRobot)`; (2) `02_setup_python.sh` used `uv venv` without `--seed`, so the 3.15 venv had no pip; it now uses `uv venv --seed`. Python 3.15: build, stub generation and wheel build pass, but the run **segfaults** (`python_tests` SEGFAULT; clean-venv `import cpy6107` exit 139). The stack is in robotpy's `tunables/_tunables.cpython-315-darwin.so` (`pybind11::gil_scoped_acquire::dec_ref`) called from `TunableRegistry::Update` via our `UpdateTelemetry` in `LoopBody`, not in our extension. The interpreter was 3.15.0b1; Linux and Windows pass on 3.15.2. **Next:** re-run with Python 3.15.2 (`uv python upgrade` or `uv python install 3.15`, set `UV_NATIVE_TLS=1` behind the corporate proxy) via `bash scripts/macos/run_all.sh`; if it still crashes, report it to robotpy-tunables and consider guarding `UpdateTelemetry`. **Closed by the maintainer:** the Mac will not be re-run; Python 3.14 is verified and blocking in CI (`macos-simulation`), Python 3.15 stays non-blocking (`continue-on-error`) and the tunables segfault is unresolved there. Re-open and troubleshoot only if a macOS user needs it. macOS is not in the `release.yml` wheel matrix. The reruns still need the fixed scripts and `module.cpp` copied to the Mac (they are now in the repo)
- [x] 3d 2d/8f Windows: verify `windows-debug/release` presets (MSVC `/W4 /WX`) and the `FindRobotpyNative` DLL/import-library layout on a Windows host; beta `win_amd64` wheels exist; needed before the `release.yml` Windows job can be trusted - **Done (Windows 11, VS 2022 Build Tools 17.14, MSVC 19.44, Python 3.14.4 and 3.15.2):** `cmake --workflow --preset windows-ci` passes on both Pythons (3/3 tests, ruff/mypy/clang-format clean). Fixes needed: `/wd4127` (C4127 inside the `WPILIB_ReportError` macro); `CMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL` because the debug CRT crashed every call into the release-built robotpy DLLs (`MemoryError: bad array new length`); the WPILib DLLs are copied next to `cpy6107_framework_tests` (`TARGET_RUNTIME_DLLS`; there is no rpath on Windows); `lint-cpp-tidy` is skipped under MSVC (the MSVC STL needs Clang 20+, clang-tidy is 19; Linux CI runs it). `windows-release` was not run
- [x] 3e Release rehearsal (PLAN-2 11f, 3e): after 1, 2 and 3a–3d, dry-run a tag to TestPyPI with the full six-wheel matrix (windows x64, linux x86_64, linux aarch64 × 3.14/3.15) plus sdist; `release.yml` has never run on GitHub; also needs the PyPI trusted-publisher setup (**maintainer**) - **Local part done:** the Windows job steps were reproduced on the host (`check_release.py`, isolated `python -m build --wheel`, clean-venv pytest): `cpy6107-2027.1.0b1.post1-cp314-cp314-win_amd64.whl` and `-cp315-cp315-win_amd64.whl` each give 36 passed, 2 skipped. Still open: the GitHub run, TestPyPI and trusted publishing. Linux wheels were also rehearsed locally: x86_64 on `supermicro` and aarch64 on the CM5 (`cp314` and `cp315` each, 36 passed, 2 skipped), so all six wheels plus the sdist build and test; only macOS is not in the release matrix - **Done 2026-12-21:** PR #2 (`wpilib-beta-1`) merged to main; the release ran and TestPyPI has `2027.1.0b1.post1` with all six wheels (win_amd64, manylinux x86_64 and aarch64, cp314 and cp315) plus the sdist. The maintainer reports it is on PyPI too; the PyPI JSON API still listed `2027.0.0a8.post16` as the latest when checked, so confirm the beta there

## Step 4 — asyncio support (parked; design first)
Prerequisite: Step 1 done (stable loop API); independent of Steps 2–3.
- [ ] 4a Design note: loop-on-thread model, `addPeriodicAsync`, bounded hand-off queue, cancellation on `endCompetition()`
- [ ] 4b Prototype behind an experimental API; tests; docs section marked experimental

## Step 5 — Free-threading, 3.14t / 3.15t (parked)
Prerequisite: Step 2 (per-version builds); blocked externally on cp314t/cp315t `wpilib` wheels (none
in 2027.1.0b1).
- [ ] 5a Test the full package with `PYTHON_GIL=0` and add a CI job once those wheels exist. Partial today: `scripts/check_freethreaded.sh` tests the bare extension on 3.14t against the native wheels
- [ ] 5b Re-run the thread-safety audit (`python/cpy6107/_robot.py`, hook atomics, pre-start-only `SetWatchdogTimeout`) after the Step 1 hook changes; refresh the `USER-GUIDE.md` threading section if the API changed

## Dependencies
```
1.1 (1a–1f) ──► 1.2 (1g → 1h → 1i → 1j; 1k) ──► 1.3 (1l, 1m) ──► Step 3e
     │                                              ▲
     ├──► 1.4 docs (1n, 1o; 1o is finished after 1.2) ┘ (1m needs 1n)
     ├──► Step 2 (2a needs 1f; 2b needs 1e; 2f needs 1a)
     └──► Step 3 (3a needs 1a and 2f; 3b needs 3a)
1p (5f) has no prerequisites (maintainer, any time).
Step 3: 3c and 3d are independent of each other; 3e needs 1, 2 and 3a–3d (or the platform is dropped from the matrix).
Step 4 needs 1.2. Step 5 needs Step 2 and external robotpy wheels; 5b needs 1h/1i.
```
Within Step 1, 1b/1c depend on 1a; 1e must be decided before 1g (it decides whether a compat
switch stays); 1h before 1i (bindings wrap the C++ names); 1j after 1i; 1l after 1g–1j.

## Completed in PLAN-2 (kept for reference)
- Housekeeping, one-command build/lint/test (CMake presets, `*-ci` workflows).
- Packaging: wheel strategy (glibc 2.41, `manylinux_2_41`), `release.yml`, `RELEASING.md`, CHANGELOG.
- lib_6107 integration (4a–4g, **4g now done**: works in lib_6107), snake_case API, `RobotBase` state queries.
- End-user docs, CONTRIBUTING/SECURITY/CODE_OF_CONDUCT, issue/PR templates, README (5a–5e).
- CI hardening: coverage, sanitizers, hook-error policy, overrun callback, jitter benchmark.
- SystemCore: aarch64 native libraries, `systemcore-arm64` cross-compile, native CM5 run (a8).
- a7/a8 support, `LoopBody` sync script, Doxygen docs/skill, `frequency == 0` fix.
- Free-threading groundwork (`FREE_THREADED`, atomics, tests) and Python 3.15 wheels/CI (a8).
