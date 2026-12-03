"""robotpy's robot.py loader must recognise a subclass of cpy6107.TimedCommandRobot.

robotpy (``robotpy.main._load_robot_class``) keeps only classes that are defined in robot.py *and*
satisfy ``issubclass(cls, wpilib.RobotBase)``. A plain nanobind class never does (its metaclass is
``nanobind.nb_type`` and its MRO is just ``(cls, object)``), which is why TimedCommandRobot is a
Python subclass of ``wpilib.IterativeRobotBase`` that drives a private C++ engine.
"""

from __future__ import annotations

import importlib.util
import inspect
import sys
from collections.abc import Iterator
from pathlib import Path

import pytest
import wpilib

from cpy6107 import TimedCommandRobot, _cpy6107

ROBOT_SOURCE = """\
import cpy6107


class Robot(cpy6107.TimedCommandRobot):
    pass
"""


def find_robot_classes(module: object, modname: str) -> list[tuple[str, type]]:
    """The class selection from robotpy's _load_robot_class()."""
    robot_classes = []
    for k in dir(module):
        try:
            v = getattr(module, k)
        except AttributeError:
            continue
        if (
            inspect.isclass(v)
            and issubclass(v, wpilib.RobotBase)
            and getattr(v, "__module__", None) == modname
        ):
            robot_classes.append((k, v))
    return robot_classes


@pytest.fixture
def robot_py(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Iterator[Path]:
    path = tmp_path / "robot.py"
    path.write_text(ROBOT_SOURCE)
    monkeypatch.syspath_prepend(str(tmp_path))
    yield path
    sys.modules.pop("robot", None)


def load_module(path: Path) -> object:
    spec = importlib.util.spec_from_file_location("robot", path)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    sys.modules["robot"] = module
    spec.loader.exec_module(module)
    return module


def test_user_robot_is_found_by_robotpy_selection(robot_py: Path) -> None:
    module = load_module(robot_py)
    found = find_robot_classes(module, "robot")
    assert [name for name, _ in found] == ["Robot"]
    robot_class = found[0][1]
    assert issubclass(robot_class, TimedCommandRobot)
    assert issubclass(robot_class, wpilib.IterativeRobotBase)


def test_imported_library_class_is_not_selected(robot_py: Path) -> None:
    # An import exposes TimedCommandRobot in robot.py, but it is defined in cpy6107.
    robot_py.write_text("from cpy6107 import TimedCommandRobot\n" + ROBOT_SOURCE)
    module = load_module(robot_py)
    assert hasattr(module, "TimedCommandRobot")
    assert [name for name, _ in find_robot_classes(module, "robot")] == ["Robot"]


def test_raw_nanobind_engine_is_not_a_robot_base() -> None:
    # Documents why the Python wrapper exists: a nanobind type cannot be a wpilib.RobotBase.
    engine = _cpy6107.TimedCommandRobot
    assert not issubclass(engine, wpilib.RobotBase)
    assert type(engine).__name__ == "nb_type"
    with pytest.raises(TypeError, match="metaclass conflict"):
        type("Both", (engine, wpilib.IterativeRobotBase), {})


def test_real_robotpy_loader_accepts_the_robot(
    robot_py: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    robotpy_main = pytest.importorskip("robotpy.main")
    loader = getattr(robotpy_main, "_load_robot_class", None) or getattr(
        robotpy_main, "_load_robot_function", None
    )
    if loader is None:
        pytest.skip("robotpy.main has no robot class loader")
    monkeypatch.setattr(robotpy_main, "robot_py_path", robot_py)
    monkeypatch.setattr(robotpy_main, "_enable_faulthandler", lambda: None, raising=False)

    robot_class = loader()

    assert robot_class.__name__ == "Robot"
    assert issubclass(robot_class, wpilib.RobotBase)
