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

#include "cpy6107/framework/wpilib_compat.hpp"

#include <wpi/framework/IterativeRobotBase.hpp>
#include <wpi/hal/Types.h>
#include <wpi/internal/PeriodicPriorityQueue.hpp>
#include <wpi/system/Watchdog.hpp>
#include <wpi/units/frequency.hpp>
#include <wpi/units/time.hpp>
#include <wpi/util/Alert.hpp>

#include <atomic>
#include <chrono>
#include <cstdint>
#include <expected>
#include <functional>
#include <string_view>

namespace cpy6107::framework {

/// @brief Recoverable error codes returned by the framework layer through `std::expected`.
enum class FrameworkError : std::uint8_t {
    /// The requested watchdog timeout was not strictly positive (or was NaN).
    kInvalidTimeout,
};

/// @brief Time spent in the two phases of one main-loop cycle.
///
/// Passed to TimedCommandRobot::AfterUserLoop. Both values come from the HAL monotonic clock.
struct LoopTiming {
    /// Time spent in TimedCommandRobot::BeforeUserLoop().
    std::chrono::nanoseconds pre_user_time{};
    /// Time spent in the mode periodic, `RobotPeriodic()` and simulation periodic functions.
    std::chrono::nanoseconds user_time{};
};

/// @brief Action taken when a user hook throws.
///
/// Applies to TimedCommandRobot::BeforeUserLoop, TimedCommandRobot::AfterUserLoop and the
/// overrun callback. Only `std::exception`-derived exceptions are handled; any other thrown
/// type always propagates.
enum class HookErrorPolicy : std::uint8_t {
    /// Report the error, count it and keep the robot loop running (default).
    kLogAndContinue,
    /// Rethrow out of TimedCommandRobot::StartCompetition(), ending the robot program.
    kStop,
};

/// @brief Describes one loop cycle that exceeded the watchdog timeout.
///
/// Delivered to the callback registered with TimedCommandRobot::SetOverrunCallback.
struct OverrunInfo {
    /// Duration of `BeforeUserLoop()` plus the user loop body (excludes `AfterUserLoop()`).
    std::chrono::nanoseconds loop_time{};
    /// Watchdog timeout in effect when the overrun was detected.
    wpi::units::second_t timeout{0.0};
};

/// @brief Pure C++ alternative to a `std::function` for the command scheduler.
///
/// Implement Run() to call the scheduler's run method, then pass the object to
/// TimedCommandRobot::SetScheduler(SchedulerHook&).
///
/// @note Instances are neither copyable nor movable, so the address registered with the robot
///       stays valid for the object's whole lifetime.
/// @warning The robot stores a reference, not a copy. The hook must outlive the robot (or be
///          detached with TimedCommandRobot::ClearScheduler()); otherwise the next scheduler
///          slot is a use-after-free.
class SchedulerHook {
  public:
    SchedulerHook() = default;
    SchedulerHook(const SchedulerHook&) = delete;
    SchedulerHook& operator=(const SchedulerHook&) = delete;
    SchedulerHook(SchedulerHook&&) = delete;
    SchedulerHook& operator=(SchedulerHook&&) = delete;
    virtual ~SchedulerHook() = default;

    /// @brief Runs one scheduler iteration.
    ///
    /// Invoked once per robot period, at the scheduler offset, on the robot thread.
    ///
    /// @note Must not block; it shares the robot thread with the main loop. Exceptions are not
    ///       caught by the framework and propagate out of TimedCommandRobot::StartCompetition().
    virtual void Run() = 0;
};

/// @brief C++ counterpart of robotpy's `commands2.TimedCommandRobot`, built on
///        `wpi::IterativeRobotBase`.
///
/// Unlike `wpi::TimedRobot`, the loop is owned by this class (a private `wpi::Watchdog` drives
/// overrun detection), which is what makes the watchdog timeout settable. `wpi::TimedRobot`
/// cannot be used as a base: it registers `IterativeRobotBase::LoopFunc()` (non-virtual, using
/// the base's private watchdog) in its own private callback queue.
///
/// Each period one slot runs the robot loop (BeforeUserLoop() -> `EnabledPeriodic()` while enabled
/// -> mode/robot periodic -> AfterUserLoop()); a second slot, offset by the scheduler offset, runs
/// the command scheduler. Mode hooks are the 2027.1 `*Start()` / `*End()` names.
///
/// @par Threading
/// All callbacks, hooks and the scheduler run on the single thread that called
/// StartCompetition(). Configure (SetScheduler(), AddPeriodic(), SetWatchdogTimeout(),
/// SetHookErrorPolicy(), SetOverrunCallback()) before StartCompetition(). EndCompetition() is the
/// only member that may be called from another thread.
///
/// @par Allocation
/// Nothing in the periodic path allocates except `Watchdog::AddEpoch` on its first use of each
/// epoch name (same as `wpi::TimedRobot`).
///
/// @note The object is neither copyable nor movable.
/// @warning Destroy the robot only after StartCompetition() has returned; destroying it while the
///          loop is running is undefined behavior.
class TimedCommandRobot : public wpi::IterativeRobotBase {
  public:
    /// Default robot loop period (20 ms).
    static constexpr wpi::units::second_t kDefaultPeriod{0.02};
    /// Default offset of the scheduler slot within each period (5 ms).
    static constexpr wpi::units::second_t kSchedulerOffset{0.005};

