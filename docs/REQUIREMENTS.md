# Software Requirements Specification — `cpy6107` (FRC 2027)

## 1. Purpose & Scope
`cpy6107` provides reusable control, estimation, and hardware abstraction components for FRC 2027 robot applications.
- **Robot Runtime Client:** Runs in production on the **SystemCore** controller (Raspberry Pi Compute Module 5, ARM64 Linux).
- **Simulation Hosts:** Runs under desktop robot simulation on **Windows 11**, **Ubuntu Linux**, and **macOS**.

## 2. Target Platforms & Toolchains
- **Target Hardware:** SystemCore (ARM64 Cortex-A76, Linux, RP2350 Smart IO coprocessor).
- **Simulation Hosts:** Windows 11 (MSVC / VS 2023), Ubuntu 24.04+ (GCC 14+), macOS 14+ (Apple Clang).
- **Language & Build:** ISO C++23, CMake 3.28+, Ninja, WPILib 2027 (`wpiutil`, `wpimath`, `wpilibc`, `hal`), and host unit testing via CTest.

## 3. Architectural Boundaries
1. **Core Layer (`include/cpy6107/core/`, `src/core/`):** Pure C++23 algorithms (robot framework, kinematics, state estimators, filters, state machines). Zero dependencies on WPILib HAL or OS-specific headers.
2. **HAL & Device Layer (`include/cpy6107/hal/`, `src/hal/`):** Thin adapters wrapping WPILib 2027 CAN and Smart IO interfaces using `wpi::` namespaces.
3. **Simulation Layer (`include/cpy6107/sim/`, `src/sim/`):** Desktop simulation hooks backed by `wpi::sim::SimDevice` so simulated robot code on Windows 11, Ubuntu, and macOS exercises the exact same high-level API as SystemCore.

## 4. Non-Functional & Real-Time Constraints
- **Deterministic Execution:** Periodic `Update(wpi::units::second_t dt)` methods must execute in bounded time with zero dynamic heap allocations after initialization.
- **Cross-Platform Parity:** Floating-point math, unit conversions, and configuration parsing must produce identical behavior across ARM64 SystemCore, Windows 11, Ubuntu, and macOS.
- **Strict Non-Goals:**
  - Support for pre-2027 roboRIO 1/2 hardware or legacy `frc::` namespaces.
  - Use of removed 2027 peripherals (SPI, Relays, Analog Outputs).

## 5. Initial Target

The initial target is to support python based robots that use the Commands V2 or Commands V3. For
robotpy in 2027, Commands V3 support is not yet available, but we what we do for Commands V2 in
this initial request should help significantly.

Traditionally this requires a python robots.py derived from the TimedCommandRobot which is a python
class that inherits from TimedRobot and adds the CommandSchedule.get_instance().run as a periodic function.

In the robot for our team (6107), we are using our own lib_6107 library that supports our own version
of pykit (located in the .../src/lib_6107/pykit subdirectory). To make use of this pykit, we had to create
our own LoggedRobot class that derived from the IterativeRobotBase and not the TimedRobot that is used
by other non-pykit users. This is because we needed access to the main loop found in StartCompetition 
method in order for proper logging and access to provide logging and calling the loop function.

The one drawback with this is that we also want access to the watchdog functionality found in TimedRobot,
but the 'watchdog' attribute is private.

For this request, I would like to produce a plan that can be executed in steps with proper review
and possible additional requirements added along the way.

  1) Review information on the internet related to:
     - wpilib's c/c++ TimedRobot, IterativeRobotBase, hal, watchdog, and notifier classes.
     - AdvantageScope's akit java application and LoggedRobot class which is a java version of what we are trying to do in python 
     - Our current lib_6107 LoggedRobot implementation that we hope to simplify with this library
  2) Examine the c++ TimedRobot and create our own TimedCommandRobot c++ class that has the following characteristics:
     - A C++ implementation that is based off of what is available in the python TimedCommandRobot
     - An access method to set the timeout of the 'watchdog' private member variable
  3) Create the proper 'nanobind' functions/utilities/... or what ever a python program needs to access this new class.
  4) Perform tests builds on this (Ubuntu 24.04) system to get the build system working and producing the proper artifacts, including any python artifacts.
  5) Provide unit test coverage for C++ and python code. Achieving overall 70% or greater coverage for each language is a good first goal
  6) Create markdown documentation in the top-level docs subdirectory that an intermedate to advanced python programmer can follow to make use of this library. Documentation should provide example code, diagrams, flowcharts, and sequence diagrams that will help programmers to understand this library.
  7) Create a makedown document with a TODO list in the docs subdirectory of additional suggestions or areas of improvements. Any future thoughts on support of python asyncio or python free-threading belong in this secondary markdown document instead of the documentation provide in step 6 above.

**NO CODE COMMITS TO ORIGIN**. Local repo pushes are helpful while testing out features and investigating bugs, but no pushes to github origins should be made. 

**Only modify code in this repository**. If changes or suggestions for other libraries, such as lib_6107, then add them to the secondary markdown document mentioned in step 7 above.

## 6. Caveats
The initial directory structure was based on some online-queries and code that I extracted and examined
but may not longer be applicable, please be aware of that and at the end of the requirements run, please note
any files that may be stale/deprecated and need to be removed. Ask me before removing them of course.

Also, I had generated some files with C++26 in mind but the 2027 wpilib code is focused on C++23, so some
stray/stale references to C++26 may be around. The target for now is C++23.  

For python, python 3.14 and later is currently the target. In the future, Python 3.14t (free-threaded) may be
desired. Keep that in mind but for now 3.14 (GIL enable) is the target. Also, the python used currently is
traditional synchronous and thread based, but in the future, support for asyncio python may be helpful, so
keep that in mind as well in our initial design.

# Resources

The latest full source of the wpilib is available at the following offset from the base of this
project:   ../allwpilib

The latest full source of the advantagekit is available at the following offset from the base of this
project:   ../AdvantageKit with the kit located in the 'akit' subdirectory.

The latest full source of the current lib_6107 is available at the following offset from the base of this
project:   ../lib_6107

Note that this lib_6107 is newer than what is available on github and it will be checked in soon
after additional changes are made.
