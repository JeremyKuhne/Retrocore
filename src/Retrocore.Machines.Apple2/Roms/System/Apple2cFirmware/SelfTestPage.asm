; retrocore: style=strict
;; The first IIc ROM's $C740-$C7FF: the memory exercise that stands for a self-test, the mouse for `BASIC`, the paddles,
;; and the decoding of the names.

;; The memory and switch exercise that a reset with both Apple keys held starts, and never ends.
;;
;; It is no diagnosis, as it checks nothing: it writes a changing value to every address of the 64K that the switches
;; give, and after each page writes the switches again, since the pages at $C000 change them. It never turns on
;; writes to the language card's RAM, which takes two reads of its switches. After each round it goes on with the next
;; of 256 settings of the switches.
.scope MemoryExercise

;; The pointer to the byte it writes, in the page zero that the settings give.
Pointer = SlotPointer

;; The switches it sets.
SWITCH_COUNT = 9

;; The low bytes of the switches at $C000 for a 0 bit of the setting, the last first: the drive motor off, whatever the
;; setting; the language card's RAM, bank 1, for reading; writes and reads from main memory; 80STORE off; full
;; graphics; and main page zero.
;; Also: TBL1 (IICREF84)
MainSwitches:
    .byte <AuxZeroPageOff, <TextOff, <MixedOff, <Store80Off, <AuxReadOff, <AuxWriteOff
    .byte <LanguageCardBank1ReadWrite, <LanguageCardBank1ReadWrite, <(MotorOff + DiskBoot::DISK_SLOT)
.assert * - MainSwitches = SWITCH_COUNT, "A byte for each switch."

;; As <MemoryExercise::MainSwitches>, for a 1 bit: bank 2, auxiliary memory for writes and reads, and its page zero. The
;; others are the same for both.
;; Also: TBL2 (IICREF84)
AuxiliarySwitches:
    .byte <AuxZeroPageOn, <TextOff, <MixedOff, <Store80Off, <AuxReadOn, <AuxWriteOn
    .byte <LanguageCardBank2ReadWrite, <LanguageCardBank2ReadWrite, <(MotorOff + DiskBoot::DISK_SLOT)
.assert * - AuxiliarySwitches = SWITCH_COUNT, "A byte for each switch."

;; Starts a round at address 2, and writes the rest of memory, a page at a time. The first round with each page zero
;; starts in the page that the pointer's high byte there happens to give.
;; In: A = the value to write, X = a switch to write after each byte, Y = the setting
;; Also: XLOOP1 (IICREF84)
.proc Round
    stz Pointer
    inc Pointer
    inc Pointer

    ;; Writes each byte of the page, and after it the switch that puts page zero back.
    ;; Also: XPAGE (IICREF84)
    Next:
    sta (Pointer)
    sta Keyboard,x
    ror a
    inc Pointer
    bne Next
    clc
    ; Falls into SetSwitches.
.endproc

;; Writes each switch by the setting's bits, then goes on with the next page, or with a round.
;;
;; The carry goes round with the setting, so that both are as before after the nine switches.
;; In: Y = the setting, carry = set to start a round
;; Also: XMODE (IICREF84)
.proc SetSwitches
    tya
    ldy #SWITCH_COUNT - 1

    ;; Also: XRSET (IICREF84)
    Next:
    ldx MainSwitches,y
    bcc Write
    ldx AuxiliarySwitches,y

    ;; Also: XRST1 (IICREF84)
    Write:
    sta Keyboard,x
    rol a
    dey
    bpl Next
    tay
    bcs Round
    inc Pointer + 1
    bne Round::Next
    ; Falls into SelfTest.
.endproc

.endscope

;; Starts <MemoryExercise>, and starts each of its rounds with the next setting: a reset with both Apple keys held
;; comes here.
;; Also: BANGER (IICREF84)
.proc SelfTest
    .assert * = $C77C, "SelfTest must stay at $C77C."
    sec
    iny
    bra MemoryExercise::SetSwitches
.endproc

