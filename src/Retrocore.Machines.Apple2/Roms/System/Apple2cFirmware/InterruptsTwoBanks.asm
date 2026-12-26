; retrocore: style=strict
;; The later IIc ROMs' interrupt handler, $C800-$C91C: it saves the memory state as the first ROM's does, and the ROM
;; bank too, and has the second bank do the work of the mouse, the serial ports and the keyboard. Then the keys, out of
;; their buffer or from the keyboard, and the paddles.

;; <SavedMachineState>'s bit 0: the second ROM bank was in.
STATE_SECOND_BANK = %00000001

;; The first page of ROM: a program at a lower address was not in the ROM.
FIRST_ROM_PAGE = $C1

;; The entries that the first Pascal system, 1.0, calls in an interface card's expansion ROM. The other two are further
;; on.
.scope Pascal10

;; Pascal 1.0's init: <Port1::PascalInitialize>.
;;
;; At $C800.
;; In: X = the port
.proc Initialize
    .assert * = $C800, "Pascal10::Initialize must stay at $C800."
    jmp Port1::PascalInitialize
.endproc

.endscope

;; The IRQ and BRK handler: saves the registers and the memory state on the stack, switches to main memory and ROM, and
;; handles the interrupt or passes it on.
;;
;; The mouse's, the serial ports' and the keyboard's come first (<HandleDeviceInterrupt>); another goes through
;; <UserIrqVector>, whose rti comes back to <EndInterrupt>. A BRK goes to the Monitor. <IrqVector> points here, in the
;; first ROM bank and, by <CopyInterruptVector>, in the language card's RAM; the second bank's points at
;; <InterruptFromSecondBank>.
;; Entry:
;;   ForBank = enters with overflow set for an interrupt that came in the second bank
;; Also: NEWIRQ (IICREF84)
.proc HandleInterrupt
    .assert * = $C803, "HandleInterrupt must stay at $C803."
    clv

    ;; Enters with overflow set for an interrupt that came in the second bank.
    ForBank:
    pha
    phx

    ; The status, above them. Another interrupt can't come to overwrite them.
    tsx
    pla
    pla
    pla
    txs
    phy
    ldx MouseX1
    ldy MouseY1
    cld

    ; The carry is set for a BRK.
    and #BREAK_FLAG
    cmp #BREAK_FLAG

    ; The state, in A. While 80STORE is on, PAGE2 chooses the text page's memory.
    lda Store80State
    and Page2State
    and #$80
    beq CheckBank
    sta Page2Off
    lda #STATE_PAGE2

    ;; The ROM bank.
    CheckBank:
    bvc AuxRead
    ora #STATE_SECOND_BANK

    ;; Also: IRQ2 (IICREF84)
    AuxRead:
    bit AuxReadState
    bpl AuxWrite
    sta AuxReadOff
    ora #STATE_AUX_READ

    ;; Also: IRQ3 (IICREF84)
    AuxWrite:
    bit AuxWriteState
    bpl CheckOurs
    sta AuxWriteOff
    ora #STATE_AUX_WRITE

    ;; An interrupt of the mouse, the serial ports or the keyboard needs no more of the state.
    ;; Also: IRQ4 (IICREF84)
    CheckOurs:
    bcs LanguageCard
    pha
    jsr HandleDeviceInterrupt
    bcc EndInterrupt::RestoreState
    pla
    clc

    ;; Also: IRQ5 (IICREF84), PASSKIP1 (IICREF84)
    LanguageCard:
    bit LanguageCardRamState
    bra TestRam

    ; Pascal 1.0's read, at $C84D.
    .assert * = $C84D, "Pascal 1.0's read must stay at $C84D."
    jmp Port1::PascalRead

    ;; Negative is set for the language card's RAM.
    TestRam:
    bpl ZeroPage
    ora #STATE_BANK1
    bit LanguageCardBank2State
    bpl SwitchRom
    eor #STATE_BANK1 ^ STATE_BANK2

    ;; Also: IRQ6 (IICREF84)
    SwitchRom:
    sta LanguageCardRomWriteBank2

    ;; Also: IRQ7 (IICREF84)
    ZeroPage:
    bit AuxZeroPageState
    bpl PassOn
    tsx
    stx AuxStackPointer
    ldx MainStackPointer
    txs
    sta AuxZeroPageOff
    ora #STATE_AUX_ZERO_PAGE

    ;; The program's handler gets a stack as an interrupt leaves it, with <EndInterrupt> as its return address and a
    ;; status with interrupts off.
    ;; Also: IRQ8 (IICREF84)
    PassOn:
    bcs GoToBreak
    pha
    lda #>EndInterrupt
    pha
    lda #<EndInterrupt
    pha
    lda #INTERRUPTS_OFF
    pha
    jmp (UserIrqVector)
.endproc