    /// @brief Constructs a robot with the given loop period.
    ///
    /// Creates the HAL notifier, schedules the loop and scheduler slots and reports framework
    /// usage. The watchdog timeout defaults to @p period.
    ///
    /// @param period Time between robot loop cycles.
    /// @param scheduler_offset Delay of the scheduler slot after the start of each period.
    ///
    /// @throws std::invalid_argument if @p period is not positive or @p scheduler_offset is
    ///         negative (NaN is rejected as well).
    /// @pre The HAL has been initialized.
    explicit TimedCommandRobot(wpi::units::second_t period = kDefaultPeriod,
                               wpi::units::second_t scheduler_offset = kSchedulerOffset);
    /// @brief Constructs a robot that runs at @p frequency with the default scheduler offset.
    ///
    /// @param frequency Loop rate; its reciprocal is used as the period.
    /// @throws std::invalid_argument if @p frequency is zero, negative or NaN.
    explicit TimedCommandRobot(wpi::units::hertz_t frequency);

    TimedCommandRobot(const TimedCommandRobot&) = delete;
    TimedCommandRobot& operator=(const TimedCommandRobot&) = delete;
    TimedCommandRobot(TimedCommandRobot&&) = delete;
    TimedCommandRobot& operator=(TimedCommandRobot&&) = delete;
    /// @brief Destroys the HAL notifier if EndCompetition() has not already done so.
    ~TimedCommandRobot() override;

    /// @brief Runs the robot loop until EndCompetition() is called.
    ///
    /// Blocks the calling thread, which becomes the robot thread. Initializes simulation (when
    /// running in simulation), signals that the user program has started and then services the
    /// periodic callbacks.
    ///
    /// @note Call at most once per object; the notifier is not recreated after
    ///       EndCompetition().
    /// @warning Exceptions escaping user code (other than those handled by HookErrorPolicy)
    ///          propagate out of this function.
    void StartCompetition() override;
    /// @brief Requests the robot loop to stop.
    ///
    /// Destroys the notifier, which wakes the loop thread so StartCompetition() returns.
    ///
    /// @note Thread-safe and idempotent; may be called from any thread.
    void EndCompetition() override;

    /// @brief Registers a callback to run periodically on the robot thread.
    ///
    /// @param callback Function to invoke; must not be empty.
    /// @param period Time between invocations.
    /// @param offset Delay after the common start time at which the first invocation occurs.
    ///
    /// @note Not thread-safe; call before StartCompetition().
    /// @warning Callbacks run on the robot thread, so a slow callback delays the main loop.
    void AddPeriodic(std::function<void()> callback, wpi::units::second_t period,
                     wpi::units::second_t offset = wpi::units::second_t{0.0});

    /// @brief Sets the command scheduler, invoked once per period at the scheduler offset.
    ///
    /// Replaces any previously set scheduler (including one set through the other overload).
    ///
    /// @param scheduler Function that runs one scheduler iteration; an empty function disables
    ///        the scheduler.
    /// @note Not thread-safe; call before StartCompetition().
    void SetScheduler(std::function<void()> scheduler);
    /// @brief Sets the command scheduler from a SchedulerHook.
    ///
    /// @param hook Hook whose SchedulerHook::Run() is invoked each period.
    /// @warning Only a reference is stored; @p hook must outlive the robot or be detached with
    ///          ClearScheduler() first.
    void SetScheduler(SchedulerHook& hook);
    /// @brief Removes the scheduler; the scheduler slot then does nothing.
    /// @note Not thread-safe; call before StartCompetition().
    void ClearScheduler();

    /// @brief Sets the loop overrun threshold. Defaults to the loop period.
    ///
    /// @param timeout New threshold; must be strictly positive.
    /// @return Nothing on success, or FrameworkError::kInvalidTimeout if @p timeout is not
    ///         positive (the previous timeout is kept).
    /// @note Not thread-safe; call before StartCompetition().
    [[nodiscard]] std::expected<void, FrameworkError>
    SetWatchdogTimeout(wpi::units::second_t timeout);
    /// @brief Returns the current loop overrun threshold.
    [[nodiscard]] wpi::units::second_t GetWatchdogTimeout() const;

