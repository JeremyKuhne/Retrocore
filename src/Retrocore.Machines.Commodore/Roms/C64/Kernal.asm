; retrocore: style=strict ignore=unlinked-name:PAL -- the television standard in prose
;; COMMODORE 64 KERNAL ROM 901227-01, -02 AND -03
;;
;; The kernal is the 64's operating system, in the last 6,995 bytes of the chip at $E000-$FFFF, from $E4AD (6,985
;; from $E4B7 in 901227-02 and -03; BASIC's last part is the chip's first 1,197 or 1,207 bytes). It holds the screen
;; editor, which draws the 40 by 25 screen through the VIC-II and reads the keyboard through CIA 1; the devices behind
;; BASIC's OPEN, CLOSE, GET#, INPUT#, PRINT#, CMD, LOAD, SAVE and VERIFY: the keyboard (0), the Datasette (1), RS-232
;; on the user port (2), the screen (3) and the serial bus (4-30), where the disk drives and printers are; the jiffy
;; clock; start-up, with the RAM test that finds the top of BASIC's RAM; and the interrupts. It is the VIC-20's kernal
;; moved to the 64's hardware: two 6526 CIAs in place of two 6522 VIAs, the VIC-II, the colour RAM at $D800, the
;; 6510's port at $00 and $01, and the SID.
;;
;; THE LAYOUT
;;
;; - $E4D3 (-03) or $E4DA (-02): the patch area, routines Commodore added below the editor (Kernal.PatchArea.asm);
;;   901227-01 has none, and the chip is filled with $AA from BASIC's end to $E500.
;; - $E500: the screen editor and the keyboard scan, with the IRQ's jiffy routine (Kernal.Editor.asm).
;; - $ED09: the serial bus (Kernal.Serial.asm).
;; - $EEBB: RS-232's sending, receiving, channels and buffers (Kernal.Rs232.asm).
;; - $F0BD: the messages, the channels, OPEN and CLOSE, LOAD and SAVE, the clock and the errors
;;   (Kernal.Channels.asm).
;; - $F72C: the tape: headers, buffers, the motor and the interrupt routines that read and write the pulses
;;   (Kernal.Tape.asm).
;; - $FCE2: start-up, the RAM test and the small system calls (Kernal.Startup.asm).
;; - $FE43: the NMI, with RS-232's bit timing, the IRQ's entry, and in -02 and -03 the start-up patches that tell PAL
;;   from NTSC (Kernal.Interrupts.asm).
;; - $FF80: the version byte (-02 and -03), the jump table from $FF81, and the processor's vectors
;;   (Kernal.JumpTable.asm).
;;
;; Programs call the kernal through the jump table (<KernalOpen> and the other `Kernal` names), and 12 of its 39
;; entries go through the RAM vectors at $0314-$0333 (LOAD and SAVE after taking their addresses), which a program
;; may point at its own code; <Startup::RestoreVectors> sets them back.
;;
;; THE NAMES
;;
;; The code is arranged in families, scopes spread through the ROM, as the VIC-20's is: `Editor`, `Serial`, `Rs232`,
;; `Channels`, `Clock`, `Tape`, `Startup` and `Interrupts`. The jump table, the RAM vectors, the hardware and the
;; variables that several families or programs use are top level. A routine that is the VIC-20's routine, doing the
;; same job on the 64's hardware, has the VIC-20 kernal's name. Commodore's names from its listings of the three
;; kernals (K64R1, K64R2 and K64R3), and the names both editions of *Mapping the Commodore 64* (M64, M64C) and the
;; Programmer's Reference Guide (C64PRG) give, are kept in each definition's `Also:`, citing the documents that give the
;; name to that definition. A name that the listings give a routine, and the references its jump-table entry, stays
;; on the entry; the routine names it in prose. docs/conversions/C64KernalRenames.md has the listings' names with their
;; new ones, and docs/conversions/C64.md the decisions.
;;
;; THE REVISIONS
;;
;; <REVISION> picks the chip, and the source shows each revision's changes where they are, under `.if REVISION`:
;;
;; - 1: 901227-01, the first. Its timings assume a 1 MHz processor (the jiffy timer and the RS-232 baud rates), it
;;   clears the colour RAM to white with each screen line, and the tape waits for a key after FOUND.
;; - 2: 901227-02, the "universal" kernal for NTSC and PAL 64s. Start-up tells a PAL VIC-II from an NTSC one
;;   (`Startup::InitializeEditor`), and the jiffy timer and RS-232's bit times follow the standard's clock; cleared
;;   lines take the background colour; the tape's wait after FOUND ends after 8.5 to 12.8 seconds; when RS-232's OPEN
;;   finds DSR missing, it records the error with JSR and goes on, where -01 jumps to it and returns without its
;;   buffers; the version byte at $FF80 is 0, and BASIC's part of the chip gains a patch for PRINT#.
;; - 3: 901227-03. Cleared lines take the cursor's colour; the colour pointer follows the cursor, as the listing says
;;   (reading the code, in -01 and -02 a DEL from a line's first column leaves it on another line); RS-232 starts each
;;   received byte's parity afresh; the screen editor finds the start of the line being input differently; and the
;;   version byte is 3.
;;
;; Assembles byte-identically to the kernal chips from $E4AD (<REVISION> = 1) or $E4B7 (2 and 3); with BASIC's source
;; (C64/Basic.asm, built with the same <REVISION>), which ends just before, they make the whole chip. Maintained
;; by hand.

.cpu Mos6502

.ifndef REVISION
;; The kernal chip: 1, 2 or 3 for 901227-01, -02 or -03.
REVISION = 3
.endif
.assert REVISION >= 1 && REVISION <= 3, "REVISION is 1, 2 or 3."

.include "Kernal.Equates.asm"

.if REVISION = 1
    .org $E4AD
.else
    .org $E4B7
.endif

    ; BASIC's part of the chip ends at $E4AC (or $E4B6); the chip is filled with $AA up to the patch area (to the
    ; screen editor in 901227-01).
.if REVISION = 1
    .res $E500 - *, $AA
.endif
.if REVISION = 2
    .res $E4DA - *, $AA
.endif
.if REVISION = 3
    .res $E4D3 - *, $AA
.endif

.include "Kernal.PatchArea.asm"
.include "Kernal.Editor.asm"
.include "Kernal.Serial.asm"
.include "Kernal.Rs232.asm"
.include "Kernal.Channels.asm"
.include "Kernal.Tape.asm"
.include "Kernal.Startup.asm"
.include "Kernal.Interrupts.asm"
.include "Kernal.JumpTable.asm"

.assert * = $10000, "The kernal ends at the processor's vectors."