;; Puts the memory state and the registers back, and returns from the interrupt.
;;
;; The stack has the state, and under it, or on the auxiliary stack if that was in, Y, X, A, and what the interrupt
;; pushed.
;; Entry:
;;   RestoreState = the same with ROM in place of the language card's RAM as it is
;; Also: IRQDONE (IICREF84)
.proc EndInterrupt
    lda LanguageCardRomWriteBank2

    ;; The same, when the program's handler has not run.
    RestoreState:
    pla
    bpl RestoreSwitches
    sta AuxZeroPageOn
    ldx AuxStackPointer
    txs

    ;; Each bit from the state's bit 6 down has its switch in <InterruptSwitchBytes>, from the last.
    ;; Also: IRQDNE1 (IICREF84)
    RestoreSwitches:
    ldy #STATE_SWITCHES

    ;; Negative is set for a switch to restore; the first time it is clear.
    ;; Also: IRQDNE2 (IICREF84)
    Next:
    bpl Skip
    ldx InterruptSwitchBytes,y

    ; inc reads the switch before it writes it, as the language card's switches need for its RAM to be written.
    inc Keyboard,x

    ;; Also: IRQDNE3 (IICREF84)
    Skip:
    dey
    bmi RestoreRegistersAndBank
    asl a
    bne Next

    ;; The bank goes into the carry: its bit 0 is in bit 6 by now, or A is 0.
    RestoreRegistersAndBank:
    asl a
    asl a
    ply
    plx
    pla
    bcs ToSecondBank
    rti

    ;; Goes back to the second bank.
    ToSecondBank:
    jmp ReturnFromInterrupt
.endproc

;; Passes a BRK on to the Monitor, with the memory state in A and Y, X and A on the stack.
;;
;; A BRK of the second bank at $C100 or above is run again in the first bank, at the same address: what a program meant
;; to call there is the first bank's. The language card's RAM is taken the same way, though nothing changes for it: a
;; BRK in it runs again and again.
;;
;; After a BRK with the auxiliary stack in, Y, X and A are on that one, but the Monitor takes what main's stack has.
;; In: A = the state, negative = set for the auxiliary stack
;; Also: GOBREAK (IICREF84)
.proc GoToBreak
    bmi ToMonitor
    bit #STATE_SECOND_BANK | (STATE_BANK1 & STATE_BANK2)
    beq ToMonitor

    ; The first bank, for EndInterrupt. Then the BRK's return address, past the state, Y, X, A and the status.
    and #<~STATE_SECOND_BANK
    pha
    tsx
    pla
    pla
    pla
    pla
    pla
    pla
    ply
    cpy #FIRST_ROM_PAGE
    bcc PullState

    ; Two less is the BRK's own.
    sbc #2
    bcs Store
    dey

    ;; Puts the address back in its place.
    Store:
    phy
    pha
    txs
    jmp EndInterrupt

    ;; Not in the ROM: the Monitor's, after all.
    PullState:
    txs
    pla

    ;; Goes to the Monitor.
    ToMonitor:
    jmp BreakFromFirmware
.endproc

;; Reads the key from the keyboard, unless the interrupt handler has put it into the buffer since.
;; Out: negative = set for a key, A = the key
;; Keeps: X, Y
;; Entry:
;;   Done = the return, which <ReadKeyIfAny> shares
;; Also: XRKBD1 (IICREF84)
.proc FromKeyboard
    lda Keyboard
    bpl ReadKeyIfAny
    sta KeyboardStrobe

    ;; Also: XNOKEY (IICREF84)
    Done:
    rts
.endproc

;; Reads a key if there is one: out of the buffer when keys are buffered, or else from the keyboard.
;; Out: negative = set for a key, A = the key
;; Keeps: X, Y
;; Also: XRDKBD (IICREF84)
.proc ReadKeyIfAny
    jsr TestKeyboard
    bpl FromKeyboard::Done
    bcc FromKeyboard
    phy
    ldy #Serial::KEY_BUFFER
    jsr Serial::TakeFromBuffer
    ply
    ora #0
    rts
.endproc

;; Tells whether there is a key, in the buffer when keys are buffered, or at the keyboard.
;;
;; The third ROM ($03) moved the buffers' positions, but here takes the one for reading from where it was, which only
;; the buffer's reset sets now: with keys buffered it tells wrongly whether there is one. The fourth corrects it.
;; Out: negative = set for a key, carry = set for one in the buffer
;; Keeps: A, X, Y
;; Also: XBITKBD (IICREF84)
.proc TestKeyboard
    bit Serial::KeyInterruptMode
    bpl Direct

    ; Negative is set here and the carry too, for a buffer that is not empty.
    sec
    php
    pha
    .if ROM_VERSION = 3
    lda $06FF
    .else
    lda Serial::KeyReadPosition
    .endif
    cmp Serial::KeyWritePosition
    beq Empty
    pla
    plp
    rts

    ;; Also: XBKB1 (IICREF84)
    Empty:
    pla
    plp

    ;; Also: XBKB2 (IICREF84)
    Direct:
    bit Keyboard
    clc
    rts
.endproc

.include "PaddleOrMouse.asm"
