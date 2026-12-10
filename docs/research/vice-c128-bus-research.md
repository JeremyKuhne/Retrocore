# VICE 3.99 C128 bus/timing research — evidence memo

Scope: what VICE 3.99 (the locally staged VICE sources, an architectural reference, **not** cycle truth) appears to
model for C128 bus-master arbitration, contention, MMU gating and the 8502 — versus documented hardware behaviour.
This memo deliberately cites no files, line numbers or identifiers: it describes the reference implementation in
prose, so read each statement as a *reading* of that code rather than a pointer into it, and re-derive anything you
plan to rely on. **[HW]** = real C128 hardware claim, **[VICE]** = VICE's approximation of it, **[UNVERIFIED]** =
not confirmed against that reference implementation.

Headline: **VICE has no per-column fetch-slot model and no VICK/VICKFIX-style signal decode.** Its stand-in for
contention is (a) bad-line and sprite *cycle stealing* on the VIC-IIe fetch path, (b) *clock stretching* on the
VIC-IIe/VIC read and write paths, including a per-CPU cycle-stretch indicator that the C128 build sets but never
reads, and (c) a *clock-delay* constant for VDC block ops. Retrocore's fetch-first / BA-low design maps onto
(a)+(b), not onto a VICE fetch-slot design, because VICE has none.

## 1. Bus-master arbitration: who steals 8502 cycles

- [VICE] A bad-line matrix fetch *steals* `40 + 3` CPU cycles per bad line, and only while VICE's fast-mode flag is
  clear and neither the bad-line steal nor the colour-fetch disable is set. The sprite fetches at the end of the
  sprite window are charged the same way, a per-slot cycle count.
- [VICE] Fetch events are *alarms* on a VIC alarm clock, not reserved bus slots: the sprite-fetch alarm is armed at
  `line start + sprite fetch cycle + 1`, and a matrix-fetch alarm that is already armed is *re-armed earlier* when
  sprites are switched on. Retrocore reserves the slot instead of arming a timer against it.
- [VICE] Bad-line window: lines `$30–$F7`; sprite-fetch cycle 54 (PAL) / 55 (NTSC, old-PAL and PAL-N included);
  sprite X-wrap at 504/520/512/520 depending on which timing model is active.
- [VICE] A bad-line fetch leaves the VIC's "idle" text/graphics fetch state and resets the sprite y counter — that
  idle/fetch state exists, is carried per line, and survives a snapshot round trip.
- [VICE] Colour RAM *and* the chargen/graphics fetch bank are both gated: one VIC-IIe register bit switches colour
  fetches off, and the 128's "graphics fetch bank" ($D03D) is modelled as a resource of its own.
- [VICE] The C128's dedicated DMA slot is the **Z80**, not the VDC: VICE timeslices the Z80 there, and switching the
  MMU between the two processors triggers that timeslice (or the interrupt-DMA entry) — the only wired "second bus
  master" on the C128 besides the VIC clock-stretch path.
- [VICE] A generic DMA host for the CPU core exists — its own comment offers a REU-accuracy emulation as the reason
  it is there — but it is not wired up for the C128's VDC.
- [VICE] No per-access stretch-mask or fetch-region lookup exists *anywhere* in this checkout — no helper, no
  video-fetch-mode table, no masks. (An earlier draft of this memo described such a helper, with region masks, as
  disabled dead code; that was wrong, nothing like it is in the tree.) Clock stretching is applied *per access* by
  the VIC's read and write clock-stretch helpers: they first service the memory-refresh alarm clock, then — only in
  fast mode, and on the read path only while the half-cycle parity is even — add half-cycles, either raising the
  CPU's cycle-stretch indicator or stepping the CPU clock (one more for a read-modify-write I/O access). Nothing
  anywhere consults a per-column fetch slot, slot table or fetch-mode entry. The $D000-$DFFF io-handler wrappers are
  what call those helpers: on a non-read-modify-write write a wrapper takes a (half) cycle back, runs the
  read-stretch path and then puts that cycle back.

