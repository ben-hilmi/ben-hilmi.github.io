# Code Health Scan Report - memoria_flutter

## Executive Summary

The `memoria_flutter` project was re-scanned after the P0/P1 integrity,
accessibility and quality-gate hardening passes. All automated gates pass:
no analyzer issues, no formatting drift, 408 tests, 79.34% line coverage and
6/6 golden tests. No blocking issues were found.

All figures below are measurements, not estimates. They supersede the older
361-test / %77.57 numbers from the previous scan.

---

## 1. Static Analysis (`flutter analyze`)

**Result:** ✅ No issues found

- Command: `flutter analyze --no-fatal-infos`
- Issues: **0** errors and 0 warnings (infos remain non-blocking for legacy
  color APIs preserved for v120 opacity compatibility)
- Duration: ~4 seconds

---

## 2. Code Formatting (`dart format`)

**Result:** ✅ No changes needed

- Command: `dart format --set-exit-if-changed lib test tools`
- Files analyzed: **233**
- Files changed: **0**

The same command runs in CI; `tools/` is included so the coverage gate script
cannot drift from the rest of the codebase.

---

## 3. Unit & Widget Tests

**Result:** ✅ All tests passed

- Command: `flutter test --no-pub --coverage --concurrency=4 --reporter compact`
- Total tests: **408**
- Failures: **0**, errors: **0**
- Golden suite: **6/6** (`flutter test test/golden --no-pub`)

Covered areas include lock Bloc and PIN lockout, security repository,
encrypted backup/import, journal repository and draft persistence, IAP restore
and localized error UI, ad cadence and rewarded completion, safe mode,
legacy migration (service, WebView payload converter and screen), storage
error notice/lightbox, settings dialogs and accessibility interactions.

---

## 4. Coverage Gate

**Result:** ✅ Passing with a ratcheted threshold

- Measured: **9621/12126 lines (79.34%)**
- Gate: `dart run tools/check_coverage.dart coverage/lcov.info`
- Threshold: **79.00%**, defined once in `tools/check_coverage.dart`
  (`kDefaultMinimumCoverage`); CI and docs deliberately pass no `--min`.

The ratchet moved the baseline from 76% to 79% after new tests raised the
measured value. The threshold is never lowered to hide a coverage regression.

---

## 5. Key Areas Analyzed

### ✅ Lock Screen & Authentication
- `lib/presentation/blocs/lock/lock_bloc.dart` - event handling and state management
- `lib/presentation/blocs/lock/lock_event.dart` - sealed event classes
- PIN validation (4-8 digits) and lockout after repeated failures
- PIN prompt dialog rejects short/invalid values and filters non-digits

### ✅ Data Layer & Repositories
- `lib/data/repositories/journal_repository_impl.dart` - CRUD with encryption
- `lib/data/repositories/security_repository_impl.dart` - PBKDF2 PIN hashing
- `lib/data/repositories/theme_repository_impl.dart` - theme/reward expiry
- Atomic/draft repository wrappers and deferred flush on disposal

### ✅ Encryption & Security
- AES-GCM encryption for journal entries
- PBKDF2 key derivation (210,000 iterations, v120 behavior)
- Keystore-backed secure storage with safe-mode state resets
- Backup/import format versioning and legacy migration with recovery journal

### ✅ Theming System
- 6 themes: sage, light, dim, midnight, glass, blossom
- `ThemeTokens` palette and `toThemeData()` Material 3 mapping
- Reduced-motion honored by the theme transition; 6 golden images locked

### ✅ Core Constants & Utilities
- Memoria geometry (margins, radii, touch targets)
- Entry accent system and per-theme accent constants
- Crypto constants and i18n parity across 7 languages

---

## 6. Remaining Improvement Opportunities

| Priority | Area | Suggestion |
|----------|------|------------|
| Low | `lib/main.dart`, `lib/data/datasources/local_database.dart` | Startup and SQLite paths still have limited direct unit coverage; add focused tests before refactoring them. |
| Low | `lib/presentation/screens/home_deck.dart` | A few interaction branches remain uncovered; prefer behavior tests over broad widget pumps. |
| Low | Error messages | Some `StateError` throws could carry more contextual detail. |
| Low | Private helpers | `_mix` / `_rgba` in `theme_tokens.dart` still lack doc comments. |

None of these are blocking; the ratchet gate already prevents further decline.

---

## 7. Compliance with Quality Gates

Per `docs/quality-gates.md` and `.github/workflows/quality-gates.yml`:

- ✅ **Format check**: passed (233 files, 0 changes)
- ✅ **Analysis check**: passed (0 issues)
- ✅ **Test + coverage gate**: passed (408 tests, 79.34% ≥ 79%)
- ✅ **Golden regression suite**: passed (6/6)
- ⏭️ **Release AAB build**: CI-owned step (pinned Flutter 3.50.1 / JDK 17 /
  AGP 9.3.2, debug signing allowed for build verification only); not re-run
  locally in this pass

---

## Conclusion

The codebase is in good health after the latest hardening passes:

- **No analyzer warnings or errors**
- **No formatting drift**
- **All 408 tests passing, coverage ratcheted to 79%**
- **Golden suite passing with pinned toolchain**
- **Quality-gate documentation and CI commands are consistent**

No blocking issues were found in this scan.

---
*Report refreshed from measured results on Tue Nov 24 2026*
