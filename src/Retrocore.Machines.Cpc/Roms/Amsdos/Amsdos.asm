; retrocore: style=strict

;; The ROM of the Amstrad CPC's disk drives, version 0.5: AMSDOS, the BIOS of CP/M 2.2, and in its second half routines
;; of Dr. LOGO. The 664 and the 6128 have it inside, and a 464 gets it with the DDI-1 disk drive.
;;
;; The source builds the ROM exactly as it was made. The names and comments are ours, from reading the code. `Also:` has
;; the names that Amstrad's firmware manual for the drive gives (SOFT158A).
;;
;; It is a background ROM: the firmware lets it take its memory at the start, and its commands begin with a bar, such as
;; |DIR. AMSDOS takes over the firmware's entries for tapes, so that programs for tapes work with disks as well. The
;; same code also runs under CP/M, where this ROM stays on over the screen's memory and only the lower ROM is off.

.cpu Z80
.org $C000

.include <ascii.inc>
.include "Constants.asm"
.include "FirmwareCalls.asm"
.include "WorkArea.asm"
.include "Header.asm"
.include "Bios.asm"
.include "Console.asm"
.include "Disk.asm"
.include "Messages.asm"
.include "Tapes.asm"
.include "Files.asm"
.include "Records.asm"
.include "Directory.asm"
.include "Names.asm"
.include "LogoJumps.asm"
.include "Turtle.asm"
.include "LogoDevices.asm"
.include "CStrings.asm"
.include "Doubles.asm"
.include "CRuntime.asm"
.include "DoubleFunctions.asm"
.include "CSystem.asm"
