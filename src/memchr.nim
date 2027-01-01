## memchr — a port of the portable algorithms of the Rust `memchr` crate
## (BurntSushi/memchr) to Nimony.
##
## - `memchr`/`memrchr`/`memchr2`/`memrchr2`/`memchr3`/`memrchr3`/`count`
##   are the word-at-a-time (SWAR) searchers of `src/arch/all/memchr.rs`:
##   a `uint64` is treated as 8 byte-lanes and zero bytes are detected with
##   the classic `(x - LO) and not x and HI` trick ("Matters Computational",
##   J. Arndt).
## - `memmem`/`memrmem` implement the Two-Way substring search algorithm
##   of `src/arch/all/twoway.rs` (Crochemore & Perrin), including the
##   critical-factorization (minimal/maximal suffix) preprocessing, the
##   Boyer-Moore-style last-byte bitset skip and both the small-period and
##   large-period search loops.
##
## All functions return a byte index; -1 means "not found".

const
  WordBytes = 8
  LoopBytes = 16 # One's search loop examines two words per iteration
  Ones = 0x0101010101010101'u64
  Highs = 0x8080808080808080'u64

func splat(b: uint8): uint64 {.inline.} =
  ## Repeat `b` into every byte lane of a word.
  result = uint64(b) * Ones

