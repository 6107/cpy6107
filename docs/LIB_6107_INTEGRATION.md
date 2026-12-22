# Using cpy6107 from lib_6107

`lib_6107.pykit.LoggedRobot` re-implements the main loop in Python, but the overrun watchdog it
creates is not the one `IterativeRobotBase` checks (that member is private), so its timeout can
never be set. `cpy6107.TimedCommandRobot` owns the loop and its watchdog in C++, so
`set_watchdog_timeout()` works and logging runs in `before_user_loop` / `after_user_loop`.

Status: the replacement below was run against lib_6107's whole test suite on WPILib 2027.1-1.0-beta
(see "Verification"). **lib_6107 itself has not been edited**; the proposed files live in
`docs/lib_6107-proposed/`.

## 1. Dependency

lib_6107 already requires `wpilib >= 2027.1-1.0-beta`, which is what cpy6107 is built for. Add to
lib_6107's `pyproject.toml`:

```toml
dependencies = [
    ...
    "cpy6107 == 2027.1.0b1.post2",   # keep in step with the robotpy beta
]
```

* **Pin policy.** cpy6107 versions are `<wpilib version>.postN` and each release pins
  `wpilib==<that version>` exactly (the C++ ABI is tied to it). Bump lib_6107's `wpilib`,
  `robotpy-*` and `cpy6107` lines together; `pip` will refuse a mismatch.
* **Hard dependency vs optional extra.** Recommended: a hard dependency, because
  `LoggedRobot` is the base class of every robot. An extra
  (`cpy6107 = ["cpy6107==..."]`) only makes sense if you keep the old `LoggedRobot` as a
  fallback, which doubles the code paths; not recommended.
* **Platforms.** Wheels are Linux x86_64 / glibc >= 2.41 (as is the `wpihal` wheel) for now. Until
  they are on PyPI, install the wheel from `dist/` (see `docs/RELEASING.md`).

## 2. Migrating `LoggedRobot`

Replacement: `docs/lib_6107-proposed/loggedrobot.py`. Key changes against the current file:

| Current | Proposed |
| --- | --- |
| Base `wpilib.IterativeRobotBase`, hand-written notifier loop | Base `cpy6107.TimedCommandRobot`; the loop is C++ |
| `self.watchdog = Watchdog(...)` (no effect) | `set_watchdog_timeout(seconds)` or `LoggedRobot(period, watchdog_timeout=...)` |
| `_loop_func()` wrapped by `Logger.periodic_before_user/after_user` | `before_user_loop()` / `after_user_loop(timing)` do the same, outside the watchdog window |
| `use_timing`, `_notifier`, `_next_cycle_us`, `print_overrun_message` | removed (the C++ loop reports overruns itself) |
| Timing from `fpga_time_us()` deltas | `timing.pre_user_time`, `timing.user_time` (seconds; passed on as microseconds) |

`Robot` in lib_6107 needs **no change**: it overrides `robot_init`, `simulation_init`,
`robot_periodic`, `end_competition` and the mode hooks. **Rename the beta hooks:** `simulation_init` -> `simulation_start`, `*_init` -> `*_start`, `*_exit` -> `*_end` (the beta renamed them and cpy6107 keeps no aliases; `robot_init` is not a hook and is unchanged). It runs
`CommandScheduler.run()` itself in `robot_periodic`, so do **not** also call `set_scheduler()`
(the scheduler would run twice). If you would rather move it out of `robot_periodic`, call
`self.set_scheduler(CommandScheduler.get_instance().run)` in `Robot.__init__` and delete the
`.run()` call; the scheduler then gets its own slot 5 ms after the main loop, as
`commands2.TimedCommandRobot` does.

Things that differ from `IterativeRobotBase` and affect lib_6107:

* `TimedCommandRobot` is not a `wpilib.RobotBase` subclass in Python. The `is_enabled()`,
  `is_disabled()`, `is_autonomous[_enabled]()`, `is_teleop[_enabled]()`, `is_utility[_enabled]()`,
  `is_real()`, `is_simulation()`, `get_opmode()` and `get_opmode_id()` queries are provided (they
  were needed by `RobotStatistics`); `isinstance(robot, wpilib.IterativeRobotBase)` is False.
* Method names are the 2027 snake_case names, matching lib_6107.
* Exceptions raised in a hook propagate out of `start_competition()`, so keep the existing
  `contextlib.suppress` around `Logger.periodic_after_user`.
* Tests that exercised the old internals (`_loop_func`, `_notifier`) need rewriting; see
  `docs/lib_6107-proposed/test_loggedrobot.py`.

### Diff summary for `src/lib_6107/pykit/loggedrobot.py`

```diff
-from wpilib import IterativeRobotBase, RobotBase, Watchdog
+from cpy6107 import LoopTiming, TimedCommandRobot
+from wpilib import RobotBase
-class LoggedRobot(IterativeRobotBase):
+class LoggedRobot(TimedCommandRobot):
-        super().__init__(period)
-        ... notifier, watchdog, _next_cycle_us ...
+        super().__init__(period)
+        if watchdog_timeout is not None:
+            self.set_watchdog_timeout(watchdog_timeout)
-        while True: ... hal.set_notifier_alarm / wait_for_object / self._loop_func() ...
+        super().start_competition()     # C++ loop; logging is in the two hooks below
+    def before_user_loop(self): Logger.periodic_before_user()
+    def after_user_loop(self, timing): Logger.periodic_after_user(...)
```

## 3. Building and testing both projects together

cpy6107 needs glibc >= 2.41, so use the Docker image (`docs/INSTALL.md`):

```bash
docker/run.sh docker/build-dist.sh                   # builds dist/cpy6107-*.whl
docker/test-lib6107.sh --python 3.15 -- tests        # lib_6107 tests, unmodified lib_6107 (needs 3.15)
docker/test-lib6107.sh \
    --overlay docs/lib_6107-proposed/loggedrobot.py=src/lib_6107/pykit/loggedrobot.py \
    --overlay docs/lib_6107-proposed/test_loggedrobot.py=tests/pykit/test_loggedrobot.py \
    -- tests                                         # with the proposed LoggedRobot
```

`docker/test-lib6107.sh` copies `../lib_6107` to a scratch directory (`--lib` to change the path),
applies the overlays there, installs the wheel and lib_6107 into a throw-away venv and runs pytest.
Nothing in lib_6107 is modified.

On a glibc >= 2.41 host, in one venv: `pip install cpy6107-*.whl -e ../lib_6107` then
`pytest` in each repository.

## 4. Verification (WPILib 2027.1-1.0-beta, Docker)

The table below predates the hook renames (1h/1i) and must be re-run (step 1m).

| Run | Result |
| --- | --- |
| lib_6107 as is (current `LoggedRobot`) | 1041 passed, 5 failed, 21 skipped |
| with the proposed `LoggedRobot` + rewritten `test_loggedrobot.py` | 1044 passed, 3 failed, 21 skipped |

The 3 remaining failures are `tests/pykit/test_logger.py::TestLoggerPeriodicAfterUser::*`; they
fail identically without cpy6107 (they are lib_6107 test issues). The 2 old `LoggedRobot` failures
(`_notifier` attribute) disappear with the rewrite.

Not verified: a real robot / SystemCore (aarch64 wheels do not exist yet), a match with the FMS,
and overrun behaviour of the full robot code under load.

## 5. Example

`examples/command_robot/robot.py` is a self-contained command-based robot on
`TimedCommandRobot`; `tests/python/test_example_robot.py` runs it in simulation (needs the 2027.1 wheels).
