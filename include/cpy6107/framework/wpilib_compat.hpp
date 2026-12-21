// ------------------------------------------------------------------------
//      o-o      o                o
//     /         |                |
//    O     o  o O-o  o-o o-o     |  oo o--o o-o o-o
//     \    |  | |  | |-' |   \   o | | |  |  /   /
//      o-o o--O o-o  o-o o    o-o  o-o-o--O o-o o-o
//             |                           |
//          o--o                        o--o
//                        o--o      o         o
//                        |   |     |         |  o
//                        O-Oo  o-o O-o  o-o -o-    o-o o-o
//                        |  \  | | |  | | |  |  | |     |
//                        o   o o-o o-o  o-o  o  |  o-o o-o
//
//    Jemison High School - Huntsville Alabama
// ------------------------------------------------------------------------

#pragma once

/// @file
/// @brief WPILib 2027 release adapter.
///
/// The framework layer re-implements parts of wpi::TimedRobot / wpi::IterativeRobotBase, whose
/// internals change between WPILib releases. Everything release-specific is isolated here and in
/// the "release-specific" section of src/framework/timed_command_robot.cpp.
///
/// Supported: robotpy / WPILib 2027.1.0b1 (allwpilib `v2027.1-1.0-beta`) only. The alpha-6 and
/// alpha-8 releases are no longer supported.

#include <wpi/system/RobotController.hpp>

#include <chrono>

namespace cpy6107::framework::compat {

/// Resolution of the HAL monotonic clock and of PeriodicPriorityQueue start times.
using MonotonicDuration = std::chrono::nanoseconds;

/// @brief Returns the HAL monotonic time, widened to nanoseconds.
///
/// @return Time since an arbitrary fixed epoch; resolution is MonotonicDuration.
/// @note Thread-safe and does not throw.
[[nodiscard]] inline std::chrono::nanoseconds MonotonicNow() noexcept {
    return MonotonicDuration{
        static_cast<MonotonicDuration::rep>(wpi::RobotController::GetMonotonicTime())};
}

} // namespace cpy6107::framework::compat
