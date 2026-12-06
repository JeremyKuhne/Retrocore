; retrocore: style=strict
;; COMMODORE 4040 DOS 2.0: ROMS 901468-11, -12 AND -13 OR 901468-14, -15 AND -16
;;
;; The disk drive's DOS, 12 KB at $D000-$FFFF in three 4 KB chips. The 4040 is a dual drive on the PET's IEEE-488 bus,
;; drives 0 and 1 in one unit, and a computer of its own with two processors that share four 1 KB RAM chips ($1000,
;; $2000, $3000 and $4000 here). The DOS processor, a 6502, runs this ROM: the bus, through two 6532 RIOTs whose RAM is
;; its zero page and stack (data lines at $0200; handshakes, device number and LEDs at $0280), the command channel and
;; its commands, the directory, the block availability maps, the files and channels and the error channel. The
;; controller, a 6504 with its own ROM (Controller4040.asm), runs the two mechanisms. The DOS asks it for the disk's
;; work through the job queue at $1003: read, write, verify, seek, bump, or jump to or execute code in a buffer, as
;; formatting does. The 2040 is the same board with DOS 1.2 and its own controller ROM.
;;
;; THE LAYOUT (revision 1's addresses; revision 2's code moves by a byte or more from $D49F, in
;; <Startup::BumpBothDrives> just before the idle loop, on: the idle loop is at $D4A7 in revision 1, $D4A6 in revision
;; 2)
;;
;; - $D000: the controller's format routine, 6504 code the DOS copies into buffers 0 to 2 (Dos4040.Format.asm).
;; - $D2A0: the ROM's tables, the controller's stop routine, start-up and the idle loop (Dos4040.Startup.asm).
;; - $D50B: the IEEE-488 bus: ATN, listening and talking (Dos4040.Ieee.asm).
;; - $D6B0: the BAM's allocation (Dos4040.Bam.asm).
;; - $D7EB: the error channel (Dos4040.Errors.asm).
;; - $DA1C: the command channel and the commands, the directory listing and search (Dos4040.Commands.asm).
;; - $EAB3: channels, buffers, the job queue and OPEN and CLOSE (Dos4040.Files.asm).
;; - $FAB9: the side sectors and the relative files (Dos4040.Relative.asm).
;; - $FFE1: the NMI, the patch space, the checksum and the vectors (Dos4040.Vectors.asm).
;;
;; Each chip ends its bytes' sum (with each carry added back in) at its first page, which the start-up checks, by a
;; checksum byte of its own: <LowRomChecksum> at $D2A0, <MiddleRomChecksum> in the commands and <HighRomChecksum> at
;; $FFE9.
;;
;; THE NAMES
;;
;; The code is arranged in families, scopes spread through the ROM: `Format`, `Startup`, `Idle`, `Ieee`, `Bam`,
;; `Errors`, `Commands`, `Directory`, `Jobs`, `Files` and `Relative`. The RIOTs, the job queue, the buffers, the
;; variables several families use and the ROM's tables are top level. The names come from Commodore's listing of
;; revision 1 ("DOS 2.1", D4040), kept in each definition's `Also:`, by way of the 1541's DOS 2.6, which descends from
;; this one: where the 1541's code has the same name, it has the 1541 source's new name.
;;
;; THE REVISIONS
;;
;; Revision 2 changed little: it waits for a buffer's last job to end before handing the buffer out
;; (`Files::GetBuffer`), writes the BAM when it creates a relative file, returns the listing's byte across a buffer
;; refill (`Directory::NextListingByte`, where revision 1 returns what the refill leaves in A), sets Y to the channel
;; before B-W's next byte, clears the record size when C copies a disk's files (`Commands::SetUpCopyAll`), takes a
;; command's text up to 59 bytes, so that a command longer than its 58 is a 32 SYNTAX ERROR, where revision 1 cuts it at
;; 41 characters, and swaps a relative file's buffers before reading the block it wants (`Relative::LoadBlocks`). It
;; saves bytes by calling `Bam::SetPointer` and `Directory::ToggleDrive` where
;; revision 1 repeats their code, and by counting in X in <Startup::BumpBothDrives>. The checksum bytes differ, and
;; revision 1's spare five bytes before $FFE9 hold "CBM80" (<PatchArea>).
;;
;; Assembles byte-identically to 901468-11, -12 and -13 (<REVISION> 1) or -14, -15 and -16 (<REVISION> 2). Maintained
;; by hand; Dos4040SourceTests pins each build by digest.

.cpu Mos6502

.ifndef REVISION
;; DOS 2.0's revision: 1 for 901468-11 to -13, the chips of Commodore's listing, or 2 for 901468-14 to -16, the 4040's
;; later chips and MAME's `c4040` set. The `.if REVISION` blocks are the differences (the root's comment lists them).
REVISION = 2
.endif

.assert REVISION = 1 || REVISION = 2, "REVISION is 1 or 2."

.include "Controller4040.Equates.asm"
.include "Dos4040.Equates.asm"

    .org $D000

.include "Dos4040.Format.asm"
.include "Dos4040.Startup.asm"
.include "Dos4040.Ieee.asm"
.include "Dos4040.Bam.asm"
.include "Dos4040.Errors.asm"
.include "Dos4040.Commands.asm"
.include "Dos4040.Files.asm"
.include "Dos4040.Relative.asm"
.include "Dos4040.Vectors.asm"

.assert * = $10000, "The DOS ends at the processor's vectors."
