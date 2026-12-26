; retrocore: style=strict
;; The IIc Plus's accelerator, $FCA8-$FE95: the Monitor's wait, which stays at the speed of 1 MHz, and the calls.

.scope Accelerator continued

    ; Unused, as the other bank has its own code here.
    .res $FCAF - *, $EA

;; Waits for the first bank's `DelayAtNormalSpeed`: the write to <RomBankToggle> before this address runs there, in
;; `Delay::RomBank`.
;; In: A = the time
;; Out: A = 0, carry = set
;; Keeps: X, Y
.proc WaitForFirstBank
    ; At $FCAF.
    jsr Wait
    jmp ReturnToOtherBank
.endproc

;; Waits as the Monitor's `Wait` does at 1 MHz, about (26 + 27A + 5A^2) / 2 microseconds: each turn reads a switch of
;; port 1, which keeps the accelerator slow.
;; In: A = the time
;; Out: A = 0, carry = set
;; Keeps: X, Y
.proc Wait
    phy
    ldy #<PORT1_SWITCH
    phx
    sec
    tax

    ;; The next turn: X counts them.
    NextTurn:
    lda Keyboard,y
    txa

    ;; Counts from X to 0.
    Count:
    sbc #1
    bne Count
    dex
    bne NextTurn
    plx
    ply
    rts
.endproc

    ; Unused.
    .res $FD00 - *

;; Performs a call to the accelerator, for the first bank's `CallAccelerator`. The program pushes the command last,
;; after the high byte and the low byte of an address for commands 5 and 6. This takes them off the stack, where they
;; are above the return address.
;;
;; The program's page zero comes back except for its first byte, which is 0 then.
;; Out: A = the error or 0, carry = set for an error
;; Keeps: X, Y
;; Also: Accelerator_Entry (IICTRM89)
.proc Perform
    php
    sei
    phy
    phx
    bit Mig::FirstPage
    bit Mig::NextPage
    bit Mig::NextPage
    ldx #ZERO_PAGE_SIZE - 1

    ;; The next byte of page zero, last first.
    SaveNext:
    lda CallCount,x
    sta Mig::AcceleratorZeroPage,x
    stz CallCount,x
    dex
    bpl SaveNext
    tsx
    txa
    tay
    iny

    ; Under the program's X, Y, status and return address is the command.
    lda Stack + 6,x
    sta CallCommand
    cmp #COMMAND_READ
    stx SavedStack
    bcc MoveStack
    lda Stack + 7,x
    sta CallWord
    lda Stack + 8,x
    sta CallWord + 1
    iny
    iny
    inx
    inx

    ;; The five bytes move up, over the call's one or three.
    MoveStack:
    inx
    txs
    ldx SavedStack
    lda #5
    sta CallCount

    ;; The next of them, the lowest address last.
    MoveNext:
    lda Stack + 5,x
    sta Stack + 5,y
    dex
    dey
    dec CallCount
    bne MoveNext
    lda CallCommand
    cmp #COMMAND_COUNT
    bcc Right
    lda #ERROR_BAD_COMMAND
    sta CallError
    bra Finish

    ;; The command is right.
    Right:
    asl a
    tax
    jsr CallRoutine

    ;; Puts page zero back.
    Finish:
    lda CallError
    pha
    ldx #ZERO_PAGE_SIZE - 1

    ;; The next byte, last first. The first is left out.
    RestoreNext:
    lda Mig::AcceleratorZeroPage,x
    sta CallCount,x
    dex
    bne RestoreNext
    pla
    plx
    ply
    plp
    clc
    cmp #0
    beq Return
    sec

    ;; The carry is set for an error.
    Return:
    jmp ReturnToOtherBank
.endproc

;; Goes to the command's routine.
;; In: X = twice the command
.proc CallRoutine
    jmp (Routines,x)
.endproc

