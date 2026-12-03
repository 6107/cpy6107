---
applyTo: "include/**/*.hpp,src/**/*.cpp,src/**/*.hpp"
---
# In-Code Documentation (Doxygen, triple-slash)
Reference implementation: `include/cpy6107/framework/timed_command_robot.hpp`.

* Use `///` with `@` commands (never `\` commands, `/** */` or `//!`). Wrap at 100 columns.
* Document every public and protected type, enumerator, function, constant and data member in the **header**. Private members get a short `///` line. Do not duplicate header docs in the `.cpp`; document only file-local helpers (anonymous namespace) there.
* Start with `@brief` (one sentence, ends with a period). Add a blank `///` line, then details.
* Tags, in order: `@tparam`, `@param`, `@return`, `@throws`, `@pre`/`@post`, `@note`, `@warning`.
* Omit `@return` for `void`; omit `@param` on trivial getters/setters only when `@brief` already states it. Overrides: document only added behavior.
* Cross-reference with `ClassName::Member` (Doxygen auto-links) and `@p name` for parameters.
* Use `@note` for threading ("not thread-safe; call before StartCompetition()"), allocation and ownership rules. Use `@warning` for lifetime requirements, use-after-free, data races or undefined behavior.
* Always state: which thread calls it, whether it may allocate or block, who owns stored references, and what is thrown (`@throws`) or returned (`std::expected` error values).
* Deleted special members need no comment. File-level `/// @file` + `@brief` only when the file is not a single class (e.g. adapters).
* Never include nanobind or Python details in `include/` or `src/` docs beyond naming the behavior.
