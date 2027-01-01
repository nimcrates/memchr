## Tests for memchr, ported from the Rust crate's test modules:
## - src/tests/memchr/mod.rs SEEDS battery (with the crate's '%' expansion),
## - src/tests/substring/mod.rs SEEDS battery (with the crate's '#' padding),
## - src/arch/all/memchr.rs regression tests,
## - src/arch/all/twoway.rs suffix tests and regression test,
## plus cross-checks against strutils `find`.
import std/[syncio, assertions]
import std/[strutils]
import memchr

const ExpandLen = 515 # the crate's non-miri EXPAND_LEN
const MaxPad = 34 # the crate's substring Seed::MAX_PAD

type
  MemSeed = object
    h: string
    needles: seq[char]
    pos: seq[int]

  SubSeed = object
    needle: string
    hay: string
    fwd: int # -1 = not found
    rev: int

proc fwdMatches(h: string; variant: int; n1, n2, n3: char): seq[int] =
  ## All match positions, forward, using the memchr API under test.
  result = @[]
  var start = 0
  while start <= h.len:
    let sub = substr(h, start)
    let i = case variant
      of 1: memchr(sub, n1)
      of 2: memchr2(sub, n1, n2)
      else: memchr3(sub, n1, n2, n3)
    if i < 0:
      break
    result.add start + i
    start = start + i + 1

proc revMatches(h: string; variant: int; n1, n2, n3: char): seq[int] =
  ## All match positions, reverse, using the memrchr API under test.
  result = @[]
  var endI = h.len
  while true:
    let sub = substr(h, 0, endI - 1)
    let i = case variant
      of 1: memrchr(sub, n1)
      of 2: memrchr2(sub, n1, n2)
      else: memrchr3(sub, n1, n2, n3)
    if i < 0:
      break
    result.add i
    endI = i
    if endI == 0:
      break

proc seqEq(a, b: seq[int]): bool =
  result = a.len == b.len
  if result:
    for i in 0 ..< a.len:
      if a[i] != b[i]:
        return false

proc checkMemchr(h: string; baseNeedles: seq[char]; expected: seq[int]) =
  for variant in 1 .. 3:
    if baseNeedles.len > variant:
      continue
    var n1 = '#'
    var n2 = '#'
    var n3 = '#'
    for k in 0 ..< variant:
      if k < baseNeedles.len:
        if k == 0: n1 = baseNeedles[k]
        elif k == 1: n2 = baseNeedles[k]
        else: n3 = baseNeedles[k]
    let fwd = fwdMatches(h, variant, n1, n2, n3)
    assert seqEq(fwd, expected), "forward mismatch, variant " & $variant
    let rev = revMatches(h, variant, n1, n2, n3)
    var expectedRev = expected
    expectedRev.reverse()
    assert seqEq(rev, expectedRev), "reverse mismatch, variant " & $variant
    if baseNeedles.len <= 1:
      # the crate's Runner(1).count_iter only covers single-needle seeds
      assert countByte(h, n1) == expected.len, "count mismatch"

proc reverse(s: var seq[int]) =
  var i = 0
  var j = s.len - 1
  while i < j:
    let t = s[i]
    s[i] = s[j]
    s[j] = t
    inc i
    dec j

proc runMemSeed(sd: MemSeed) =
  # Add '%' bytes to the start of the corpus (positions shift).
  for pad in 0 ..< ExpandLen:
    var hay = repeat('%', pad)
    hay.add sd.h
    var expected: seq[int] = @[]
    for p in sd.pos:
      expected.add p + pad
    checkMemchr(hay, sd.needles, expected)
  # Add '%' bytes to the end of the corpus.
  for pad in 1 ..< ExpandLen:
    var hay = sd.h
    hay.add repeat('%', pad)
    checkMemchr(hay, sd.needles, sd.pos)

proc runSubSeed(sd: SubSeed) =
  # Padding at the beginning of the haystack.
  for pad in 0 .. MaxPad:
    var hay = repeat('#', pad)
    hay.add sd.hay
    var fwd = -1
    var rev = -1
    if sd.needle.len == 0:
      fwd = 0
      rev = hay.len
    else:
      if sd.fwd >= 0: fwd = sd.fwd + pad
      if sd.rev >= 0: rev = sd.rev + pad
    assert memmem(hay, sd.needle) == fwd
    assert memrmem(hay, sd.needle) == rev
  # Padding at the end of the haystack.
  for pad in 1 .. MaxPad:
    var hay = sd.hay
    hay.add repeat('#', pad)
    var fwd = -1
    var rev = -1
    if sd.needle.len == 0:
      fwd = 0
      rev = hay.len
    else:
      fwd = sd.fwd
      rev = sd.rev
    assert memmem(hay, sd.needle) == fwd
    assert memrmem(hay, sd.needle) == rev