func hasZeroByte(x: uint64): bool {.inline.} =
  ## True when any 8-bit lane of `x` is zero.
  result = ((x - Ones) and (x xor 0xFFFFFFFFFFFFFFFF'u64) and Highs) != 0'u64

func readWord(s: string; i: int): uint64 {.inline.} =
  ## Little-endian 8-byte load at index `i` (8 bytes are readable).
  result = 0'u64
  for k in 0 ..< 8:
    result = result or (uint64(ord(s[i + k])) shl (8 * k))

func fwdByteByByte(s: string; fromI, toI: int; n1: uint8): int =
  result = -1
  var i = fromI
  while i < toI:
    if uint8(ord(s[i])) == n1:
      return i
    i += 1

func fwdByteByByte2(s: string; fromI, toI: int; n1, n2: uint8): int =
  result = -1
  var i = fromI
  while i < toI:
    let b = uint8(ord(s[i]))
    if b == n1 or b == n2:
      return i
    i += 1

func fwdByteByByte3(s: string; fromI, toI: int; n1, n2, n3: uint8): int =
  result = -1
  var i = fromI
  while i < toI:
    let b = uint8(ord(s[i]))
    if b == n1 or b == n2 or b == n3:
      return i
    i += 1

func revByteByByte(s: string; fromI, toI: int; n1: uint8): int =
  result = -1
  var i = toI - 1
  while i >= fromI:
    if uint8(ord(s[i])) == n1:
      return i
    i -= 1

func revByteByByte2(s: string; fromI, toI: int; n1, n2: uint8): int =
  result = -1
  var i = toI - 1
  while i >= fromI:
    let b = uint8(ord(s[i]))
    if b == n1 or b == n2:
      return i
    i -= 1

func revByteByByte3(s: string; fromI, toI: int; n1, n2, n3: uint8): int =
  result = -1
  var i = toI - 1
  while i >= fromI:
    let b = uint8(ord(s[i]))
    if b == n1 or b == n2 or b == n3:
      return i
    i -= 1

# ---------------------------------------------------------------------------
# One / Two / Three: the SWAR searchers (port of src/arch/all/memchr.rs).
# The Rust version walks raw pointers with aligned loads; this port walks
# string indices, which preserves the word-at-a-time structure exactly.
# ---------------------------------------------------------------------------

func find1(s: string; n1: uint8): int =
  let n = s.len
  if n == 0:
    return -1
  if n < WordBytes:
    return fwdByteByByte(s, 0, n, n1)
  let v1 = splat(n1)
  if hasZeroByte(v1 xor readWord(s, 0)):
    return fwdByteByByte(s, 0, n, n1)
  var i = WordBytes
  if n <= LoopBytes:
    return fwdByteByByte(s, i, n, n1)
  while i + LoopBytes <= n:
    if hasZeroByte(v1 xor readWord(s, i)) or
        hasZeroByte(v1 xor readWord(s, i + WordBytes)):
      break
    i += LoopBytes
  result = fwdByteByByte(s, i, n, n1)

func rfind1(s: string; n1: uint8): int =
  let n = s.len
  if n == 0:
    return -1
  if n < WordBytes:
    return revByteByByte(s, 0, n, n1)
  let v1 = splat(n1)
  if hasZeroByte(v1 xor readWord(s, n - WordBytes)):
    return revByteByByte(s, 0, n, n1)
  var i = n
  while i >= LoopBytes:
    if hasZeroByte(v1 xor readWord(s, i - LoopBytes)) or
        hasZeroByte(v1 xor readWord(s, i - WordBytes)):
      break
    i -= LoopBytes
  result = revByteByByte(s, 0, i, n1)

func find2(s: string; n1, n2: uint8): int =
  let n = s.len
  if n == 0:
    return -1
  if n < WordBytes:
    return fwdByteByByte2(s, 0, n, n1, n2)
  let v1 = splat(n1)
  let v2 = splat(n2)
  if hasZeroByte(v1 xor readWord(s, 0)) or hasZeroByte(v2 xor readWord(s, 0)):
    return fwdByteByByte2(s, 0, n, n1, n2)
  var i = WordBytes
  while i + WordBytes <= n:
    let w = readWord(s, i)
    if hasZeroByte(v1 xor w) or hasZeroByte(v2 xor w):
      break
    i += WordBytes
  result = fwdByteByByte2(s, i, n, n1, n2)

func rfind2(s: string; n1, n2: uint8): int =
  let n = s.len
  if n == 0:
    return -1
  if n < WordBytes:
    return revByteByByte2(s, 0, n, n1, n2)
  let v1 = splat(n1)
  let v2 = splat(n2)
  if hasZeroByte(v1 xor readWord(s, n - WordBytes)) or
      hasZeroByte(v2 xor readWord(s, n - WordBytes)):
    return revByteByByte2(s, 0, n, n1, n2)
  var i = n
  while i >= WordBytes:
    let w = readWord(s, i - WordBytes)
    if hasZeroByte(v1 xor w) or hasZeroByte(v2 xor w):
      break
    i -= WordBytes
  result = revByteByByte2(s, 0, i, n1, n2)

func find3(s: string; n1, n2, n3: uint8): int =
  let n = s.len
  if n == 0:
    return -1
  if n < WordBytes:
    return fwdByteByByte3(s, 0, n, n1, n2, n3)
  let v1 = splat(n1)
  let v2 = splat(n2)
  let v3 = splat(n3)
  let first = readWord(s, 0)
  if hasZeroByte(v1 xor first) or hasZeroByte(v2 xor first) or
      hasZeroByte(v3 xor first):
    return fwdByteByByte3(s, 0, n, n1, n2, n3)
  var i = WordBytes
  while i + WordBytes <= n:
    let w = readWord(s, i)
    if hasZeroByte(v1 xor w) or hasZeroByte(v2 xor w) or hasZeroByte(v3 xor w):
      break
    i += WordBytes
  result = fwdByteByByte3(s, i, n, n1, n2, n3)

func rfind3(s: string; n1, n2, n3: uint8): int =
  let n = s.len
  if n == 0:
    return -1
  if n < WordBytes:
    return revByteByByte3(s, 0, n, n1, n2, n3)
  let v1 = splat(n1)
  let v2 = splat(n2)
  let v3 = splat(n3)
  let last = readWord(s, n - WordBytes)
  if hasZeroByte(v1 xor last) or hasZeroByte(v2 xor last) or
      hasZeroByte(v3 xor last):
    return revByteByByte3(s, 0, n, n1, n2, n3)
  var i = n
  while i >= WordBytes:
    let w = readWord(s, i - WordBytes)
    if hasZeroByte(v1 xor w) or hasZeroByte(v2 xor w) or hasZeroByte(v3 xor w):
      break
    i -= WordBytes
  result = revByteByByte3(s, 0, i, n1, n2, n3)

# ---------------------------------------------------------------------------
# Public memchr API.
# ---------------------------------------------------------------------------

func memchr*(haystack: string; needle: char): int {.inline.} =
  ## Index of the first occurrence of `needle`, or -1.
  result = find1(haystack, uint8(ord(needle)))

func memrchr*(haystack: string; needle: char): int {.inline.} =
  ## Index of the last occurrence of `needle`, or -1.
  result = rfind1(haystack, uint8(ord(needle)))

func memchr2*(haystack: string; c1, c2: char): int {.inline.} =
  ## Index of the first occurrence of `c1` or `c2`, or -1.
  result = find2(haystack, uint8(ord(c1)), uint8(ord(c2)))

func memrchr2*(haystack: string; c1, c2: char): int {.inline.} =
  ## Index of the last occurrence of `c1` or `c2`, or -1.
  result = rfind2(haystack, uint8(ord(c1)), uint8(ord(c2)))

func memchr3*(haystack: string; c1, c2, c3: char): int {.inline.} =
  ## Index of the first occurrence of `c1`, `c2` or `c3`, or -1.
  result = find3(haystack, uint8(ord(c1)), uint8(ord(c2)), uint8(ord(c3)))

func memrchr3*(haystack: string; c1, c2, c3: char): int {.inline.} =
  ## Index of the last occurrence of `c1`, `c2` or `c3`, or -1.
  result = rfind3(haystack, uint8(ord(c1)), uint8(ord(c2)), uint8(ord(c3)))

func countByte*(haystack: string; needle: char): int =
  ## Number of occurrences of `needle` (the crate's `One::count` fallback:
  ## sadly the SWAR approach was removed upstream, so this is byte-at-a-time).
  result = 0
  for i in 0 ..< haystack.len:
    if haystack[i] == needle:
      result += 1

# ---------------------------------------------------------------------------
# Two-Way substring search (port of src/arch/all/twoway.rs).
# ---------------------------------------------------------------------------

type
  SuffixKind* {.pure.} = enum
    skMinimal
    skMaximal

  Suffix* = object
    ## A suffix extracted from a needle along with its period. For forward
    ## suffixes `pos` is the inclusive start; for reverse suffixes the
    ## exclusive end.
    pos*: int
    period*: int

func suffixOrder(kind: SuffixKind; current, candidate: uint8): int =
  ## 1 = candidate supplants current (Accept), 2 = drop candidate (Skip),
  ## 0 = undecided (Push).
  result = 0
  if kind == skMinimal:
    if candidate < current:
      return 1
    elif candidate > current:
      return 2
  else:
    if candidate > current:
      return 1
    elif candidate < current:
      return 2

func suffixForward*(needle: string; kind: SuffixKind): Suffix =
  ## Minimal/maximal suffix of `needle` in the forward direction.
  result = Suffix(pos: 0, period: 1)
  var candidateStart = 1
  var offset = 0
  let n = needle.len
  while candidateStart + offset < n:
    let current = uint8(ord(needle[result.pos + offset]))
    let candidate = uint8(ord(needle[candidateStart + offset]))
    let o = suffixOrder(kind, current, candidate)
    if o == 1:
      result = Suffix(pos: candidateStart, period: 1)
      candidateStart += 1
      offset = 0
    elif o == 2:
      candidateStart += offset + 1
      offset = 0
      result.period = candidateStart - result.pos
    else:
      if offset + 1 == result.period:
        candidateStart += result.period
        offset = 0
      else:
        offset += 1

func suffixReverse*(needle: string; kind: SuffixKind): Suffix =
  ## Minimal/maximal suffix of `needle` in the reverse direction.
  result = Suffix(pos: needle.len, period: 1)
  let n = needle.len
  if n == 1:
    return result
  var candidateStart = n - 1
  var offset = 0
  while offset < candidateStart:
    let current = uint8(ord(needle[result.pos - offset - 1]))
    let candidate = uint8(ord(needle[candidateStart - offset - 1]))
    let o = suffixOrder(kind, current, candidate)
    if o == 1:
      result = Suffix(pos: candidateStart, period: 1)
      candidateStart -= 1
      offset = 0
    elif o == 2:
      candidateStart -= offset + 1
      offset = 0
      result.period = result.pos - candidateStart
    else:
      if offset + 1 == result.period:
        candidateStart -= result.period
        offset = 0
      else:
        offset += 1

func isPrefix*(h, n: string): bool =
  ## True iff `n` is a prefix of `h`.
  result = n.len <= h.len
  if result:
    for i in 0 ..< n.len:
      if h[i] != n[i]:
        return false

func isSuffix*(h, n: string): bool =
  ## True iff `n` is a suffix of `h`.
  result = n.len <= h.len
  if result:
    let off = h.len - n.len
    for i in 0 ..< n.len:
      if h[off + i] != n[i]:
        return false

type
  ApproxByteSet = object
    ## Bit i is set iff some needle byte satisfies b mod 64 == i. A byte not
    ## in the set cannot occur in the needle, so the candidate can be
    ## skipped entirely (Boyer-Moore-style shift).
    bits: uint64

func bitMask(b: uint8): uint64 {.inline.} =
  result = 1'u64 shl (int(b) mod 64)

func initByteSet(needle: string): ApproxByteSet =
  result = ApproxByteSet(bits: 0'u64)
  for i in 0 ..< needle.len:
    result.bits = result.bits or bitMask(uint8(ord(needle[i])))

func contains(bs: ApproxByteSet; b: uint8): bool {.inline.} =
  result = (bs.bits and bitMask(b)) != 0'u64

type
  TwoWay = object
    byteset: ApproxByteSet
    criticalPos: int
    small: bool     # Shift::Small { period } vs Shift::Large { shift }
    period: int
    shift: int

func initTwoWayForward(needle: string): TwoWay =
  let minSuffix = suffixForward(needle, skMinimal)
  let maxSuffix = suffixForward(needle, skMaximal)
  var periodLowerBound: int
  var criticalPos: int
  if minSuffix.pos > maxSuffix.pos:
    periodLowerBound = minSuffix.period
    criticalPos = minSuffix.pos
  else:
    periodLowerBound = maxSuffix.period
    criticalPos = maxSuffix.pos
  let n = needle.len
  let large = max(criticalPos, n - criticalPos)
  var small = false
  var period = 0
  var shift = large
  if criticalPos * 2 < n:
    # u = needle[0..<criticalPos], v = needle[criticalPos..<period bound]
    var u = ""
    var v = ""
    for i in 0 ..< criticalPos:
      u.add needle[i]
    for i in criticalPos ..< criticalPos + periodLowerBound:
      v.add needle[i]
    if isSuffix(v, u):
      small = true
      period = periodLowerBound
      shift = 0
  result = TwoWay(byteset: initByteSet(needle), criticalPos: criticalPos,
      small: small, period: period, shift: shift)

func initTwoWayReverse(needle: string): TwoWay =
  let minSuffix = suffixReverse(needle, skMinimal)
  let maxSuffix = suffixReverse(needle, skMaximal)
  var periodLowerBound: int
  var criticalPos: int
  if minSuffix.pos < maxSuffix.pos:
    periodLowerBound = minSuffix.period
    criticalPos = minSuffix.pos
  else:
    periodLowerBound = maxSuffix.period
    criticalPos = maxSuffix.pos
  let n = needle.len
  let large = max(criticalPos, n - criticalPos)
  var small = false
  var period = 0
  var shift = large
  if (n - criticalPos) * 2 < n:
    # v = needle[0..<criticalPos], u = needle[criticalPos..<n]
    var u = ""
    var v = ""
    for i in 0 ..< criticalPos:
      v.add needle[i]
    for i in criticalPos ..< n:
      u.add needle[i]
    # is_prefix(&v[v.len - period_lower_bound..], u)
    var tail = ""
    for i in (v.len - periodLowerBound) ..< v.len:
      tail.add v[i]
    if isPrefix(tail, u):
      small = true
      period = periodLowerBound
      shift = 0
  result = TwoWay(byteset: initByteSet(needle), criticalPos: criticalPos,
      small: small, period: period, shift: shift)

func findSmallImp(s, needle: string; tw: TwoWay): int =
  result = -1
  let nlen = needle.len
  let hlen = s.len
  if nlen == 0:
    return 0
  let lastBytePos = nlen - 1
  var pos = 0
  var shift = 0
  while pos + nlen <= hlen:
    var i = max(tw.criticalPos, shift)
    if not tw.byteset.contains(uint8(ord(s[pos + lastBytePos]))):
      pos += nlen
      shift = 0
      continue
    while i < nlen and needle[i] == s[pos + i]:
      i += 1
    if i < nlen:
      pos += i - tw.criticalPos + 1
      shift = 0
    else:
      var j = tw.criticalPos
      while j > shift and needle[j] == s[pos + j]:
        j -= 1
      if j <= shift and needle[shift] == s[pos + shift]:
        return pos
      pos += tw.period
      shift = nlen - tw.period

func findLargeImp(s, needle: string; tw: TwoWay): int =
  result = -1
  let nlen = needle.len
  let hlen = s.len
  if nlen == 0:
    return 0
  let lastBytePos = nlen - 1
  var pos = 0
  while pos + nlen <= hlen:
    if not tw.byteset.contains(uint8(ord(s[pos + lastBytePos]))):
      pos += nlen
      continue
    var i = tw.criticalPos
    while i < nlen and needle[i] == s[pos + i]:
      i += 1
    if i < nlen:
      pos += i - tw.criticalPos + 1
    else:
      var matched = true
      var j = tw.criticalPos - 1
      while j >= 0:
        if needle[j] != s[pos + j]:
          pos += tw.shift
          matched = false
          break
        j -= 1
      if matched:
        return pos

func rfindSmallImp(s, needle: string; tw: TwoWay): int =
  result = -1
  let nlen = needle.len
  let hlen = s.len
  if nlen == 0:
    return hlen
  let firstByte = needle[0]
  var pos = hlen
  var shift = nlen
  while pos >= nlen:
    if not tw.byteset.contains(uint8(ord(s[pos - nlen]))):
      pos -= nlen
      shift = nlen
      continue
    var i = min(tw.criticalPos, shift)
    while i > 0 and needle[i - 1] == s[pos - nlen + i - 1]:
      i -= 1
    if i > 0 or firstByte != s[pos - nlen]:
      pos -= tw.criticalPos - i + 1
      shift = nlen
    else:
      var j = tw.criticalPos
      while j < shift and needle[j] == s[pos - nlen + j]:
        j += 1
      if j >= shift:
        return pos - nlen
      pos -= tw.period
      shift = tw.period

func rfindLargeImp(s, needle: string; tw: TwoWay): int =
  result = -1
  let nlen = needle.len
  let hlen = s.len
  if nlen == 0:
    return hlen
  let firstByte = needle[0]
  var pos = hlen
  while pos >= nlen:
    if not tw.byteset.contains(uint8(ord(s[pos - nlen]))):
      pos -= nlen
      continue
    var i = tw.criticalPos
    while i > 0 and needle[i - 1] == s[pos - nlen + i - 1]:
      i -= 1
    if i > 0 or firstByte != s[pos - nlen]:
      pos -= tw.criticalPos - i + 1
    else:
      var j = tw.criticalPos
      while j < nlen and needle[j] == s[pos - nlen + j]:
        j += 1
      if j == nlen:
        return pos - nlen
      pos -= tw.shift

func memmem*(haystack: string; needle: string): int =
  ## Index of the first occurrence of `needle` in `haystack`, or -1.
  ## An empty needle matches at 0.
  let tw = initTwoWayForward(needle)
  if tw.small:
    result = findSmallImp(haystack, needle, tw)
  else:
    result = findLargeImp(haystack, needle, tw)

func memrmem*(haystack: string; needle: string): int =
  ## Index of the last occurrence of `needle` in `haystack`, or -1.
  ## An empty needle matches at `haystack.len`.
  let tw = initTwoWayReverse(needle)
  if tw.small:
    result = rfindSmallImp(haystack, needle, tw)
  else:
    result = rfindLargeImp(haystack, needle, tw)
