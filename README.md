# memchr — a port of the Rust `memchr` crate to Nimony

![CI](https://github.com/NimCrates/memchr/actions/workflows/ci.yml/badge.svg)

A **Nimony** port of the Rust [`memchr`](https://crates.io/crates/memchr) crate. Built for **Nimony 6.0.0**
(commit `a02d1c5c4`, 2026-12-29). See [status.md](status.md) for what is ported and how it differs.

## Installation

```sh
nimble install https://github.com/NimCrates/memchr
# or, inside an Atlas workspace
atlas use https://github.com/NimCrates/memchr
```

Then add the package to Nimony's search path: `nimony c -p:"$(nimble path memchr)" app.nim`
(repeat `-p:` for each dependency).

## Dependencies

None.

## Development

```sh
nimble typecheck   # nimony check
nimble test        # test suite
nimble doctest     # run the examples below
nimble docs        # HTML docs in docs/
```

The portable algorithms of BurntSushi's `memchr` crate: SWAR
word-at-a-time byte searchers (`memchr`/`memrchr`/`memchr2`/`memchr3`) and
the Two-Way substring search (`memmem`/`memrmem`, Crochemore & Perrin).
All functions take a `string` haystack and return a byte index; `-1`
means "not found".

## Import

Each example imports what it needs — typically `import std/[syncio, assertions]`
for `echo`/`assert` plus `import memchr`. Every ```nim block in this file is a
complete, runnable program; `nimble doctest` compiles and runs them all.

## API

| Symbol | Kind | Description |
|---|---|---|
| `memchr(haystack: string; needle: char): int` | func | Index of the first occurrence, or -1 |
| `memrchr(haystack: string; needle: char): int` | func | Index of the last occurrence, or -1 |
| `memchr2(haystack; c1, c2: char): int` | func | First occurrence of `c1` or `c2`, or -1 |
| `memrchr2(haystack; c1, c2: char): int` | func | Last occurrence of `c1` or `c2`, or -1 |
| `memchr3(haystack; c1, c2, c3: char): int` | func | First occurrence of any of three chars, or -1 |
| `memrchr3(haystack; c1, c2, c3: char): int` | func | Last occurrence of any of three chars, or -1 |
| `countByte(haystack; needle: char): int` | func | Number of occurrences |
| `memmem(haystack: string; needle: string): int` | func | First substring match; empty needle matches at 0 |
| `memrmem(haystack: string; needle: string): int` | func | Last substring match; empty needle matches at `haystack.len` |
| `suffixForward(needle; kind: SuffixKind): Suffix` | func | Minimal/maximal forward suffix (Two-Way preprocessing) |
| `suffixReverse(needle; kind: SuffixKind): Suffix` | func | Minimal/maximal reverse suffix |
| `isPrefix(h, n: string): bool` | func | Is `n` a prefix of `h` |
| `isSuffix(h, n: string): bool` | func | Is `n` a suffix of `h` |

## Example 1 — single-byte search

```nim
import std/[syncio, assertions]
import memchr

let hay = "the quick brown fox"

# Forward and reverse single-needle search (the crate's doc example):
echo "memchr(hay, 'k') = ", memchr(hay, 'k')
# memchr(hay, 'k') = 8
assert memchr(hay, 'k') == 8
assert memrchr(hay, 'o') == 17

# Absent needles return -1 (never an exception):
assert memchr(hay, 'z') == -1
assert memrchr(hay, 'z') == -1
assert memchr("", 'a') == -1 # empty haystack

# Repeated needles: first hit forward, last hit backward:
assert memchr("a--b--c", '-') == 1
assert memrchr("a--b--c", '-') == 5
echo "single-byte search OK"
```

## Example 2 — two/three-needle search and counting

```nim
import std/[syncio, assertions]
import memchr

let hay = "the quick brown fox"

# memchr2/memchr3 find the first (memrchr2/3: the last) of several needles:
assert memchr2(hay, 'k', 'q') == 4   # 'q' at 4 beats 'k' at 8
assert memrchr2(hay, 'k', 'o') == 17 # last 'o'
assert memchr3(hay, 'k', 'q', 'u') == 4
assert memrchr3(hay, 'k', 'o', 'n') == 17
echo "memchr2(hay, 'k', 'q') = ", memchr2(hay, 'k', 'q')
# memchr2(hay, 'k', 'q') = 4

# Absent in all variants:
assert memchr2(hay, 'z', 'y') == -1
assert memrchr3(hay, 'z', 'y', 'j') == -1

# countByte counts occurrences (the crate's One::count):
assert countByte("01234567\x0B\n\x0B\n\x0B\n\x0B\nx", '\n') == 4
assert countByte(hay, 'o') == 2
echo "count = ", countByte(hay, 'o')
# count = 2
```

## Example 3 — substring search with memmem/memrmem

```nim
import std/[syncio, assertions]
import memchr

# Two-Way substring search, forward and reverse:
assert memmem("foo bar foo baz foo", "foo") == 0
assert memrmem("foo bar foo baz foo", "foo") == 16
assert memmem("foo bar baz", "bar") == 4
assert memmem("foo bar baz", "quux") == -1 # absent -> -1
assert memrmem("foo bar baz", "ba") == 8   # last "ba" is in "baz"
echo "memrmem(\"foo bar baz\", \"ba\") = ", memrmem("foo bar baz", "ba")
# memrmem("foo bar baz", "ba") = 8

# An empty needle matches at 0 (memmem) / at haystack.len (memrmem):
assert memmem("anything", "") == 0
assert memrmem("anything", "") == 8

# A needle longer than the haystack is absent:
assert memmem("ab", "abab") == -1

# The classic Two-Way regression case (overlapping self-suffix):
assert memrmem("ababaz", "abab") == 0
echo "substring search OK"
```

## Example 4 — iterating over every match

```nim
import std/[syncio, assertions, strutils]
import memchr

# The crate's iterator style: search, record, advance past the hit.
# substr(h, start) gives the rest of the haystack from `start`:
let hay = "a--b--c--d"
var hits: seq[int] = @[]
var start = 0
while start <= hay.len:
  let i = memchr(substr(hay, start), '-')
  if i < 0:
    break
  hits.add(start + i)
  start = start + i + 1
echo "hits = " & $hits
# hits = @[1, 2, 4, 5, 7, 8]
assert hits == @[1, 2, 4, 5, 7, 8]

# The same pattern with memmem over substrings:
var words: seq[int] = @[]
start = 0
while start <= hay.len:
  let i = memmem(substr(hay, start), "--")
  if i < 0:
    break
  words.add(start + i)
  start = start + i + 2
assert words == @[1, 4, 7]
echo "memmem iteration OK"
```

## Notes

- The byte searchers are SWAR: a `uint64` is treated as 8 byte-lanes and
  zero lanes are detected with the classic `(x - LO) and not x and HI`
  trick — no per-byte loop until the word containing the hit.
- The crate dispatches tiny haystacks to Rabin-Karp as a performance
  heuristic; this port always runs Two-Way (identical results).
- SIMD paths (SSE2/AVX2/NEON), packed-pair prefilters and the iterator
  types are not ported; `suffixForward`/`suffixReverse` are exported for
  testability of the Two-Way critical factorization.
- See [status.md](status.md) for the full deviation list.

## Credits and license

Ported from [`memchr`](https://crates.io/crates/memchr); credit for the design belongs to its authors. The Nim port is by Ghazali.
License: `Unlicense OR MIT`. See [LICENSE](LICENSE).
