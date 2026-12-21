# Keeping `LoopBody()` in sync with WPILib

`TimedCommandRobot::LoopBody()` re-implements `IterativeRobotBase::LoopFunc()` because the base members
are private (see `docs/upstream-issues.md`). After every WPILib bump, or any edit to `LoopBody()`:

```bash
docker/run.sh python scripts/check_loopfunc.py            # tag derived from the installed wpilib
docker/run.sh python scripts/check_loopfunc.py v2027.1-1.0-beta
```

The script normalises both bodies (member prefixes, `m_watchdog` vs `watchdog_`, `m_loopOverrunAlert` vs
`loop_overrun_alert_`, comments, whitespace) and prints the remaining diff.

## Expected differences

| Upstream | cpy6107 | Why |
| --- | --- | --- |
| `TunableRegistry::Update()` + epoch | `UpdateTelemetry(watchdog_)` | normalised by the script; same call and epoch |
| `m_loopOverrunAlert` (`iterativerobot-loop-overrun`) | `loop_overrun_alert_` (`cpy6107-loop-overrun`) | own alert with its own ID so both can exist |
| watchdog callback `m_loopOverrunAlert.Set(true)` | `ReportLoopOverrun()` sets the alert, then reports | also invokes the user overrun callback |

`LoopBody()` is expected to report "matches upstream" at the tag in `pyproject.toml`'s `wpilib` pin.

## Beta 2027.1 order (for reference)

refresh data and reset watchdog, read control word, `DriverStationConnected`, mode `End`/`Start`,
`HAL_ObserveUserProgram`, `EnabledPeriodic` (if enabled), mode periodic, `RobotPeriodic`,
tunables update, `SimulationPeriodic`, disable watchdog, NT flush, print epochs if expired,
set overrun alert.