proc naiveRfind(h: string; c: char): int =
  result = -1
  var i = h.len - 1
  while i >= 0:
    if h[i] == c:
      return i
    dec i

proc naiveRfind2(h: string; c1, c2: char): int =
  result = -1
  var i = h.len - 1
  while i >= 0:
    if h[i] == c1 or h[i] == c2:
      return i
    dec i

proc naiveMemmem(h, n: string): int =
  result = -1
  if n.len == 0:
    return 0
  if n.len > h.len:
    return -1
  var i = 0
  while i + n.len <= h.len:
    var m = true
    for k in 0 ..< n.len:
      if h[i + k] != n[k]:
        m = false
        break
    if m:
      return i
    inc i

proc naiveMemmemRev(h, n: string): int =
  result = -1
  if n.len == 0:
    return h.len
  if n.len > h.len:
    return -1
  var i = h.len - n.len
  while i >= 0:
    var m = true
    for k in 0 ..< n.len:
      if h[i + k] != n[k]:
        m = false
        break
    if m:
      return i
    dec i

proc firstOf2(a, b: int): int =
  ## First of two find results, -1 when both are absent.
  if a < 0: return b
  if b < 0: return a
  if a < b: return a else: return b

proc firstOf3(a, b, c: int): int =
  result = firstOf2(firstOf2(a, b), c)

