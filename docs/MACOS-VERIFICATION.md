# macOS verification (PLAN-3 step 3c)

No macOS machine is reachable over SSH, so the macOS checks are scripts that you run by hand on a Mac.
They write logs that are copied back and checked on the development machine. The macOS presets
(`macos-debug`, `macos-release`, `macos-ci`) and the `@loader_path` rpath for the robotpy libraries
(`CMakeLists.txt`) are **unverified** until the logs from a run say otherwise.

## What you need on the Mac

* Apple Silicon (or Intel) Mac with the Xcode Command Line Tools (`xcode-select --install`), which
  provide Apple clang with C++23 support.
* Python 3.14 and/or 3.15 (python.org, pyenv or `uv`; `uv` can fetch a version if none is installed).
* Internet access to PyPI (the robotpy wheels, `cmake`, `ninja`, `nanobind`). Homebrew is **not**
  needed: `cmake` and `ninja` are installed into the virtual environments from PyPI.
* The robotpy `2027.1.0b1` macOS wheels (`macosx_13_0_universal2`) must be installable on your OS.
  A corporate package mirror that blocks pre-releases or PyPI will make step 2 fail (see the log).

## Run

Copy the whole source tree to the Mac (no `build*`, `.venv*` or `dist*` directories needed), then:

```bash
cd cpy6107
bash scripts/macos/run_all.sh                       # 3.14 and 3.15, whichever are available
bash scripts/macos/run_all.sh --python 3.15         # one version only
bash scripts/macos/run_all.sh --python 3.15=/opt/homebrew/bin/python3.15
```

It takes roughly 10-20 minutes. Each step is also runnable on its own (`01_environment.sh`,
`02_setup_python.sh <ver>`, `03_cmake_presets.sh <ver>`, `04_wheel.sh <ver>`, `05_collect.sh`).
A failing step does not stop the later ones.

| Script | What it checks |
| --- | --- |
| `01_environment.sh` | macOS/Xcode/clang versions, tools, Python versions; snapshots the source tree |
| `02_setup_python.sh` | venv per Python, the `wpilib` pin and build tools install; macOS wheel tags; `lipo`/`otool` of every robotpy native dylib |
| `03_cmake_presets.sh` | `cmake --workflow --preset macos-ci` (configure, build with `-Werror`, ctest incl. pytest), the `macos-release` preset, and the extension's rpath and linked libraries |
| `04_wheel.sh` | builds a wheel, checks it has a `macosx` tag and an `@loader_path/../native/...` rpath, installs it into a clean venv and runs `tests/python` against it |
| `05_collect.sh` | `SUMMARY.md`, list of files you changed on the Mac, and a `macos-logs-<timestamp>.tar.gz` |

## Send back

* `macos-logs-<timestamp>.tar.gz` (everything under `macos-logs/<timestamp>/`; `SUMMARY.md` first).
* Any source files you changed on the Mac to fix a failure: `files-changed-on-mac.txt` in the logs
  lists them, and `git-diff.patch` is included when the tree is a git checkout.

## If something fails

Open `macos-logs/<timestamp>/<step>.log`; the first error is usually enough. Typical causes and
where to look:

* `01-prerequisites`: missing Command Line Tools or Python.
* `02-*-install`: the wheel or a pre-release is not available through your index (`pip` error text).
* `03-*-debug-ci`: compiler errors (Apple libc++ may lack a C++23 library feature, or a header path
  differs). The fix belongs in `src/`, `include/` or `CMakeLists.txt`.
* `03-*-extension-inspect` / `04-*-inspect-wheel`: rpath not set, so the robotpy dylibs cannot be found.
* `04-*-pytest-wheel`: runtime import failure; the log shows the `dlopen` message.

When asking Copilot on the Mac to fix a failure, give it the log, `docs/PLAN-3.md` step 3c, and
this instruction: keep the change minimal, keep `-Wall -Wextra -Wpedantic -Werror` clean, do not
break the Linux build, and re-run `bash scripts/macos/run_all.sh` afterwards.

## What the returned logs let us tick

| Result | PLAN-3 effect |
| --- | --- |
| `03-*-debug-ci` and `03-*-release` PASS | `macos-debug/release/ci` presets verified (3c) |
| `03-*-extension-inspect` and `04-*-inspect-wheel` PASS | macOS rpath for the robotpy libraries verified (3c) |
| `04-*-pytest-wheel` PASS | the macOS wheel works for that Python (3c, 3e matrix) |
| all PASS on 3.14 and 3.15 | remove `continue-on-error` from the `macos-simulation` CI job once it is green on GitHub, and decide whether to add macOS wheels to `release.yml` |
