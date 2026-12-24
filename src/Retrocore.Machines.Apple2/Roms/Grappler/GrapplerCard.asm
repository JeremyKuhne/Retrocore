; retrocore: style=strict
; Copyright (c) 2025 Jeremy W Kuhne
; SPDX-License-Identifier: MIT
; See LICENSE file in the project root for full license information

;; GRAPPLER+ FIRMWARE
;;
;; The 6502 firmware of the emulator's Grappler+, a parallel printer card for the Apple II, in a 4 KB ROM. It is the
;; SDK's own, not a copy of Orange Micro's: it was written from the Grappler+'s guide (GRAPUG), which gives the
;; commands, the entries, the screen holes and the ports, and what it prints was compared with what the original
;; prints. docs/Apple2.md lists where the two differ. GrapplerFirmwareTests checks it.
;;
;; WHERE IT RUNS
;;
;; The ROM is two banks of 2 KB, both at $C800-$CFFF, the space every card shares. The first 256 bytes of bank 1 are
;; also the card's own page, $Cn00 for slot n, so they hold no address in the page itself. Reading the page selects
;; bank 1, which this is; writing to the port <SelectBank2> selects bank 2, GrapplerBank2.asm, which prints the hi-res
;; and text screens. The two are assembled apart, as the same addresses are other code in each.
;;
;; THE CALLS
;;
;;   $Cn00 - `PR#n` comes here with the first character, and <ColdEntry> sets the card up.
;;   $Cn02 - <WarmEntry>, where the output hook points from then on.
;;   $Cn0D-$Cn10 - where Pascal 1.1's four routines start in the page: initialize, read, write and status.
;;   $C800, $C84D, $C9AA - what Pascal 1.0 and CP/M call to initialize, read (<PascalReadOld>) and write
;;       (<PascalWriteOld>). $C800 is <ColdEntry> again, which tells the two apart by the page it runs in.
;;   $CF00, $CF03 - where a user's routine returns: <UserReturns>.
;;
;; Inside, X holds $Cn, to reach the slot's screen holes, and Y holds $n0, to reach the card's ports.
;;
;; THE COMMANDS
;;
;; A command is Control-I (Control-Y for Pascal and CP/M), a number if it takes one, and a letter:
;;
;;   nN  line length, and stop showing the output   I  show the output on the screen
;;   nL  left margin                                nR right margin, past which a space ends the line
;;   nP  lines to a page, then six blank ones       V  print this firmware's name
;;   A K add a line feed to each return, or not     B C pass the bell on, or not
;;   H X pass bit 7 on, or not                      T  pass everything on from now on
;;   S   print the text screen; 2S pages 1 and 2 side by side; 8S the 80-column screen
;;   U   send each character to the user's routine at $0300; 1U to the one at $D000 in the language card
;;   e   stop printing, and go on with the 80-column screen
;;   G   print the hi-res screen, with any of the options 2 S e D E I R M L *n, up to a return
;;   a control character: use it in Control-I's place
;;
;; NAMES
;;
;; The names are the SDK's own.

.cpu Mos6502

.include "../System/IIeEquates.asm"
.include "../System/MonitorEntries.asm"
.include "GrapplerEquates.asm"

.org $C800

.include "GrapplerPage.asm"

.assert * <= $C900, "The card's page is 256 bytes."
    .res $C900 - *, $FF

.include "GrapplerOutput.asm"
.include "GrapplerCommands.asm"

.assert * <= $CFF0, "Bank 1 ends where it hands over to bank 2."
    .res $CFF0 - *, $FF

;; Prints a picture: the instruction after the write is already bank 2's, its `PrintPictureEntry`. It returns through
;; the card's page, which selects bank 1 again.
;; In: X = $Cn, Y = $n0
;; Keeps: X, Y
.proc PrintPicture
    sta SelectBank2,y
.endproc

    .res $D000 - *, $FF