;; The mouse for `BASIC`: `PR#4` and printing a character with the code 0 or 1 turns it off or on, and `IN#4` gives
;; INPUT its position and button.
;;
;; The first read after `IN#4` comes as a character to print. The routine knows it by the hook, whose low byte, 0, it
;; then passes to <ReadMouseLine> as the column.
;; In: carry = set to read, clear to print, A = the character to print or the one under the cursor, Y = <CursorColumn>
;;   to read
;; Out: A = a Return, X = its place in <InputBuffer>, when it reads
;; Keeps: Y
;; Also: XMBASIC (IICREF84)
.proc MouseBasic
    phy
    bcs ReadMouseLine

    ; IN#4 makes its first call at $C400, where the hook then still points.
    ldy #>Mouse::FirstEntry
    cpy InputHookHigh
    bne Print
    ldy InputHook
    beq ReadMouseLine

    ;; Prints: Control-@ turns the mouse off and Control-A on, and other characters do nothing.
    ;; Also: XMBOUT (IICREF84)
    Print:
    phx
    pha
    and #ASCII_BITS
    cmp #Mouse::MODE_ON + 1
    bcs Done
    jsr Mouse::SetMouse
    jsr Mouse::HomeMouse

    ;; Also: MBBAD (IICREF84)
    Done:
    pla
    plx
    ply
    rts
.endproc

;; Puts the line "+xxxxx,+yyyyy,+bb" and a Return into <InputBuffer>: the position, and the button as 1 when it is down
;; as before, 2 newly down, 3 newly up and 4 up as before, which is negative when a key is waiting.
;;
;; It puts the character back that the cursor covered, and points the input hook at <Mouse::InputEntry>.
;; In: A = the character under the cursor, Y = <CursorColumn>, and Y pushed
;; Out: A = a Return, X = its place in <InputBuffer>, Y = as it was pushed
;; Also: BASICIN (IICREF84)
.proc ReadMouseLine
    sta (TextBase),y
    lda #<Mouse::InputEntry
    sta InputHook

    ; The key, in the carry, and the interrupts, which wait while the position is read.
    lda Keyboard
    asl a
    php
    sei
    jsr Mouse::ReadMouse
    ldy #SECOND_SIGN - 2
    ldx Mouse::PositionXHigh
    lda Mouse::PositionX
    jsr WriteSignedNumber
    ldy #THIRD_SIGN - 2
    ldx Mouse::PositionYHigh
    lda Mouse::PositionY
    jsr WriteSignedNumber

    ; Bits 7 and 6 become bits 1 and 0, and those a number from 1, for 3, to 4, for 0. X is still 0.
    lda Mouse::MouseStatus
    rol a
    rol a
    rol a
    and #BUTTON_STATES - 1
    eor #BUTTON_STATES - 1
    inc a
    plp
    ldy #LINE_END - 1
    jsr WriteNumber
    ply
    ldx #LINE_END
    lda #KEY_RETURN
    ; Falls into PutInInputBuffer.

    ;; The states of the button, now and before.
    BUTTON_STATES = 4

    ;; The Return's place in <InputBuffer>, in place of the last number's comma.
    LINE_END = 17
.endproc

;; Stores A in <InputBuffer> at X.
;; In: A = the character, X = its place
;; Keeps: A, X, Y
;; Also: PUTINBUF (IICREF84)
.proc PutInInputBuffer
    sta InputBuffer,x
    rts
.endproc

;; Starts the paddles' timers for <ReadPaddle::Timed>, or with the mouse on returns its position in their place.
;;
;; The mouse stands for the paddles in the mode that is only <Mouse::MODE_ON>, without interrupts for a program.
;; In: X = the paddle, 0 or 1 for the mouse's X or Y
;; Out: Y = the position, at most 255
;; Also: MPADDLE (IICREF84)
.proc StartPaddleOrReadMouse
    lda Mouse::Mode
    cmp #Mouse::MODE_ON
    beq ReadMouse
    lda PaddleTrigger
    jmp ReadPaddle::Timed

    ;; A is 1: the carry, set for paddle 1, goes into bit 7, and the 1 out.
    ;; Also: PDON (IICREF84)
    ReadMouse:
    cpx #1
    ror a
    tay
    lda Mouse::PositionXHigh,y
    beq LowByte
    lda #$FF

    ;; Also: PDOK (IICREF84)
    LowByte:
    ora Mouse::PositionX,y
    tay
    rts
.endproc

.scope Names continued

;; Decodes a character of <NameCodes> into <InputBuffer>.
;; In: A = the character before it, X = its place
;; Out: A = the character, negative = set for the last
;; Also: ZZNM1 (IICREF84)
.proc DecodeCharacter
    eor NameCodes,x
    bra PutInInputBuffer
.endproc

.endscope
