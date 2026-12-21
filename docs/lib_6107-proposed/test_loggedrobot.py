"""Tests for LoggedRobot on top of cpy6107.TimedCommandRobot."""

import threading
from unittest.mock import patch

from lib_6107.pykit.loggedrobot import LoggedRobot


class CountingRobot(LoggedRobot):
    def __init__(self, stop_after: int) -> None:
        super().__init__(period=0.01)
        self.loops = 0
        self.stop_after = stop_after

    def robot_periodic(self) -> None:
        self.loops += 1
        if self.loops >= self.stop_after:
            self.end_competition()


def run_with_timeout(robot: LoggedRobot, timeout: float = 5.0) -> None:
    thread = threading.Thread(target=robot.start_competition, daemon=True)
    with patch("lib_6107.pykit.loggedrobot.Logger") as logger:
        thread.start()
        thread.join(timeout)
    assert not thread.is_alive(), "main loop did not exit after end_competition()"
    return logger


def test_end_competition_is_idempotent():
    robot = CountingRobot(1)
    robot.end_competition()
    robot.end_competition()


def test_main_loop_runs_until_end_competition():
    robot = CountingRobot(3)
    run_with_timeout(robot)
    assert robot.loops >= 3


def test_logger_brackets_every_cycle():
    robot = CountingRobot(3)
    logger = run_with_timeout(robot)
    assert logger.periodic_before_user.call_count >= 3
    assert logger.periodic_after_user.call_count >= 3


def test_watchdog_timeout_is_settable():
    robot = CountingRobot(1)
    robot.set_watchdog_timeout(0.25)
    assert robot.get_watchdog_timeout() == 0.25
    assert LoggedRobot(period=0.02, watchdog_timeout=0.1).get_watchdog_timeout() == 0.1
    assert robot.period == 0.01
