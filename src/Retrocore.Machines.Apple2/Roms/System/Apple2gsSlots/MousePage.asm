; retrocore: style=strict
;; Slot 4's ROM page ($C400-$C4FF): the entries of the mouse firmware, whose work is in <Apple2gsFunctions:MouseCall>.
;;
;; A program finds a call's routine from the byte at $C412 to $C419, its offset in the page, and calls it in emulation
;; mode. It need not have X and Y as Apple's mouse card wants them.
.scope MouseSlot

;; `PR#4`'s and `IN#4`'s entry.
;;
;; At $C400.
;; In: A = the character to print, or the one under the cursor
;; Out: A, X = as <Apple2gsFunctions:MouseBasic> has them
;; Keeps: Y
.proc InitializeEntry
    .assert * = $C400, "InitializeEntry must stay at $C400."
    bra OutputEntry
.endproc

    ; Letters that nothing in the ROM reads.
    .byte "FAB"

;; BASIC's input entry. Its sec, and <OutputEntry>'s clc, tell programs that the page has Pascal's entries.
;;
;; At $C405.
;; In: A = the character under the cursor
;; Out: A = <KEY_RETURN>, X = the line's length
;; Keeps: Y
.proc InputEntry
    .assert * = $C405, "InputEntry must stay at $C405."
    sec
    ; The opcode of bcc, which is not taken: its operand is OutputEntry's clc.
    .byte BCC_OPCODE
.endproc

;; BASIC's output entry.
;;
;; At $C407.
;; In: A = the character to print
;; Keeps: A, X, Y
.proc OutputEntry
    .assert * = $C407, "OutputEntry must stay at $C407."
    clc
    bra BasicEntry

    ; Unused.
    nop
.endproc

;; Pascal's table: its signature, the kind of device, its entries for init, read, write and status, and 0 for the
;; optional entries.
PascalTable:
    .assert * = $C40B, "PascalTable must stay at $C40B."
    .byte PASCAL_SIGNATURE, PASCAL_POINTING_DEVICE
    .byte <PascalEntry, <PascalEntry, <PascalEntry, <PascalEntry
    .byte 0

;; The offsets of the mouse's calls: SETMOUSE, SERVEMOUSE, READMOUSE, CLEARMOUSE, POSMOUSE, CLAMPMOUSE, HOMEMOUSE and
;; INITMOUSE; then six that Apple's mouse card has and this page does not: DIAGMOUSE, COPYRIGHT, TIMEDATA, SETVBLCNTS,
;; OPTMOUSE and STARTTIMER.
CallTable:
    .assert * = $C412, "CallTable must stay at $C412."
    .byte <SetMouse, <ServeMouse, <ReadMouse, <ClearMouse, <DropMovement, <ClampMouse, <HomeMouse, <InitMouse
    .byte <DropMovement::Success, <DropMovement::Success, <DropMovement::Success
    .byte <DropMovement::Success, <DropMovement::Success, <DropMovement::Success

;; Calls the firmware for BASIC.
;; In: A = the character
;; In: carry = clear for output, set for input
;; Keeps: Y
.proc BasicEntry
    phy
    txy
    ldx #MOUSE_CALL_BASIC
    jsr CallFirmware
    ply
    rts
.endproc

;; SERVEMOUSE: says whether the mouse has interrupted, and puts its interrupts in <MouseStatus>.
;;
;; The interrupt handler has read and cleared the vertical blanking's flag, so its copy counts. For the mouse's own
;; interrupt it sets all three bits, not only the one that interrupted.
;; Out: carry = clear for the mouse, set for another interrupt
;; Out: MouseStatus = the interrupts in <MOUSE_INTERRUPTS>
.proc ServeMouse
    lda #MOUSE_INTERRUPTS
    trb MouseStatus

    ; The vertical blanking's.
    lda MegaInterruptsSeen
    tay
    and #MOUSE_VERTICAL_BLANK
    beq SetVerticalBlank
    sta MegaInterruptsOff
    tya
    and #<~MOUSE_VERTICAL_BLANK
    sta MegaInterruptsSeen
    lda #MOUSE_VERTICAL_BLANK

    ;; A is 0 without one.
    SetVerticalBlank:
    tay
    tsb MouseStatus

    ; The mouse's own.
    bit KeyboardMouseStatus
    bvc Decide
    bpl Decide
    lda #MOUSE_INTERRUPTS
    tay
    tsb MouseStatus

    ;; Y has the bits that were set.
    Decide:
.if ROM_VERSION = 3
    lda MouseStatus
    sta MouseToolStatus
.endif
    tya
    beq PascalEntry::Fail
    clc
    rts
.endproc

.if ROM_VERSION = 3
;; SETMOUSE: turns the mouse on or off, and its interrupts, through the Miscellaneous Tools.
;; In: A = the mode, <MOUSE_MODES>
;; Out: carry = set for a wrong mode, with A as it was
.proc SetMouse
    cmp #MOUSE_MODES + 1
    bcs PascalEntry::Fail
    ldx #MOUSE_CALL_SET
    jsr CallFirmware
    lda MouseToolMode
    sta MouseSlotMode
    clc
    rts