    /// @brief Adds a named epoch to the current cycle's watchdog.
    ///
    /// @param name Epoch label shown in overrun reports.
    /// @pre Called from the robot thread inside the loop body or its hooks.
    /// @note The first use of a given name allocates.
    void AddWatchdogEpoch(std::string_view name);
    /// @brief Prints the loop watchdog's epochs.
    ///
    /// @note `IterativeRobotBase::PrintWatchdogEpochs()` prints the base's unused watchdog;
    ///       use this function instead.
    void PrintLoopWatchdogEpochs();

    /// @brief Sets the policy for exceptions thrown by BeforeUserLoop(), AfterUserLoop() and
    ///        the overrun callback.
    ///
    /// @param policy Policy to apply from now on.
    /// @note The policy is atomic, so changing it while the loop runs is race-free and takes
    ///       effect from the next hook invocation.
    void SetHookErrorPolicy(HookErrorPolicy policy);
    /// @brief Returns the active HookErrorPolicy.
    /// @note Thread-safe.
    [[nodiscard]] HookErrorPolicy GetHookErrorPolicy() const;
    /// @brief Returns the number of hook exceptions swallowed under
    ///        HookErrorPolicy::kLogAndContinue.
    ///
    /// @note Thread-safe (relaxed atomic); the value may lag the robot thread by a cycle.
    [[nodiscard]] std::uint64_t GetHookErrorCount() const;

    /// @brief Registers a callback invoked after a cycle whose loop time exceeded the watchdog
    ///        timeout.
    ///
    /// Runs on the robot thread in addition to the standard error report, before AfterUserLoop().
    /// Exceptions are handled according to HookErrorPolicy.
    ///
    /// @param callback Receives the OverrunInfo for the cycle; pass an empty function to clear.
    /// @note Not thread-safe; call before StartCompetition().
    /// @warning The OverrunInfo reference is valid only for the duration of the call.
    void SetOverrunCallback(std::function<void(const OverrunInfo&)> callback);

    /// @brief Returns the monotonic time at the start of the current periodic callback.
    [[nodiscard]] std::chrono::nanoseconds GetLoopStartTime() const;

  protected:
    /// @brief Hook run immediately before the loop body, outside the watchdog window.
    ///
    /// The default implementation does nothing. Runs on the robot thread every cycle.
    ///
    /// @note Exceptions are handled according to HookErrorPolicy.
    /// @warning Must not allocate or block; its duration counts toward LoopTiming and the
    ///          overrun check.
    virtual void BeforeUserLoop();
    /// @brief Hook run immediately after the loop body, outside the watchdog window.
    ///
    /// The default implementation does nothing. Runs on the robot thread every cycle.
    ///
    /// @param timing Time spent in each phase of the cycle that just finished.
    /// @note Exceptions are handled according to HookErrorPolicy.
    virtual void AfterUserLoop(const LoopTiming& timing);

  private:
    /// Runs one robot-loop slot: BeforeUserLoop(), LoopBody(), overrun check, AfterUserLoop().
    void ExecuteLoopCycle();
    /// Port of `IterativeRobotBase::LoopFunc()` using the private watchdog: mode transitions,
    /// start/end and periodic dispatch (`EnabledPeriodic()` first while enabled), tunables update,
    /// watchdog bookkeeping and the loop-overrun alert.
    void LoopBody();
    /// Watchdog expiry callback; raises the overrun alert and reports the overrun. Runs on the
    /// watchdog thread, so it must not touch non-atomic robot state (`wpi::util::Alert::Set()` is
    /// thread-safe).
    void ReportLoopOverrun();
    /// Invokes @p hook, applying hook_error_policy_ to `std::exception`s.
    /// @param name Label used in the error report.
    /// @param hook Callable taking no arguments.
    template <typename F>
    void RunHook(const char* name, const F& hook);

    wpi::internal::PeriodicPriorityQueue callbacks_; ///< Ordered periodic callbacks.
    /// Atomic so EndCompetition() is thread-safe.
    std::atomic<HAL_NotifierHandle> notifier_{HAL_INVALID_HANDLE};
    compat::MonotonicDuration start_time_{};                   ///< Common start time of all slots.
    wpi::util::Alert loop_overrun_alert_;                      ///< Active while a loop overruns.
    wpi::Watchdog watchdog_;                                   ///< Loop overrun watchdog.
    std::function<void()> scheduler_;                          ///< Optional command scheduler.
    std::function<void(const OverrunInfo&)> overrun_callback_; ///< Optional overrun callback.
    std::atomic<HookErrorPolicy> hook_error_policy_{HookErrorPolicy::kLogAndContinue}; ///< Policy.
    std::atomic<std::uint64_t> hook_error_count_{0}; ///< Swallowed hook exceptions.
    int last_mode_ = -1;                             ///< Last `RobotMode`; -1 before first.
    bool called_ds_connected_ = false;               ///< DriverStationConnected() fired.
};

} // namespace cpy6107::framework
