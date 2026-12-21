#include "cpy6107/framework/wpilib_compat.hpp"

#include <wpi/hal/HAL.h>

#include "test_harness.hpp"

int main() {
    // The simulated HAL runs headlessly.
    const bool ok = HAL_Initialize() != 0;
    if (!ok) {
        std::fputs("HAL_Initialize failed\n", stderr);
        return 2;
    }
    return cpy6107::testing::RunAllTests() == 0 ? 0 : 1;
}
