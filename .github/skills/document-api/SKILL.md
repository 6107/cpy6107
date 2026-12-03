---
name: document-api
description: Write or audit triple-slash Doxygen comments for cpy6107 C++ headers and sources. Use when adding or changing public/protected C++ APIs, when asked to document a class or function, or to check documentation coverage.
---
# document-api

Follow `.github/instructions/documentation.instructions.md`; the model file is
`include/cpy6107/framework/timed_command_robot.hpp`.

## Steps
1. Identify the declarations in scope (new or changed public/protected members, types, enumerators, constants, file-local helpers in `.cpp`).
2. Read the implementation, not just the signature. Extract facts for each declaration:
   - which thread runs it, and whether it is safe to call from others (atomics, locks, "configure before StartCompetition()");
   - allocation or blocking in periodic paths;
   - stored references/pointers and the lifetime the caller must guarantee;
   - thrown exceptions (`@throws`), `std::expected` error values (`@return`), preconditions (`@pre`);
   - undefined behavior risks (overflow in conversions, use-after-free, data races).
3. Write the comments: `@brief` first, then details, then `@tparam`/`@param`/`@return`/`@throws`/`@pre`, then `@note` (threading, allocation, ownership) and `@warning` (lifetime, UB, races). Use `///` only; `@p` for parameters; `Class::Member` for links.
4. Do not restate the header in the `.cpp`; document only anonymous-namespace helpers there.
5. Verify claims against code (e.g. a documented `@throws` must exist). Never document behavior that is not implemented; report discrepancies instead of papering over them.
6. Validate:
   - Clang build: `cmake --build --preset linux-clang-debug` (`-Wdocumentation` is enabled for Clang and checks `@param` names and `@return` on void).
   - If Doxygen is installed: `cmake --build --preset linux-debug --target docs` (set `-DCPY6107_DOCS_WARN_AS_ERROR=YES` to fail on warnings).
   - Formatting: `clang-format --dry-run --Werror`.

## Audit mode
List public/protected declarations lacking `@brief`, functions whose `@param` set differs from the signature, non-void functions without `@return`, throwing functions without `@throws`, and stored-reference parameters without a lifetime `@warning`. Report as a table (file, line, problem); fix only if asked.
