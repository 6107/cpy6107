"""Free-threading (Python 3.14t) checks for the native extension.

The thread-hammering test also runs on GIL builds. On a free-threaded interpreter the module must
not re-enable the GIL. The robotpy ``wpilib`` wheels have no ``cp314t`` build yet, so the extension
can be loaded straight from a build tree: set ``CPY6107_EXT`` to the ``_cpy6107*.so`` path and
``CPY6107_HAL_LIB`` to ``libwpiHal.so`` (see ``scripts/check_freethreaded.sh``), then run
``pytest -o addopts="" tests/python/test_free_threading.py``.
"""

from __future__ import annotations

import ctypes
import importlib.util
import os
import sys
import sysconfig
import threading
import time
from types import ModuleType
from typing import Any

import pytest

FREE_THREADED = bool(sysconfig.get_config_var("Py_GIL_DISABLED"))


def _load_extension() -> ModuleType:
    path = os.environ.get("CPY6107_EXT")
    if path:
        # Without `import wpilib` nothing initializes the HAL, which the robot constructor needs.
        hal = ctypes.CDLL(os.environ["CPY6107_HAL_LIB"], mode=ctypes.RTLD_GLOBAL)
        assert hal.HAL_Initialize(500, 0)
        spec = importlib.util.spec_from_file_location("_cpy6107", path)
        assert spec is not None
        assert spec.loader is not None
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module
    from cpy6107 import _cpy6107

    return _cpy6107


ext: Any = _load_extension()


@pytest.mark.skipif(not FREE_THREADED, reason="needs a free-threaded (3.14t) interpreter")
def test_importing_the_extension_keeps_the_gil_disabled() -> None:
    assert not sys._is_gil_enabled()


def test_config_and_counters_are_safe_to_use_from_many_threads() -> None:
    class Failing(ext.TimedCommandRobot):  # type: ignore[misc]
        def before_user_loop(self) -> None:
            raise RuntimeError("boom")

    robot = Failing(0.005, 0.001)
    loop = threading.Thread(target=robot.start_competition, daemon=True)
    stop = threading.Event()
    errors: list[BaseException] = []

    def hammer() -> None:
        try:
            while not stop.is_set():
                robot.set_hook_error_policy(ext.HookErrorPolicy.LOG_AND_CONTINUE)
                # set_watchdog_timeout is pre-start only (wpi::Watchdog is not safe to retune live).
                assert robot.get_watchdog_timeout() > 0.0
                assert robot.get_hook_error_policy() == ext.HookErrorPolicy.LOG_AND_CONTINUE
                robot.get_hook_error_count()
                robot.get_loop_start_time()
                time.sleep(0.0005)  # lets the loop thread win the GIL on GIL builds
        except BaseException as exc:
            errors.append(exc)

    workers = [threading.Thread(target=hammer) for _ in range(4)]
    loop.start()
    for worker in workers:
        worker.start()
    deadline = time.monotonic() + 5.0
    while robot.get_hook_error_count() < 5 and time.monotonic() < deadline:
        time.sleep(0.01)
    stop.set()
    for worker in workers:
        worker.join(5.0)
    robot.end_competition()
    loop.join(5.0)

    assert not errors
    assert not loop.is_alive()
    assert robot.get_hook_error_count() >= 5
