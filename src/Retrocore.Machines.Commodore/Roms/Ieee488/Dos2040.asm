; retrocore: style=strict
;; COMMODORE 2040 DOS 1.2: ROMS 901468-06 AND -07
;;
;; The disk drive's DOS, 8 KB at $E000-$FFFF in two 4 KB chips, 901468-06 at $E000 and 901468-07 at $F000. The 2040 is
;; a dual drive on the PET's IEEE-488 bus, drives 0 and 1 in one unit, and a computer of its own with two processors
;; that share four 1 KB RAM chips ($1000, $2000, $3000 and $4000 here). The DOS processor, a 6502, runs this ROM: the
;; bus, through two 6532 RIOTs whose RAM is its zero page and stack (data lines at $0200; handshakes, device number and
;; LEDs at $0280), the command channel and its commands, the directory, the block availability maps, the files and
;; channels and the error channel. The controller, a 6504 with its own ROM (Controller.asm, <MODEL> 2040: 901466-01),
;; runs the two mechanisms. The DOS asks it for the disk's work through the job queue at $1003, with each job's track in
;; a table of its own at $1012 as well as in its header: read, write, seek, bump, or execute code in a buffer, as
;; formatting does. The board is the 4040's, which runs DOS 2.0 (Dos4040.asm), this code's descendant.
;;
;; DOS 1.2 has no relative files and no P command, no append mode, no blinking self-test of the controller and the RAM,
;; and no start-up message; it writes DOS 1's format, 20 sectors on tracks 18 to 24 where DOS 2.0 has 19. Its command
;; buffer is in the zero page, and its own tables are in the first page of the $1000 chip.
;;
;; THE LAYOUT
;;
;; - $E000: the ROM's tables: the commands', the zones' for NEW, the modes' and the types' (Dos2040.Tables.asm).
;; - $E040: the controller's format routine, 6504 code the DOS copies into buffers for the controller to run
;;   (Dos2040.Format.asm).
;; - $E181: start-up and the idle loop (Dos2040.Startup.asm).
;; - $E2D6: the IEEE-488 bus: ATN, listening and talking (Dos2040.Ieee.asm).
;; - $E47C: the BAM's allocation (Dos2040.Bam.asm).
;; - $E5BD: the error channel (Dos2040.Errors.asm).
;; - $E7E3: channels, buffers, the job queue, and CLOSE (Dos2040.Files.asm).
;; - $EF28: the directory's listing and search, the command parser, and OPEN (Dos2040.Commands.asm).
;; - $F8C8: the disk commands, the block and memory commands, the U commands' table and the vectors
;;   (Dos2040.DiskCommands.asm).
;;
;; The start-up sums each chip's bytes with ADC, each carry added into the next byte (<Startup::SumRom>), and the sum
;; must be 0; it hangs at a bad chip with LEDs that say which. The $E000 chip ends its tables with three spare bytes,
;; <LowRomSpare>, that bring its sum to 0.
;;
;; The board's first ROM socket, UJ1 at $D000, is empty. The DOS looks there for an expansion ROM, whose first byte is
;; <Startup::EXPANSION_ROM_SIGNATURE>: the reset hands it the machine (<ExpansionRomReset>), an error goes to its
;; handler (<ExpansionRomError>), and U6 to U9 and the NMI jump into it (<UserCommandVectors>).
;;
;; THE NAMES
;;
;; The code is arranged in families, scopes spread through the ROM: `Format`, `Startup`, `Idle`, `Ieee`, `Bam`,
;; `Errors`, `Commands`, `Directory`, `Jobs` and `Files`. The RIOTs, the job queue, the buffers, the variables several
;; families use and the ROM's tables are top level. No listing of DOS 1.2 survives, so it has no historical names: where
;; a routine, table or variable does the job of one in DOS 2.0, it has the DOS 2.0 source's name (same job, same name),
;; and the rest are named for what they do here.
;;
;; Assembles byte-identically to 901468-06 and -07. Maintained by hand; Dos2040SourceTests pins it by digest.

.cpu Mos6502

;; The controller's build whose names the format routine uses, as it runs on that controller: the 2040's 901466-01. The
;; controller's equates follow it (Controller.Equates.asm).
MODEL = 2040

.include "Controller.Equates.asm"
.include "Dos2040.Equates.asm"

    .org $E000

.include "Dos2040.Tables.asm"
.include "Dos2040.Format.asm"
.include "Dos2040.Startup.asm"
.include "Dos2040.Ieee.asm"
.include "Dos2040.Bam.asm"
.include "Dos2040.Errors.asm"
.include "Dos2040.Files.asm"
.include "Dos2040.Commands.asm"
.include "Dos2040.DiskCommands.asm"

.assert * = $10000, "The DOS ends at the processor's vectors."