.endproc
.else
;; SETMOUSE: turns the mouse on or off, and its interrupts. It never turns the vertical blanking's interrupt off for the
;; whole machine: only the mouse's use of it ends.
;; In: A = the mode, <MOUSE_MODES>
;; Out: carry = set for a wrong mode, with A as it was
.proc SetMouse
    cmp #MOUSE_MODES + 1
    bcs PascalEntry::Fail
    tay
    ; The carry is the bit that turns the mouse on.
    ror a
    php
    lda #MOUSE_MODES
    trb MouseSlotMode
    tya
    tsb MouseSlotMode
    and #MOUSE_VERTICAL_BLANK
    sta VerticalBlankForUser
    plp
    bcc NoInterrupt
    tya
    and #MOUSE_MODE_INTERRUPTS
    beq NoInterrupt
    lda #MOUSE_INTERRUPT_ENABLE
    tsb KeyboardMouseStatus
    bra VerticalBlank

    ;; Turns the mouse's own interrupt off.
    NoInterrupt:
    lda #MOUSE_INTERRUPT_ENABLE
    trb KeyboardMouseStatus

    ;; Turns the vertical blanking's on, also for a mouse that is off.
    VerticalBlank:
    tya
    and #MOUSE_VERTICAL_BLANK
    beq DropMovement
    tsb MegaInterruptEnable
    bra DropMovement
.endproc
.endif

;; Pascal's entries, which the page does not have.
;; Out: X = <PASCAL_BAD_MODE>, carry = set
;; Entry:
;;   Fail = only sets the carry
.proc PascalEntry
    ldx #PASCAL_BAD_MODE

    Fail:
    sec
    rts
.endproc

;; INITMOUSE: makes the limits 0 to 1023, and clears the position and the status. The mode stays.
;; Out: carry = clear
.proc InitMouse
    ldx #MOUSE_CALL_INITIALIZE
    jsr CallFirmware
    ; Falls into ClearMouse.
.endproc

;; CLEARMOUSE: makes the position 0, and clears the status. It falls into <DropMovement>.
;; Out: carry = clear
.proc ClearMouse
    stz MouseXHigh
    stz MouseX
    stz MouseYHigh
    stz MouseY
    stz MouseStatus
.if ROM_VERSION = 3
    ldx #3
    lda #0

    ;; Clears a byte of the Miscellaneous Tools' position.
    NextByte:
    sta MouseToolX,x
    dex
    bpl NextByte
    sta MouseToolStatus
.endif
.endproc

;; Leaves out the movement that waits. For POSMOUSE that is all: the program has stored the position itself.
;; Out: carry = clear
;; Entry:
;;   Success = only clears the carry, for the calls that do nothing
.proc DropMovement
    php
    sei
    jsr ReadMouseData
    plp

    Success:
    clc
    rts
.endproc

;; CLAMPMOUSE: takes an axis's new limits, and then reads the mouse.
;; In: A = 0 for X, 1 for Y
;; In: ClampLow/ClampLowHigh = the low limit, ClampHigh/ClampHighHigh = the high one
;; Out: carry = clear
.proc ClampMouse
    ldx #MOUSE_CALL_CLAMP
    jsr CallFirmware
    ; Falls into ReadMouse.
.endproc

;; READMOUSE: adds the mouse's movement to the position, and keeps the buttons' state.
;; Out: carry = clear
.proc ReadMouse
    ldx #MOUSE_CALL_READ
    ; Falls into CallFirmware.
.endproc

;; Calls <Apple2gsFunctions:MouseCall> in native mode at the fast speed.
;; In: X = the call
;; In: A, Y, carry = what the call takes
;; Out: A, X, Y, carry = what it returns
.proc CallFirmware
    php
    clc
    xce
    plp
    xba
    lda SpeedRegister
    pha
    ora #SPEED_FAST
    sta SpeedRegister
    xba
    jsl FIRMWARE_BANK + MouseCall
    php
    sec
    xce
    plp
    xba
    pla
    sta SpeedRegister
    xba
    rts
.endproc

;; Reads the mouse's two bytes. When Y's byte is next, or X's is alone, it reads one and gives up, so that the next read
;; starts with X's.
;; Out: X = the first byte, X's movement and button 1; Y = the second, Y's movement and button 0
;; Out: carry = set when there is no new data
.proc ReadMouseData
    lda KeyboardMouseStatus
    bpl PascalEntry::Fail
    ; The carry is MOUSE_Y_NEXT.
    ror a
    ror a
    lda MouseData
    tax
    bcs PascalEntry::Fail
    lda KeyboardMouseStatus
    and #MOUSE_Y_NEXT
    beq PascalEntry::Fail
    lda MouseData
    tay
    clc
    rts
.endproc

;; HOMEMOUSE: moves the mouse to its low limits.
;; Out: carry = clear
.proc HomeMouse
    ldx #MOUSE_CALL_HOME
    jsr CallFirmware
    bra DropMovement
.endproc

.endscope

;; What the vector at $E10098 jumps to in bank $FF: <PrintMessage>.
.proc PrintMessage8Far
    jsr PrintMessage
    rtl
.endproc

;; What the vector at $E1009C jumps to in bank $FF: <PrintMessage16>.
.proc PrintMessage16Far
    jsr PrintMessage16
    rtl
.endproc

.if ROM_VERSION = 3
    ; Unused.
    .res $C4FB - *, 0

.endif
;; The mouse's signature, which programs look for, and four bytes that nothing in the ROM reads.
MouseCardSignature:
    .assert * = $C4FB, "MouseCardSignature must stay at $C4FB."
    .byte MOUSE_CARD
.if ROM_VERSION = 0
    .byte "FAB", 0
.else
    .byte "FAB", 1
.endif
