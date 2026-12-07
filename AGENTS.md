# AGENTS.md — Autonomous Coding Agent Workflow

## Environment Setup & Build Commands
This repository uses `CMakePresets.json` and `scikit-build-core`. Always verify changes by building both the C++ test suite and the Python extension.

WPILib comes from the `robotpy-native` wheels (a8 primary via `docker/run.sh`, which provides glibc 2.41; the Ubuntu 24.04 host `.venv` can only install a6), not from source. Create a Python 3.14 venv first (see `docs/INSTALL.md`) and put it on `PATH`:
```bash
export PATH=$PWD/.venv/bin:$PATH   # CMake finds the native libraries via this Python
```

### Docker (a8, glibc 2.41) — use this when the host glibc is < 2.41
```bash
docker/run.sh                                           # cmake --workflow --preset linux-ci
docker/run.sh --wpilib 2027.0.0a6 cmake --workflow --preset linux-clang-ci
docker/run.sh --python 3.15 cmake --workflow --preset linux-ci   # Python 3.15 (wheels are per-interpreter, not abi3; unverified)
```
Build output goes to `build-docker/<version>/`. Both a6 and a8 must pass before finishing a change that touches `src/framework`, `bindings` or `cmake`. After editing `LoopBody()`, run `python scripts/check_loopfunc.py <allwpilib tag>`.

### Linux (Ubuntu 24.04+)
* **Everything (configure, build, lint, C++ + Python tests) in one command:**
  ```bash
  cmake --workflow --preset linux-ci          # or linux-clang-ci
  cmake --build --preset linux-debug-check    # same, on an already configured tree
  ```
  Individual targets: `dev` (build all), `format`, `lint`, `lint-cpp`, `lint-py`, `check` (dev + lint + ctest, which includes the pytest suite as `python_tests`). Presets: `linux-debug-{dev,lint,check,format}`, `linux-clang-debug-*`.
* **Configure & Build C++ Tests (GCC 14+):**
  ```bash
  cmake --preset linux-debug
  cmake --build --preset linux-debug
  ctest --preset linux-debug --output-on-failure
  ```
* **Configure & Build C++ Tests (Clang 19+):**
  ```bash
  cmake --preset linux-clang-debug
  cmake --build --preset linux-clang-debug
  ctest --preset linux-clang-debug --output-on-failure
  ```
* **Build & Test Python Package:**
  ```bash
  pip install --no-build-isolation --no-deps -ve .   # --no-deps: host wpilib may differ from the a8 pin
  pytest tests/python      # enforces >= 70% coverage
  ```
* **Free-threaded (3.14t) check of the bare extension** (robotpy `wpilib` has no cp314t wheels yet):
  ```bash
  docker/run.sh bash scripts/check_freethreaded.sh
  ```
* **C++ coverage (GCC only):**
  ```bash
  cmake --preset linux-coverage && cmake --build --preset linux-coverage
  cmake --build --preset linux-coverage --target coverage
  ```

### Windows 11, macOS and SystemCore (aarch64)
* `windows-*` and `macos-*` presets exist but are **unverified** (no Windows/macOS host has run them; see `docs/PLAN-2.md`, steps 2d and 7b). Treat them as drafts; do not claim they pass.
* aarch64 (Debian 13, e.g. the CM5) builds and tests natively with `cmake --workflow --preset linux-ci`. From an x86 host, `bash scripts/fetch_aarch64_native.sh` then `cmake --preset systemcore-arm64 -DROBOTPY_NATIVE_DIR=<dir>/native` cross-compiles core + framework (see `docs/INSTALL.md`).

## Agent Verification Checklist
Before completing any task or submitting a PR, you MUST verify:
1. **Zero Warning Policy:** All C++23 targets compile cleanly under `-Wall -Wextra -Wpedantic -Werror` (GCC/Clang) and `/W4 /WX` (MSVC, once a Windows preset exists).
2. **Formatting & Linting:** C++ passes `clang-format --dry-run --Werror` and `clang-tidy`; Python passes `ruff check`, `ruff format --check`, and `mypy`.
3. **Header Hygiene:** No file in `include/` or `src/` includes `<nanobind/nanobind.h>` or `<Python.h>`.
4. **Stub Regeneration:** Any changes to `bindings/module.cpp` compile cleanly and regenerate updated `.pyi` stubs without errors.
5. **Tests Pass:** Both `ctest` and `pytest` exit with status code `0`.
6. **Coverage:** `cmake --build --preset linux-coverage --target coverage` and `pytest` (which enforces `--cov-fail-under=70`) both succeed.
7. **Documentation:** New or changed public/protected C++ APIs carry triple-slash Doxygen comments (`@brief`, `@param`, `@return`, `@throws`, `@note`/`@warning` for threading, lifetime and UB) per `.github/instructions/documentation.instructions.md`. Use `include/cpy6107/framework/timed_command_robot.hpp` as the model. There is no Doxygen CI job yet; run `cmake --build --preset linux-debug --target docs` (needs `doxygen`) locally, and Clang builds enforce `-Wdocumentation`. The `.github/skills/document-api` skill automates writing and auditing these comments.
