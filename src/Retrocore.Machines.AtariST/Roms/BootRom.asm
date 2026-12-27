; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM ($FC0000-$FC3FFF)
;;
;; The 16K program (MAME's tos099.bin) of the first 520STs, which had no operating system in ROM: it finds out how much
;; memory there is, shows a picture that asks for the system's disk, and starts that disk's boot sector, which loads
;; TOS.
;;
;; <Start> sets up the hardware and clears the memory, whose size it finds out once and keeps after a reset.
;; <ShowTitle> draws the picture, tries to start from a disk, and then says what to do, and tries again each time the
;; box's OK is clicked or Return is pressed (<LoadBootSector>). A small part of the BIOS is here for the boot sector to
;; use: `Rwabs`, `Getbpb`, `Floprd` and `Ssbrk` (<BiosCalls>, <XbiosCalls>), which only read floppy disks.
;;
;; The rest is for the picture, which is a list of drawing commands (<DrawPicture>) that end up in one routine,
;; <CopyBlock>, and for the mouse, which the keyboard reports (<ReadKeyboard>) and <DrawPointer> shows.
;;
;; The names of the system's variables and calls are Atari's, from *A Hitchhiker's Guide to the BIOS* (HITCHHIKER90).
;; The program itself has no names in any document, so the others are Retrocore's, after what the code does.
;;
;; It assembles byte-identically to the ROM, which StBootRomSourceTests checks.

.cpu M68000

.include "SystemVariables.asm"
.include "Hardware.asm"
.include "BootRom.Equates.asm"
.include "BootRom.Memory.asm"

.org $FC0000

.include "BootRom.Start.asm"
.include "BootRom.Calls.asm"
.include "BootRom.Disks.asm"
.include "BootRom.Floppies.asm"
.include "BootRom.Title.asm"
.include "BootRom.Pictures.asm"
.include "BootRom.Shapes.asm"
.include "BootRom.Drawing.asm"
.include "BootRom.Blocks.asm"
.include "BootRom.Pointer.asm"
.include "BootRom.Keyboard.asm"
.include "BootRom.Colors.asm"

; retrocore: sdk-image=$FC0000, $4000