proc main =
  # -- crate doc examples (src/memchr.rs) ---------------------------------
  let hay = "the quick brown fox"
  assert memchr(hay, 'k') == 8
  assert memrchr(hay, 'o') == 17
  assert memchr2(hay, 'k', 'q') == 4
  assert memrchr2(hay, 'k', 'o') == 17
  assert memchr3(hay, 'k', 'q', 'u') == 4
  assert memrchr3(hay, 'k', 'o', 'n') == 17

  # -- crate memmem doc examples ------------------------------------------
  assert memmem("foo bar foo baz foo", "foo") == 0
  assert memrmem("foo bar foo baz foo", "foo") == 16
  assert memmem("foo bar baz", "foo") == 0
  assert memmem("foo bar baz", "bar") == 4
  assert memmem("foo bar baz", "quux") == -1
  assert memrmem("foo bar baz", "foo") == 0
  assert memrmem("foo bar baz", "bar") == 4
  assert memrmem("foo bar baz", "ba") == 8
  assert memrmem("foo bar baz", "quux") == -1

  # -- regression tests from src/arch/all/memchr.rs -----------------------
  assert countByte("01234567\x0B\n\x0B\n\x0B\n\x0B\nx", '\n') == 4
  assert memchr("1:23", ':') == 1
  assert memchr("\x00\x00\x00\x00\x00\x00\x00\x00", '\x00') == 0
  assert memchr("", 'a') == -1

  # -- regression test from src/arch/all/twoway.rs -------------------------
  assert memrmem("ababaz", "abab") == 0

  # -- the crate's memchr SEEDS battery ------------------------------------
  var seeds: seq[MemSeed] = @[]
  seeds.add MemSeed(h: "a", needles: @['a'], pos: @[0])
  seeds.add MemSeed(h: "aa", needles: @['a'], pos: @[0, 1])
  seeds.add MemSeed(h: "aaa", needles: @['a'], pos: @[0, 1, 2])
  seeds.add MemSeed(h: "", needles: @['a'], pos: @[])
  seeds.add MemSeed(h: "z", needles: @['a'], pos: @[])
  seeds.add MemSeed(h: "zz", needles: @['a'], pos: @[])
  seeds.add MemSeed(h: "zza", needles: @['a'], pos: @[2])
  seeds.add MemSeed(h: "zaza", needles: @['a'], pos: @[1, 3])
  seeds.add MemSeed(h: "zzza", needles: @['a'], pos: @[3])
  seeds.add MemSeed(h: "\x00a", needles: @['a'], pos: @[1])
  seeds.add MemSeed(h: "\x00", needles: @['\x00'], pos: @[0])
  seeds.add MemSeed(h: "\x00\x00", needles: @['\x00'], pos: @[0, 1])
  seeds.add MemSeed(h: "\x00a\x00", needles: @['\x00'], pos: @[0, 2])
  seeds.add MemSeed(h: "zzzzzzzzzzzzzzzza", needles: @['a'], pos: @[16])
  seeds.add MemSeed(h: "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzza",
      needles: @['a'], pos: @[32])
  # two needles (applied to memchr2 + memchr3)
  seeds.add MemSeed(h: "az", needles: @['a', 'z'], pos: @[0, 1])
  seeds.add MemSeed(h: "az", needles: @['a', 'z'], pos: @[0, 1])
  seeds.add MemSeed(h: "az", needles: @['x', 'y'], pos: @[])
  seeds.add MemSeed(h: "az", needles: @['a', 'y'], pos: @[0])
  seeds.add MemSeed(h: "az", needles: @['x', 'z'], pos: @[1])
  seeds.add MemSeed(h: "yyyyaz", needles: @['a', 'z'], pos: @[4, 5])
  seeds.add MemSeed(h: "yyyyaz", needles: @['z', 'a'], pos: @[4, 5])
  # three needles (applied to memchr3)
  seeds.add MemSeed(h: "xyz", needles: @['x', 'y', 'z'], pos: @[0, 1, 2])
  seeds.add MemSeed(h: "zxy", needles: @['x', 'y', 'z'], pos: @[0, 1, 2])
  seeds.add MemSeed(h: "zxy", needles: @['x', 'a', 'z'], pos: @[0, 1])
  seeds.add MemSeed(h: "zxy", needles: @['t', 'a', 'z'], pos: @[0])
  seeds.add MemSeed(h: "yxz", needles: @['t', 'a', 'z'], pos: @[2])
  for sd in seeds:
    runMemSeed(sd)

  # -- the crate's substring SEEDS battery ----------------------------------
  var subs: seq[SubSeed] = @[]
  subs.add SubSeed(needle: "", hay: "", fwd: 0, rev: 0)
  subs.add SubSeed(needle: "", hay: "a", fwd: 0, rev: 1)
  subs.add SubSeed(needle: "", hay: "ab", fwd: 0, rev: 2)
  subs.add SubSeed(needle: "", hay: "abc", fwd: 0, rev: 3)
  subs.add SubSeed(needle: "a", hay: "", fwd: -1, rev: -1)
  subs.add SubSeed(needle: "a", hay: "a", fwd: 0, rev: 0)
  subs.add SubSeed(needle: "a", hay: "aa", fwd: 0, rev: 1)
  subs.add SubSeed(needle: "a", hay: "ba", fwd: 1, rev: 1)
  subs.add SubSeed(needle: "a", hay: "bba", fwd: 2, rev: 2)
  subs.add SubSeed(needle: "a", hay: "bbba", fwd: 3, rev: 3)
  subs.add SubSeed(needle: "a", hay: "bbbab", fwd: 3, rev: 3)
  subs.add SubSeed(needle: "a", hay: "bbbabb", fwd: 3, rev: 3)
  subs.add SubSeed(needle: "a", hay: "bbbabbb", fwd: 3, rev: 3)
  subs.add SubSeed(needle: "a", hay: "bbbbbb", fwd: -1, rev: -1)
  subs.add SubSeed(needle: "ab", hay: "", fwd: -1, rev: -1)
  subs.add SubSeed(needle: "ab", hay: "a", fwd: -1, rev: -1)
  subs.add SubSeed(needle: "ab", hay: "b", fwd: -1, rev: -1)
  subs.add SubSeed(needle: "ab", hay: "ab", fwd: 0, rev: 0)
  subs.add SubSeed(needle: "ab", hay: "aab", fwd: 1, rev: 1)
  subs.add SubSeed(needle: "ab", hay: "aaab", fwd: 2, rev: 2)
  subs.add SubSeed(needle: "ab", hay: "abaab", fwd: 0, rev: 3)
  subs.add SubSeed(needle: "ab", hay: "baaab", fwd: 3, rev: 3)
  subs.add SubSeed(needle: "ab", hay: "acb", fwd: -1, rev: -1)
  subs.add SubSeed(needle: "ab", hay: "abba", fwd: 0, rev: 0)
  subs.add SubSeed(needle: "abc", hay: "ab", fwd: -1, rev: -1)
  subs.add SubSeed(needle: "abc", hay: "abc", fwd: 0, rev: 0)
  subs.add SubSeed(needle: "abc", hay: "abcz", fwd: 0, rev: 0)
  subs.add SubSeed(needle: "abc", hay: "abczz", fwd: 0, rev: 0)
  subs.add SubSeed(needle: "abc", hay: "zabc", fwd: 1, rev: 1)
  subs.add SubSeed(needle: "abc", hay: "zzabc", fwd: 2, rev: 2)
  subs.add SubSeed(needle: "abc", hay: "azbc", fwd: -1, rev: -1)
  subs.add SubSeed(needle: "abc", hay: "abzc", fwd: -1, rev: -1)
  subs.add SubSeed(needle: "abczdef", hay: "abczdefzzzzzzzzzzzzzzzzzzzz",
      fwd: 0, rev: 0)
  subs.add SubSeed(needle: "abczdef", hay: "zzzzzzzzzzzzzzzzzzzzabczdef",
      fwd: 20, rev: 20)
  subs.add SubSeed(needle: "xyz", hay: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaxyz",
      fwd: 32, rev: 32)
  subs.add SubSeed(needle: "\x00\x15", hay: "\x00\x15\x15\x00", fwd: 0, rev: 0)
  subs.add SubSeed(needle: "\x00\x1E", hay: "\x1E\x00", fwd: -1, rev: -1)
  for sd in subs:
    runSubSeed(sd)

  # -- twoway suffix tests (src/arch/all/twoway.rs suffix_forward) ----------
  proc checkSuffixForward(given, expMin, expMax: string; perMin, perMax: int) =
    let mn = suffixForward(given, skMinimal)
    let mx = suffixForward(given, skMaximal)
    assert substr(given, mn.pos) == expMin
    assert mn.period == perMin
    assert substr(given, mx.pos) == expMax
    assert mx.period == perMax

  proc checkSuffixReverse(given, expMin, expMax: string; perMin, perMax: int) =
    let mn = suffixReverse(given, skMinimal)
    let mx = suffixReverse(given, skMaximal)
    assert substr(given, 0, mn.pos - 1) == expMin
    assert mn.period == perMin
    assert substr(given, 0, mx.pos - 1) == expMax
    assert mx.period == perMax

  checkSuffixForward("a", "a", "a", 1, 1)
  checkSuffixForward("ab", "ab", "b", 2, 1)
  checkSuffixForward("ba", "a", "ba", 1, 2)
  checkSuffixForward("abc", "abc", "c", 3, 1)
  checkSuffixForward("acb", "acb", "cb", 3, 2)
  checkSuffixForward("cba", "a", "cba", 1, 3)
  checkSuffixForward("abcabc", "abcabc", "cabc", 3, 3)
  checkSuffixForward("abcabcabc", "abcabcabc", "cabcabc", 3, 3)
  checkSuffixForward("abczz", "abczz", "zz", 5, 1)
  checkSuffixForward("zzabc", "abc", "zzabc", 3, 5)
  checkSuffixForward("aaa", "aaa", "aaa", 1, 1)
  checkSuffixForward("foobar", "ar", "r", 2, 1)

  checkSuffixReverse("a", "a", "a", 1, 1)
  checkSuffixReverse("ab", "a", "ab", 1, 2)
  checkSuffixReverse("ba", "ba", "b", 2, 1)
  checkSuffixReverse("abc", "a", "abc", 1, 3)
  checkSuffixReverse("acb", "a", "ac", 1, 2)
  checkSuffixReverse("cba", "cba", "c", 3, 1)
  checkSuffixReverse("abcabc", "abca", "abcabc", 3, 3)
  checkSuffixReverse("abcabcabc", "abcabca", "abcabcabc", 3, 3)
  checkSuffixReverse("abczz", "a", "abczz", 1, 5)
  checkSuffixReverse("zzabc", "zza", "zz", 3, 1)
  checkSuffixReverse("aaa", "aaa", "aaa", 1, 1)

  # -- cross-check against strutils.find over generated inputs -------------
  var rng = 20261231
  var iter = 0
  while iter < 120:
    var h = ""
    let hlen = iter mod 90
    for k in 0 ..< hlen:
      rng = (rng * 1103515245 + 12345) mod 2147483648
      h.add "abcxyz%q"[(rng mod 7)]
    for cnd in ['a', 'x', '%', 'q', 'w']:
      assert memchr(h, cnd) == h.find(cnd)
      assert memrchr(h, cnd) == naiveRfind(h, cnd)
      let z1 = h.find('z')
      assert memchr2(h, cnd, 'z') == firstOf2(h.find(cnd), z1)
      assert memchr3(h, cnd, 'z', 'y') ==
          firstOf3(h.find(cnd), z1, h.find('y'))
      assert memrchr2(h, cnd, 'z') == naiveRfind2(h, cnd, 'z')
    # memmem cross-checks
    let subs2 = ["", "a", "ab", "xyz", "zz", "abcxyz", "q"]
    for sub in subs2:
      assert memmem(h, sub) == h.find(sub)
      assert memrmem(h, sub) == naiveMemmemRev(h, sub)
    rng = (rng * 3 + iter) mod 2147483648
    inc iter

  echo "memchr: all tests passed"

main()
