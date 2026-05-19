# Hashline — Hash-Anchored Editing for OpenCode

[![Engine](https://img.shields.io/badge/engine-stable-brightgreen)](C%3A%5Catlas%5C.opencode%5Chashline-plugin%5Chashline.py)
[![Plugin](https://img.shields.io/badge/plugin-beta-yellow)](C%3A%5Catlas%5C.opencode%5Chashline-plugin%5Csrc%5Chashline.ts)
[![Tests](https://img.shields.io/badge/tests-130%2F130-brightgreen)](C%3A%5Catlas%5C.opencode%5Chashline-plugin%5Ctest_hashline.py)
[![Windows](https://img.shields.io/badge/windows-passing-brightgreen)]()
[![Linux](https://img.shields.io/badge/linux-passing-brightgreen)]()
[![Python](https://img.shields.io/badge/python-3.10%2B-blue)]()

> `edit()` fails when the AI model reproduces old text with trailing whitespace, wrong indentation, or extra blank lines. Hashline catches those failures automatically.

```
hashline_edit(path, old, new)  → fallback when edit() fails
hashline_patch(path, diff)     → raw hashline diffs  
hashline_stats()               → show intervention rate
```

## Quick Start

```bash
# Auto-detect & install (from anywhere)
curl -fsSL https://raw.githubusercontent.com/xxxn3m3s1sxxx/hashline-opencode/main/install.sh | sh

# Windows
.\install.ps1

# Verify
python hashline.py --version   # → hashline.py 0.3.0
python test_hashline.py        # → 130/130 passed
```

Restart OpenCode. That's it. The plugin hooks `edit()` and transparently falls back to hashline when the built-in `edit()` fails.

## Why

The AI model generates `oldString` for `edit()`. Tiny differences between what the model produces and what's actually in the file cause "oldString not found" errors:

| Error | Cause | Hashline handles |
|---|---|---|
| Trailing whitespace | Model adds `"hello "` but file has `"hello"` | ✅ `rstrip()` normalization |
| Wrong indent | Model omits leading spaces | ✅ Per-line content hashes |
| Extra blank line at EOF | Model includes trailing `\n` | ✅ `rstrip()` normalization |
| Case variation | Model guesses wrong case | ❌ (correctly rejected) |

Hashline uses content hashes per line. If the old text matches *somewhere*, hashline finds it.

## How it Works

Every line gets a 2-char content hash (SHA-256 mod 676). Edits reference `LINE+HASH` anchors:

```
$ hashline.py read file.py
42sr|def hello():
43ab|    return "world"

$ hashline.py edit file.py <<'EOF'
= 42sr..42sr
~def greet():
EOF
```

The model writes `= 42sr..42sr` instead of copying `def hello():`. But the real benefit isn't token savings — it's **reliability**: no more "oldString not found".

### edit() Override (Automatic Fallback)

When the plugin is active, `edit()` tries direct string replacement first. On failure, it automatically retries with hashline:

```
edit() → direct match OK           → applied
edit() → "oldString not found"     → hashline fallback → applied (transparent)
edit() → "oldString not found"     → hashline also fails → clear error with hints
```

Check `hashline_stats()` to see the intervention rate:

```
hashline plugin active (v0.3.0)
edit() calls:        47
  direct OK:         43
  hashline salvaged:  4
  both failed:        0
intervention rate:   8.5%
retries avoided:     ~200 tok saved (est. 50 tok/retry)
```

## Tools

| Tool | Purpose |
|---|---|
| `edit()` | Built-in, with hashline auto-fallback |
| `hashline_edit(path, old, new)` | Explicit hash-anchored edit |
| `hashline_patch(path, diff)` | Raw hashline diff format |
| `hashline_stats()` | Intervention rate + token savings |

## Installation

### Auto-detect (recommended)

Works from anywhere — detects OpenCode config dir, project root, and Python:

```bash
# Linux / macOS / WSL
curl -fsSL https://raw.githubusercontent.com/YOUR_USER/hashline-plugin/main/install.sh | sh

# Windows PowerShell
curl -fsSLo install.ps1 https://raw.githubusercontent.com/YOUR_USER/hashline-plugin/main/install.ps1
.\install.ps1
```

### Manual

```bash
# 1. Plugin → OpenCode global plugins
cp src/hashline.ts ~/.config/opencode/plugins/hashline.ts

# 2. Engine → your project
cp hashline.py /path/to/your/project/

# 3. Restart OpenCode
```

### Via npm (future)

```
opencode.json
{ "plugin": ["hashline-opencode"] }
```

## Test Suite — 130/130 Passing

Four test suites verify the engine across all operations:

```
test_hashline.py      42 tests    Core ops (read, replace, edit, diff, check,
└─ regression_tests   22 tests    Regression: CRLF, trailing nl, partial match,
                                  multi-section, BOM, leading whitespace
└─ stress_test        39 tests    Edge cases: 10K lines, hash collisions,
                                  CRLF, BOM, sequential edits, tabs, $, unicode
└─ deeper_tests       27 tests    Multi-line partial, BOF/EOF, repeated context,
                                  single-char, tabs in leading/trailing, shift seq
                                   
                    ────────
Total               130 tests    ✅ All pass on Windows + Linux/WSL
```

### Cross-platform

| Platform | Python | Tests | Status |
|---|---|---|---|
| Windows 11 | 3.11.5 | 130/130 | ✅ |
| Ubuntu 24.04 (WSL) | 3.12.3 | 130/130 | ✅ |
| macOS (CI) | — | — | ⬜ Untested |

## Bugs Found & Fixed (v0.2.0 → v0.3.0)

| # | Bug | Impact | Fix |
|---|---|---|---|
| 1 | `match_text` with trailing `\n` inflated `end_line` by 1 | Anchor validation failed on newline-rich old text | `old_text.rstrip()` before matching |
| 2 | `cmd_replace` replaced entire line instead of substring | `"quick brown"→"slow red"` in `"The quick brown fox"` produced `"slow red\n"` instead of `"The slow red fox\n"` | `leading` + `trailing` context preservation |
| 3 | CRLF in CLI args didn't match normalized file content | Replace failed when old text had `\r\n` but file had `\n` | `.replace('\r\n', '\n')` before matching |

## Project Structure

```
hashline-plugin/
├── src/
│   └── hashline.ts          # OpenCode plugin (4 tools)
├── hashline.py               # Python engine (v0.3.0)
├── test_hashline.py          # Core test suite (42 tests)
├── regression_tests.py       # Regression tests (22 tests)
├── stress_test.py            # Stress/edge tests (39 tests)
├── deeper_tests.py           # Advanced edge tests (27 tests)
├── install.sh                # Linux/macOS auto-detecting installer
├── install.ps1               # Windows auto-detecting installer
├── .github/workflows/ci.yml  # CI pipeline
├── package.json              # npm metadata
└── README.md                 # This file
```

## Development

```bash
# Run all tests
python test_hashline.py --verbose
python regression_tests.py
python stress_test.py
python deeper_tests.py

# Quick sanity
python hashline.py --version
python hashline.py read <file>
python hashline.py replace <file> <old> <new> --dry-run
```

## Status

| Component | Status | Notes |
|---|---|---|
| Python engine | **Stable** | 130 tests, 3 bugs fixed, cross-platform |
| TypeScript plugin | **Beta** | Reviewed, needs real AI model testing |
| macOS | **Untested** | CI configured, needs runner |
| npm package | **Planned** | For `opencode.json: { plugin: [...] }` |

## License

MIT