Gating bits as VICE sees them: its fast-mode flag (the 2 MHz clock mode, set from MMU/VCN register state — the
exact 8502-cycle effect in 2 MHz mode is **[UNVERIFIED]** here), its bad-line-steal disable, and its colour-fetch
disable (an R18-style disable bit). [HW] On a real C128 the VIC-IIe fetches during bad lines *and* every other
cycle in 2 MHz video mode, and VDC fetches are independent — VICE models only the 1 MHz case as cycle-steal and
*skips* stealing entirely in fast mode (see §5).

## 2. $DE00/$DF00, windows and bank mapping

- [VICE] **$DE00-$DFFF and $DF00-$DFFF are not MMU registers and not physical RAM in VICE.** They are generic
  io-handler pages — the C64's io-source machinery, reused on the C128. Default residents: **SID2 at $DE00 and
  SID3 at $DF00** (those are VICE's default SID addresses) plus optional cartridge hardware (warpspeed128,
  partner128, comal80, gmod2c128, magicdesk128). A read that reaches no device returns VICE's PHI1 stand-in: the
  last value the CPU fetched in fast mode, otherwise the video-data-table byte at the current PHI2 phase — VICE's
  own note for that path says outright that no valid I/O source was read, so it answers with the video side. Its
  collision methods for detaching or AND-ing wires collapse multi-device reads onto that same stand-in. In the
  statically built C128 maps those handlers are installed only for the I/O-visible configurations; elsewhere the
  $DE and $DF pages get chargen, function-ROM or RAM handlers instead.
- [VICE→HW bridge] These pages sit *inside* the C128 IO2 space $D000-$DFFF. In the RAM configurations where the MMU
  maps RAM there, the io handlers are simply hidden (io mapping applies over RAM only in the non-RAM
  configurations) — so VICE's having SID2/3 at $DE00/$DF00 tells you nothing about physical RAM there. [HW]
  $DE00-$DFFF is 64K-RAM overlay in RAM configurations 3/7 — treat that as **UNVERIFIED against VICE**; VICE's
  SID2/3 placement there is a VICE-side convenience.
- [VICE] Dual mapping: MMU CR bits 6-7 select banks for **$4000-$7FFF and $C000-$FFFF together** (one 2-bit field,
  not two); bank1 is the *other* 64K bank. Which bank plays which role is fixed per RAM configuration in the
  statically built maps, and VICE's MMU dump prints the whole map for every configuration.
- [VICE] Colour RAM is a *separate* matter from those bank pages: its io-handler wrappers sit at $D800-$DBFF in the
  I/O-visible configurations and wrap the 1K colour-RAM core VICE shares with the 64. A read returns the stored
  nibble together with the PHI2-phase stand-in — the last fetched value in fast mode — in the other nibble, and a
  write keeps only the low nibble, so a colour-RAM read can never return a clean byte there. That is VICE's
  approximation of the floating data bus, not a bus-float model. No colour-RAM (or data-bus float) model exists for
  the $DE00/$DF00 slots: those are io-handler pages, not 4-bit RAM.
- [VICE] No "no VIC/VDC DMA" mode found — no idempotent "disable DMA" MMU bit in this checkout. The closest things
  are the colour-fetch disable bit (an R18-style bit) and the VDC's R25 bit 4, "double pixel a.k.a. 40-column
  mode", which halves the VDC's character width: VICE knows 40-column mode *uses the VDC* at a reduced dot rate,
  but models no main-RAM fetch consequences of it.

## 3. VDC (8563) bus model

- [VICE] VDC **block COPY and FILL work on private VRAM only**: the block move copies byte by byte between
  VDC-internal VRAM locations, through the chip's private VRAM read and write helpers, with 16-bit addresses
  wrapping in 64K of VRAM. No main-RAM reads → VICE models **no main-RAM corruption** from VDC block ops, i.e.
  nothing analogous to VIC-II screen-RAM corruption is representable in VICE at all.
