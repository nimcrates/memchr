# memchr

> Compiler: Nimony 6.0.0 (commit `a02d1c5c4`, 2026-12-29). Usage and API: [README.md](README.md).

Port of the portable (non-SIMD) algorithms of the Rust
[memchr](https://github.com/BurntSushi/memchr) crate to Nimony.

- `memchr`/`memrchr`/`memchr2`/`memrchr2`/`memchr3`/`memrchr3`/`count`
  come from `src/arch/all/memchr.rs` — the SWAR word-at-a-time searchers
  (`has_zero_byte((x - LO) and not x and HI)` over `uint64` chunks).
- `memmem`/`memrmem` come from `src/arch/all/twoway.rs` — the full Two-Way
  substring algorithm with critical factorization (minimal/maximal suffixes),
  the approximate last-byte bitset and both period cases.
  `suffixForward`/`suffixReverse` are exported for testability.

Deviations from the Rust crate:

- All results are plain ints with -1 meaning "not found" (no `Option`).
- The SWAR loops walk string indices instead of raw pointers with
  aligned/unaligned loads; the word-at-a-time structure (chunked reads,
  has_zero_byte detection, byte-at-a-time leftovers) is preserved.
- The public `memmem::find` dispatches to a Rabin-Karp searcher for
  haystacks under 64 bytes in the crate; this port always uses Two-Way
  (identical results, the dispatch is a performance heuristic).
- SIMD paths (SSE2/AVX2/NEON), packedpair prefilters, the iterator types
  and `memchr_iter` machinery are not ported.
