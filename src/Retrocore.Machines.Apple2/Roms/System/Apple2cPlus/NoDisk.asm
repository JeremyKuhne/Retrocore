; retrocore: style=strict
;; What the IIc Plus does when no disk starts, $FC00-$FC3B, and the word that says that the accelerator is off.

.scope SmartPort continued

;; Has the first bank show that there is no disk to start from: this puts the text in memory and the cursor on the last
;; line, and "returns" to the resets of the hooks and to the first bank's `SmartPort::ShowText`, with an X of 0 pushed.
.proc ShowNoDisk
    ldy #BOOT_CODE_SIZE - 1

    ;; The next byte.
    NextByte:
    lda BootCode,y
    sta BOOT_AREA,y
    dey
    bpl NextByte
    lda #SCREEN_LINES - 1
    sta CV
    ldx #0
    phx
    lda #>(SHOW_TEXT - 1)
    pha
    lda #<(SHOW_TEXT - 1)
    pha
    lda #>(SetKeyboard - 1)
    pha
    lda #<(SetKeyboard - 1)
    pha
    lda #>(SetScreen - 1)
    pha
    lda #<(SetScreen - 1)
    pha
    jmp ReturnToOtherBank
.endproc

;; The lines of the screen.
SCREEN_LINES = 24

;; The first bank's `SmartPort::ShowText`.
SHOW_TEXT = $C556

.endscope

.scope Accelerator continued

;; Shows on the screen's second line that the accelerator is off.
.proc ShowNormal
    ldy #NORMAL_SIZE

    ;; The next character, last first.
    NextCharacter:
    lda NormalText - 1,y
    sta NORMAL_PLACE - 1,y
    dey
    bne NextCharacter
    bit KeyboardStrobe
    rts
.endproc

;; The text for <Accelerator::ShowNormal>.
NormalText:
    .byte "Normal"

;; The characters of <Accelerator::NormalText>.
NORMAL_SIZE = * - NormalText

;; Where it goes: the middle of the screen's second line.
NORMAL_PLACE = TextPage1 + $80 + 18

.endscope
