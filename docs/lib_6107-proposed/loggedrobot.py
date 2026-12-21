"""LoggedRobot on top of cpy6107.TimedCommandRobot (proposed replacement)."""

import contextlib

from cpy6107 import LoopTiming, TimedCommandRobot
from wpilib import RobotBase
from wpimath.units import seconds

from lib_6107.pykit.logger import Logger
from lib_6107.pykit.timeutil import fpga_time_us

#: Default main loop period in seconds (20 ms = 50 Hz)
DEFAULT_PERIOD: seconds = 0.02


class LoggedRobot(TimedCommandRobot):
    """Robot base class with pykit logging around every main-loop cycle.

    The loop, its HAL notifier and its overrun watchdog live in C++ (``TimedCommandRobot``), so
    ``set_watchdog_timeout()`` really changes when an overrun is reported. Logging runs in the
    ``before_user_loop`` / ``after_user_loop`` hooks, outside the watchdog window.
    """

    #: Class-level default loop period in seconds
    default_period = DEFAULT_PERIOD

    def __init__(self, period: seconds = DEFAULT_PERIOD, watchdog_timeout: seconds | None = None):
        super().__init__(period)
        if watchdog_timeout is not None:
            self.set_watchdog_timeout(watchdog_timeout)
        self._period = period
        self._is_simulation = RobotBase.is_simulation()
        self.init_end = 0.0

    @property
    def period(self) -> seconds:
        return self._period

    def robot_init(self) -> None:
        """One-time initialization hook, called by start_competition() before the main loop."""

    def start_competition(self) -> None:
        self.robot_init()
        if self._is_simulation:
            self.simulation_start()

        self.init_end = RobotController.get_monotonic_time()
        Logger.periodic_after_user(self.init_end, 0)
        print("Robot startup complete!")

        Logger.start_receiver()
        super().start_competition()  # runs until end_competition()

    def before_user_loop(self) -> None:
        Logger.periodic_before_user()

    def after_user_loop(self, timing: LoopTiming) -> None:
        with contextlib.suppress(Exception):  # HACK: exception work around when in match (FMS Active)
            Logger.periodic_after_user(int(timing.user_time * 1e6), int(timing.pre_user_time * 1e6))