;; Command 0, which the first bank calls at a reset: sets the accelerator as the last call left it, or, when that is not
;; known, to its usual state. It is on afterwards, unless Escape was the last key.
.proc Start
    ldx #3

    ;; Waits half a second for the keyboard, in three parts.
    WaitKeyboard:
    lda #$FF
    jsr Wait
    dex
    bne WaitKeyboard
    lda Keyboard
    sta Mig::ResetKey
    lda Mig::AcceleratorKnown
    cmp #KNOWN_1
    bne SetUsual
    lda Mig::AcceleratorKnown + 1
    cmp #KNOWN_2
    beq SetLast

    ;; The usual state. Escape turns the accelerator off then whether it has just been typed or not.
    SetUsual:
    lda Mig::ResetKey
    ora #$80
    sta Mig::ResetKey
    ldx #DEFAULT_REGISTERS

    ;; The next register, last first.
    NextRegister:
    lda DefaultRegisters - 1,x
    sta Mig::AcceleratorRegisters,x
    sta SlowParts,x
    dex
    bne NextRegister
    ldx DefaultWord
    ldy DefaultWord + 1
    bra SetAll

    ;; The state from the last call.
    SetLast:
    ldx Mig::AcceleratorWord
    ldy Mig::AcceleratorWord + 1

    ;; X is the parts that are slow.
    SetAll:
    jsr UnlockRegisters
    jsr TurnOn
    jsr SetRegisters
    jsr LockRegisters
    lda #KNOWN_1
    sta Mig::AcceleratorKnown
    lda #KNOWN_2
    sta Mig::AcceleratorKnown + 1
    lda Mig::ResetKey
    cmp #KEY_ESCAPE
    bne IsOn
    jsr UnlockRegisters
    jsr TurnOff
    jsr LockRegisters
    jmp ShowNormal

    ;; The accelerator is on.
    IsOn:
    lda #WORD_IS_OFF
    trb Mig::AcceleratorWord + 1
    sta KeyboardStrobe
    rts
.endproc

;; Command 1: turns the accelerator on.
.proc TurnOn
    lda #WORD_IS_OFF
    sta Enable
    trb Mig::AcceleratorWord + 1
    rts
.endproc

;; Command 2: turns the accelerator off.
.proc TurnOff
    lda #WORD_IS_OFF
    sta Lock
    tsb Mig::AcceleratorWord + 1
    rts
.endproc

;; Command 3: locks the accelerator's registers.
.proc LockRegisters
    lda #LOCK_VALUE
    sta Lock
    lda #WORD_IS_LOCKED
    tsb Mig::AcceleratorWord + 1
    rts
.endproc

;; Command 4: unlocks the accelerator's registers.
.proc UnlockRegisters
    lda #UNLOCK_VALUE
    sta Lock
    sta Lock
    sta Lock
    sta Lock
    lda #WORD_IS_LOCKED
    trb Mig::AcceleratorWord + 1
    rts
.endproc

;; Command 5: gives the control word.
;; In: CallWord = the address for it
.proc GiveWord
    phy
    jsr UnlockRegisters
    ldy #0
    lda Mig::AcceleratorWord
    sta (CallWord),y
    iny
    lda Mig::AcceleratorWord + 1
    sta (CallWord),y
    jsr LockRegisters
    ply
    rts
.endproc

;; Command 6: sets the parts that are slow, and turns the accelerator on.
;;
;; The manual has it take the address of the control word (IICTRM89, appendix H), but this takes the address itself for
;; the word. Its high byte does nothing.
;; In: CallWord = the word
.proc TakeWord
    lda CallWord
    sta Mig::AcceleratorWord
    tax
    ldy CallWord + 1

    ; Meant for the word's high byte. <Accelerator::SetRegisters> puts both right.
    sty Mig::AcceleratorWord
    phx
    phy
    jsr UnlockRegisters
    jsr TurnOn
    ply
    plx
    jsr SetRegisters
    jsr LockRegisters

    ; Clears whichever bits the stack pointer has.
    lda SavedStack
    trb Mig::AcceleratorWord + 1
    rts
.endproc

;; Sets the accelerator's four registers.
;; In: X = the parts that are slow
;; Out: Mig::AcceleratorWord = X, and 0 in its high byte
;; Keeps: A, X, Y, carry
.proc SetRegisters
    php
    phy
    phx
    pha
    stx Mig::AcceleratorRegisters
    stx SlowParts
    stx Mig::AcceleratorWord
    stz Mig::AcceleratorWord + 1
    lda #$40
    sta Register5F
    lda #$40
    sta Register5E
    sta Register5F
    stz Register5D
    stz Register5E
    pla
    plx
    ply
    plp
    rts
.endproc

;; The commands' routines.
Routines:
    .word Start, TurnOn, TurnOff, LockRegisters, UnlockRegisters, GiveWord, TakeWord

;; How many commands there are.
COMMAND_COUNT = (* - Routines) / 2

;; The usual control word. Only its low byte counts, the parts that are slow: the speaker, and ports 1, 2, 5 and 6.
DefaultWord:
    .word $5167

;; The first of the registers that <Accelerator::Start> sets before <Accelerator::SetRegisters>. Not used.
DefaultRegister0:
    .byte $67

;; The usual values of the registers after <Accelerator::SlowParts>.
DefaultRegisters:
    .byte $00, $C0, $00

;; How many bytes <Accelerator::DefaultRegisters> has.
DEFAULT_REGISTERS = * - DefaultRegisters

    ; Unused.
    .byte $80, $03, $40, $03, $20, $02

.endscope