- [VICE] Block ops cost the CPU *time*, not bus slots: arming one arms the status-clear clock `blklen*120/100`
  cycles ahead for COPY and `blklen*66/100` for FILL, and VICE's own note there says a copy takes longer than a
  fill. 66/100 ≈ 0.66 clk/byte, 120/100 ≈ 1.2 clk/byte. Whether a real VDC copy reads main RAM is
  **[UNVERIFIED]** — VICE simply does not model a main-RAM path for these.
- [VICE] A VDC register write first *flushes the pending VIC/timing alarms*, at a point where VICE assumes the
  CPU's read-modify-write indicator is idle — that flush is bookkeeping before the write is applied, not a VDC
  bus-contention model.
- Consequence for Retrocore: the VDC's real "fetch every cycle at the dot clock" contention cannot be validated
  against VICE. Validate against MAME's PHI2-decode/Bus-RDY model or measured traces instead (see §5).

## 4. 8502 vs 6510 in VICE

- **No opcode-table delta.** One generic 6502-era core is compiled for the C128: the 128's CPU wrapper pulls in the
  shared core rather than carrying an 8502 table of its own.
  - $EB is a plain SBC alias, timed as SBC.
  - The one-byte "stack" opcodes $12/$22/$32/$42/$52/$62/$72/$92/$B2/$D2/$F2 are **JAM** (the illegal-opcode jam,
    which parks the CPU in the jammed state); no stack-op implementation exists.
  - A region of 8502-specific code *does* exist, but it is **fetch timing only** and **never compiled**: the symbol
    that would select it is defined nowhere in the tree. Inside it sit the per-opcode prefetch table and the
    MMU-translate variants of the opcode fetch, which time opcode fetches as two-cycle blocks, service the
    memory-refresh alarm per fetched half-cycle and consume the CPU's cycle-stretch indicator — in other words, the
    indicator's *only* consumers sit in that dead region, and the code that does compile needs its fetch table only
    to decide whether the optional third operand fetch happens.
- "8502 cycle stretch indicator": the C128 CPU wrapper declares one, in a comment that names it exactly that. It is
  set **only in fast mode**, and only while the half-cycle parity is even. Because every read of it lives in the
  never-compiled 8502 region above, the shipped C128 build *sets but never consumes* it — no live timing depends on
  it. Separately, in fast mode the VIC's clock-add helper divides the amount it adds by 2 and accumulates the
  remainder, so VICE counts *VIC-clock* half cycles against the stretched CPU clock.
- "Memory refresh in fast mode": the C128's CPU wrapper keeps a rolling memory-refresh alarm counter, described in
  its comment as an 8502 refresh alarm counter. Each stretch check either advances it (one beat, or two for a
  read-modify-write) or, near the end of a line, jumps it forward by the rest of the line plus eleven beats —
  VICE's stand-in for the real machine's periodic DRAM-refresh slots that stretch PHI2, with the "last ~15 cycles
  of the line" window as its wrap heuristic.
- Fast-mode data-path deltas that *do* exist (as close as VICE gets to 8502-vs-6510 behaviour): with the fast-mode
  flag set, ANE/ARR compute `(A|0xee)&X&imm` — VICE notes the 8502 always uses 0xee there — and LXA skips its OR
  step, which its comment likewise attributes to the 8502. Its ISB and ARR sequences feed the incremented operand
  straight back into the same subtract used by SBC. [HW] A real 8502 keeps these illegal-opcode quirks in slow mode
  too — VICE gates them on fast mode only; treat as an approximation.

## 5. Caveats: where VICE/MAME/hardware disagree, or VICE admits approximation

1. VICE's MMU address-translation mode is disabled by default and marked deprecated in its own configuration
   header, which also carries a FIXME saying that whole body of old code should probably be removed, dated
   nov.2026. VICE's main path uses per-RAM-configuration 64K maps with the deprecated translation code off; there
   is **no PLA-hash model** — no decode anywhere of PHI2, VA14-15, BA, AEC, DMAACK or the VICFIX-style fix lines.
2. DMA ignores MMU translation. VICE says so in FIXME comments of its own, more than once: it assumes DMA
   transfers do *not* follow the MMU's page-0 translation, and it flags the page-1 and shared-RAM windows, and the
   BASIC and Kernal replacement-under-DMA cases, as unresolved. Its DMA-bank and read/write DMA paths reach RAM and
   DMA banks directly, bypassing the CPU-side translation.
