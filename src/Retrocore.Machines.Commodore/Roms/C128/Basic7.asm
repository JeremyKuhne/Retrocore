;; COMMODORE 128 BASIC 7.0 ($4000-$AFFF)
;;
;; BASIC 7.0 fills the lower BASIC chip, 318018 at $4000-$7FFF, and the first 12K of the upper one, 318019 at
;; $8000-$BFFF, whose last 4K is the monitor (MachineLanguageMonitor.asm). It is Microsoft's 6502 BASIC grown by
;; Commodore: the 64's interpreter and floating-point package, BASIC 4's disk commands, and statements for the 128's
;; graphics (a 320 x 200 bit map, shapes, scaling), sprites, sound and music, windows, function keys, structured
;; loops, error trapping and memory banks. Program text lives in RAM bank 0 from $1C00 (or $4000 with a bit map) and
;; variables, arrays and strings in bank 1; the interpreter reads them through the kernal's bank routines.
;;
;; THE LAYOUT
;;
;; - $4000 (Basic7.Interpreter.asm): the entries, start-up, the token tables and CRUNCH, the dispatch tables, the
;;   errors, the main loop and the statement loop, the run-time stack and line search.
;; - $50E2 (Basic7.Statements.asm): LIST to KEY, the statements of the 64's BASIC and the 128's control statements.
;; - $61A8 (Basic7.Graphics.asm): the graphics statements, PAINT to GRAPHIC.
;; - $6BC9 (Basic7.SpritesSound.asm): BANK, SLEEP, WAIT, the sprite and sound statements, WINDOW, BOOT, SPRDEF,
;;   SPRSAV, FAST and SLOW.
;; - $77D7 (Basic7.Evaluation.asm): the expression evaluator, variables and arrays; -04's patches at $7E82.
;; - $8000 (Basic7.Functions.asm): the functions and the string routines.
;; - $882E (Basic7.Math.asm): the floating-point package, garbage collection, the kernal calls, LOAD and SAVE,
;;   the trigonometric functions, PRINT USING and INSTR.
;; - $9A74 (Basic7.GraphicsCore.asm): the graphics routines the statements share.
;; - $A07E (Basic7.Disk.asm): the disk statements, BASIC's interrupt handler, STASH, FETCH and SWAP, -04's patch
;;   at $AA6E, the designers' encoded message and the jump table at $AF00.
;;
;; REVISION picks the chips: 2 (318018-02 and 318019-02) or 4 (-04). -04 fixes LIST and DELETE's line range,
;; CIRCLE's default y radius, ST after RS-232, CHAR on the 80-column screen, RENUMBER's memory check, DELETE near
;; the top of memory (and returns instead of going to READY), PLAY's tuning (with PAL tables), TRAP's string
;; temporaries, RSPRITE's and RSPPOS's sprite range, PRINT USING's floating dollar sign, negative relative
;; coordinates, DOPEN's and APPEND's error check and the multiply's rounding; it says 1986 at power-on, and adds
;; copyright notices and signatures at the chips' ends, and sets their revision bytes to 1.
;;
;; Names follow Commodore's BASIC 7.0 listing (B128), with `$` in a name made `_`; the names Mapping the Commodore 128
;; (M128) gives that differ are kept with Also:. The jump table's entries are J and their targets' names. The
;; listing's numbered local labels are our own names, after what the code does.
;;
;; Maintained by hand. C128RomSourceTests check that each revision assembles byte-identically to its chips.

.cpu Mos6502

.ifndef REVISION
;; The chips: 2 for 318018-02 and 318019-02, 4 for -04.
REVISION = 4
.endif
.assert REVISION = 2 .or REVISION = 4, "REVISION is 2 (318018-02, 318019-02) or 4 (-04)."

.include "Basic7.Equates.asm"

.org $4000

.include "Basic7.Interpreter.asm"
.include "Basic7.Statements.asm"
.include "Basic7.Graphics.asm"
.include "Basic7.SpritesSound.asm"
.include "Basic7.Evaluation.asm"
.include "Basic7.Functions.asm"
.include "Basic7.Math.asm"
.include "Basic7.GraphicsCore.asm"
.include "Basic7.Disk.asm"

.assert * = $B000, "BASIC ends where the monitor starts."
