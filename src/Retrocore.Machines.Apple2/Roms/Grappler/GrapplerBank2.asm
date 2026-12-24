; retrocore: style=strict
; Copyright (c) 2025 Jeremy W Kuhne
; SPDX-License-Identifier: MIT
; See LICENSE file in the project root for full license information

;; GRAPPLER+ FIRMWARE, BANK 2
;;
;; What prints the hi-res and text screens: the second 2 KB of the ROM that GrapplerCard.asm describes. It runs at the
;; same addresses as bank 1, and comes in when `PrintPicture` there writes to the port <SelectBank2>.

.cpu Mos6502

.include "../System/IIeEquates.asm"
.include "../System/MonitorEntries.asm"
.include "GrapplerEquates.asm"

.org $C800

.include "GrapplerPictures.asm"
.include "GrapplerPrinters.asm"

.assert * <= $CFF3, "Bank 2 must leave room for its entry."
    .res $CFF3 - *, $FF

;; Where <PrintPicture> goes on after it selects this bank.
.proc PrintPictureEntry
    .assert * = $CFF3, "The entry follows the instruction that selects the bank."
    jmp PrintAny
.endproc

    .res $D000 - *, $FF