3. A further FIXME in the C128 CPU wrapper admits that first-page and zero-page access should have gone through the
   memory-access functions too — the Z80/DMA-side page access bypasses the map machinery as well.
4. Cycle-steal bookkeeping is self-admittedly fragile: VICE resets the CPU's read-modify-write indicator when a
   snapshot is *loaded*, with a comment calling that a kludge to stop the VIC-II from stealing the wrong number of
   cycles, and elsewhere warns that the older read-ahead-of-the-third-byte hack can break stealing badly. VICE
   therefore keeps a per-CPU read-modify-write indicator (6502/6510 behaviour) purely so VIC timing matches CPU state.
5. Fast (2 MHz) mode: VICE **switches cycle stealing off** while its fast-mode flag is set and counts clocks in
   half-cycles instead. A real C128 in 2 MHz video keeps fetching (every other cycle) with contention — so VICE's
   fast-mode timing **cannot be used as an oracle** for 2 MHz contention, and its fast mode is not exactly the
   real 2 MHz mode.
6. VICE's trap ROM (which replaces the Kernal for *opcode fetches* only, through a two-byte trap opcode) and its
   p0h/p1h page latches: a VICE device for making page-2 fetches see translated banks — not hardware. The real
   8502/8563/VIC-IIe interplay they stand for is **[UNVERIFIED]** against VICE here.
7. MAME reference (background, not in this checkout): the 27-bit PLA hash decodes via PHI2, VA14/15, CHAREN,
   HI/LO banks, BA, VMA5/4, MS0-3, EXROM/GAME, R/W, AEC, A10-A15, Z80IO/Z80EN, VICFIX, DMAACK and the 128/256
   width line — VICE encodes hints of these as io-handler placement plus per-access clock stretch and its own
   expansion-port and Ultimax-style PHI1/PHI2 bus pointers, never as signals. A fetch-slot core (Retrocore) should
   compare against MAME's decode, not VICE's masks.

## 6. Fixtures / traces VICE exposes for oracle validation

- **Snapshot state**: VICE carries the VIC's per-line state through a snapshot — the idle fetch state, the sprite
  DMA masks (current and next), the tick at which the next fetch or DMA event is due, and what kind of event it is
  (matrix fetch, sprite check or sprite fetch). A VICE snapshot plus trace replay therefore yields the
  *approximate* cycle count per fetch slot: a bad-line matrix fetch is 40 + 3 stolen cycles raised at around cycle
  11 of the line, and a sprite fetch costs its per-slot cycle count from cycle 54 (PAL) or 55 (NTSC). Useful as a
  *plausibility* oracle only, because VICE re-arms its fetch alarms dynamically (the re-arm near the end of a
  line, and the sprite-DMA check it forces when the sprite-enable bit is written) and no per-column slot truth
  exists in it.
- **MMU dump**: VICE's MMU dump prints the full per-RAM-configuration 64K map, in the style of its
  configuration/page register dumps — a ready-made dump format for a Retrocore↔VICE MMU-translation oracle
  (compare map entries, not cycles).
- **CPU-history trace**: with VICE's CPU-memory-history feature compiled in, the CPU core records every bus fetch
  with its cycle and its memory space — the closest thing here to a bus-access trace.
- **Debug flags**: the CPU trace flag prints the opcode and its operand bytes per instruction; the VIC's
  sprite-DMA flag prints one line per sprite DMA fetch; the VDC's register-debug mode logs every VDC register and
  data write, plus a trace line per fill.
- **Constants worth lifting as expectations to verify on real hardware** (VIC-IIe/VIC-II): bad-line range
  $30-$F7, sprite-fetch cycle 54 (PAL)/55 (NTSC), sprite wrap-X 504/520/512/520, bad-line fetch = 40 chars + 3
  stolen cycles, VDC copy/fill = 1.2/0.66 clk/byte. Mark every one as *VICE approximation* until measured.
