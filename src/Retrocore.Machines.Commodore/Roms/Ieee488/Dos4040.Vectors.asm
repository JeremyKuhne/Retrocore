; retrocore: style=strict
; COMMODORE 4040 DOS: THE NMI, THE PATCH SPACE AND THE VECTORS ($FFE1-$FFFF; $FFE6-$FFFF IN REVISION 2)
;
; The ROM's end: the NMI's entry, the space left for patches, the $F000 chip's checksum byte, and the user commands'
; table, whose last three words are the 6502's own vectors.

; Start-up's last piece: the NMI.
.scope Startup continued

;; The processor's NMI, which jumps through <NmiVector>: to the set-up without the self-test
;; (<Startup::Reset::Initialize>) unless a program has pointed it elsewhere. The commands UI and U9 reach it through
;; <UserCommandVectors>, the vector it is in. Never returns.
;; Also: NMI (D4040)
.proc Reinitialize
    jmp (NmiVector)
.endproc

.endscope

;; The space left for patches between the code's end and the checksum at $FFE9: none in revision 2, whose code is five
;; bytes longer, and five in revision 1, which hold the text "CBM80".
;; Also: PATCH (D4040)
PatchArea:
    .if REVISION = 1
    .byte "CBM80"
    .endif
    .assert * = $FFE9, "The code and the patch space end at the high ROM's checksum, $FFE9."

;; The $F000 chip's checksum byte, chosen so that the start-up's sum of the chip's bytes (<Startup::Reset::TestRom>)
;; comes to the chip's first page, $F0. Each revision's chip has its own.
;; Also: FCHKSM (D4040)
HighRomChecksum:
    .if REVISION = 1
    .byte $AE
    .else
    .byte $11
    .endif

;; The U commands' table, which <Commands::UserVectorsPointer> points to (a program can point it at its own): U1 to U9,
;; then U:, U; and on, each the word at the byte offset twice the digit less one (the digit is the character's low four
;; bits, so UA is U1 and UI is U9). U1 and U2 read and write a block, U3 to U8 jump into buffer 2, and the last three
;; words, read as U9 (UI), U: (UJ) and U; (UK), are the 6502's NMI, reset and IRQ vectors: UI reinitializes, UJ resets
;; the drive as at power-on, and UK runs the ATN interrupt.
;; Also: UBLOCK (D4040)
UserCommandVectors:
    .word Commands::UserRead
    .word Commands::UserWrite

    ; U3 to U8: three bytes apart in buffer 2, room for a JMP each.
    .word Buffers + $200
    .word Buffers + $200 + 3
    .word Buffers + $200 + 6
    .word Buffers + $200 + 9
    .word Buffers + $200 + 12
    .word Buffers + $200 + 15

    ; The 6502's vectors: NMI, RESET and IRQ, which ATN's interrupt is.
    .assert * = $FFFA, "The processor's vectors end the user commands' table."
    .word Startup::Reinitialize
    .word Startup::Reset
    .word Ieee::AtnInterrupt
