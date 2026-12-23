; retrocore: style=strict
;; TOS 1.04 ($FC0000-$FEFFFF)
;;
;; The operating system of the ST, the Mega ST and the STacy, from 1989, in 192 KB of ROM. The source has its first two
;; parts so far, up to $FCA292: the BIOS with the XBIOS, and GEMDOS. The VDI, the AES and the Desktop come after them.
;;
;; <Restart> sets up the hardware and finds out how much memory there is, unless it is a reset that has left all that as
;; it was. Then <SetUpSystem> prepares the system's variables, the ports and the drives, runs what a cartridge or a boot
;; sector has, and starts the programs of the AUTO folder, and at last the AES with the Desktop.
;;
;; Programs call the system with traps, whose arguments are on the stack, the call's number first:
;;
;; - `trap #13`, the BIOS (<BiosTrap>): characters and sectors, for drives and ports of any kind. Its routines for them
;;   go through the variables <xconstat> to <xconout> and <hdv_bpb> to <hdv_mediach>, which a driver can change.
;; - `trap #14`, the XBIOS (<XbiosTrap>): what is particular to this hardware.
;; - `trap #1`, GEMDOS (<GemdosTrap>): files, directories, memory and programs. Below it, it uses the BIOS, and
;;   of the XBIOS only `Settime`.
;; - `trap #2`, GEM: the VDI and the AES.
;;
;; The BIOS is in part assembly, which keeps 0 in A5 to reach the system's variables with short operands, and in part
;; compiled C, as is nearly all of GEMDOS. The C's routines have their arguments on the stack, the last one often in
;; room that the caller keeps free there, so that a call pushes one less. The answer is in D0, and the registers from
;; D3 and A3 on are kept.
;;
;; The names of the system's variables and of the calls are Atari's, from *A Hitchhiker's Guide to the BIOS*
;; (HITCHHIKER90) and the *GEMDOS Reference Manual* (GEMDOS90). No published listing of TOS was read, so the others are
;; Retrocore's, after what the code does.
;;
;; It assembles byte-identically to the ROM's first part, which StTosSourceTests checks.

.cpu M68000

.include "SystemVariables.asm"
.include "Hardware.asm"
.include "Tos.Equates.asm"
.include "Tos.Types.asm"
.include "Tos.Memory.asm"
.include "Tos.Later.asm"

.org $FC0000

; The BIOS and the XBIOS.
.include "Tos.Start.asm"
.include "Tos.Calls.asm"
.include "Tos.Floppies.asm"
.include "Tos.Disks.asm"
.include "Tos.Clock.asm"
.include "Tos.Printing.asm"
.include "Tos.Ports.asm"
.include "Tos.Keys.asm"

; GEMDOS.
.include "Tos.Console.asm"
.include "Tos.Clusters.asm"
.include "Tos.Directories.asm"
.include "Tos.Files.asm"
.include "Tos.Names.asm"
.include "Tos.Programs.asm"
.include "Tos.Blocks.asm"
.include "Tos.Gemdos.asm"
