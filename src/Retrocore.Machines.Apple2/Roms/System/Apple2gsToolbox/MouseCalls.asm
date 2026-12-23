; retrocore: style=strict
;; The Miscellaneous Tools' calls for the mouse firmware in a slot, and the way to call a routine in emulation mode
;; ($9964-$9D51).

.if ROM_VERSION = 3

.include "MouseCallsRom03.asm"

.else

;; ReadMouse: reads the mouse's position, status and mode into the caller's results.
;; Out: A = 0 or the error, carry = set for an error
.proc ReadMouse
    jsr CheckMouse
    bcc ReadIt
    jmp Return0::WithError

    ;; Has the firmware put them in the slot's bytes of the screen's holes.
    ReadIt:
    php
    sei
    jsr CallMouse::Read
    .a8
    .i8
    sep #%00110000
    lda MouseSlot
    tax
    lda l:MouseXHigh,x
    sta 13,s
    lda l:MouseX,x
    sta 12,s
    lda l:MouseYHigh,x
    sta 11,s
    lda l:MouseY,x
    sta 10,s
    lda l:MouseStatus,x
    sta 9,s
    lda l:MouseMode,x
    sta 8,s
    rep #%00110000
    .a16
    .i16
    plp
    jmp Return0
.endproc

;; SetMouse: sets the mouse's mode.
;; Out: A = 0 or the error, carry = set for an error
.proc SetMouse
    jsr CheckMouse
    bcc SetIt
    jmp Return2::WithError

    ;; Gives the firmware the mode.
    SetIt:
    php
    sei
    lda 8,s
    and #MOUSE_MODES
    jsr CallMouse::Set
    .a8
    .i8
    plp
    .a16
    .i16
    jmp Return2
.endproc

;; ClampMouse: sets the limits of the mouse's position.
;; Out: A = 0 or the error, carry = set for an error
.proc ClampMouse
    php
    lda 8,s
    sta MouseHighLimits + 2
    lda 10,s
    sta MouseLowLimits + 2
    lda 12,s
    sta MouseHighLimits
    lda 14,s
    sta MouseLowLimits
    jsr CheckMouse
    bcc SetX
    plp
    jmp Return8::WithError

    ;; Gives the firmware X's limits, and then Y's.
    SetX:
    sei
    sep #%00110000
    .a8
    .i8
    lda 15,s
    sta l:ClampLowHigh
    lda 14,s
    sta l:ClampLow
    lda 13,s
    sta l:ClampHighHigh
    lda 12,s
    sta l:ClampHigh
    rep #%00110000
    .a16
    .i16
    lda #0
    jsr CallMouse::Clamp
    .a8
    .i8
    sep #%00110000
    lda 11,s
    sta l:ClampLowHigh
    lda 10,s
    sta l:ClampLow
    lda 9,s
    sta l:ClampHighHigh
    lda 8,s
    sta l:ClampHigh
    rep #%00110000
    .a16
    .i16
    lda #1
    jsr CallMouse::Clamp
    .a8
    .i8
    plp
    .a16
    .i16
    jmp Return8
.endproc

;; PosMouse: sets the mouse's position.
;; Out: A = 0 or the error, carry = set for an error
.proc PosMouse
    jsr CheckMouse
    bcc SetIt
    jmp Return4::WithError

    ;; Puts it in the slot's bytes of the screen's holes for the firmware.
    SetIt:
    php
    sei
    sep #%00110000
    .a8
    .i8
    lda MouseSlot
    tax
    lda 11,s
    sta l:MouseXHigh,x
    lda 10,s
    sta l:MouseX,x
    lda 9,s
    sta l:MouseYHigh,x
    lda 8,s
    sta l:MouseY,x
    rep #%00110000
    .a16
    .i16
    jsr CallMouse::Position
    .a8
    .i8
    plp
    .a16
    .i16
    jmp Return4
.endproc

;; ServeMouse: asks whether the mouse interrupted, and gives its status.
;; Out: A = 0 or the error, carry = set for an error
.proc ServeMouse
    jsr CheckMouse
    bcc AskIt
    jmp Return0::WithError

    ;; Asks the firmware.
    AskIt:
    php
    sei
    jsr CallMouse::Serve
    .a8
    .i8
    sep #%00110000
    lda MouseSlot
    tax
    lda l:MouseStatus,x
    sta 8,s
    rep #%00110000
    .a16
    .i16
    plp
    jmp Return0
.endproc

;; GetMouseClamp: gives the limits of the mouse's position. For the built-in mouse they are the ones that the firmware
;; keeps. A mouse card gives them itself, a byte at a time.
;; Out: A = 0 or the error, carry = set for an error
.proc GetMouseClamp
    ;; Y's high limit.
    HighY = $09

    ;; Y's low limit.
    LowY = $0B

    ;; X's high limit.
    HighX = $0D

    ;; X's low limit.
    LowX = $0F

    jsr CheckMouse
    bcc CheckSlot
    jmp Return0::WithError

    ;; Does the slot have its card, or the built-in firmware?
    CheckSlot:
    phd
    tsc
    tcd
    sep #%00110000
    .a8
    .i8
    lda MouseSlot
    cmp #3
    bne CheckOther
    lda l:Slot3RomState
    and #SLOT_3_CARD
    beq GetKept
    bne AskCard

    ;; A slot that is not slot 3 has a bit in <SlotRomSelect>.
    CheckOther:
    tax
    lda SlotRomSelect

    ;; Moves the slot's bit to the carry.
    NextBit:
    ror a
    dex
    bpl NextBit
    bcs AskCard

    ;; Takes the built-in mouse's limits.
    GetKept:
    rep #%00110000
    .a16
    .i16
    lda MouseHighLimits + 2
    sta HighY
    lda MouseLowLimits + 2
    sta LowY
    lda MouseHighLimits
    sta HighX
    lda MouseLowLimits
    sta LowX
    jmp Return0::PullPage

    ;; Asks the card for the 8 bytes.
    AskCard:
    .a8
    .i8
    php
    sei
    sep #%00110000
    phb
    pea 0
    plb
    plb

    ; X and Y have what the firmware wants, but <GetClampByte> sets them itself.
    lda MouseSlot
    ora #SLOT_ROM_START >> 8
    tax
    asl a
    asl a
    asl a
    asl a
    tay
    stz a:ClampHigh
    lda #FIRST_CLAMP
    sta a:ClampLow
    jsr GetClampByte
    sta HighY
    dec a:ClampLow
    jsr GetClampByte
    sta HighX
    dec a:ClampLow
    jsr GetClampByte
    sta HighY + 1
    dec a:ClampLow
    jsr GetClampByte
    sta HighX + 1
    dec a:ClampLow
    jsr GetClampByte
    sta LowY
    dec a:ClampLow
    jsr GetClampByte
    sta LowX
    dec a:ClampLow
    jsr GetClampByte
    sta LowY + 1
    dec a:ClampLow
    jsr GetClampByte
    sta LowX + 1
    plb
    plp
    rep #%00110000
    .a16
    .i16
    jmp Return0::PullPage
.endproc

;; Asks a mouse card for a byte of its limits.
;; In: ClampLow = the byte's number
;; Out: A = the byte
.proc GetClampByte
    .a8
    .i8
    lda MouseSlot
    ora #SLOT_ROM_START >> 8
    tax
    asl a
    asl a
    asl a
    asl a
    tay
    lda #0
    rep #%00110000
    .a16
    .i16
    jsr CallMouse::GetClamp
    .a8
    .i8
    sep #%00110000
    lda a:ClampLowHigh
    rts
.endproc
.a16
.i16

;; ClearMouse: sets the mouse's position to 0.
;; Out: A = 0 or the error, carry = set for an error
.proc ClearMouse
    jsr CheckMouse
    bcc ClearIt
    jmp Return0::WithError

    ;; Has the firmware do it.
    ClearIt:
    php
    sei
    jsr CallMouse::Clear
    .a8
    .i8
    plp
    .a16
    .i16
    jmp Return0
.endproc

;; HomeMouse: sets the mouse's position to its low limits.
;; Out: A = 0 or the error, carry = set for an error
.proc HomeMouse
    jsr CheckMouse
    bcc MoveIt
    jmp Return0::WithError

    ;; Has the firmware do it.
    MoveIt:
    php
    sei
    jsr CallMouse::Home
    .a8
    .i8
    plp
    .a16
    .i16
    jmp Return0
.endproc

;; InitMouse: finds the mouse firmware in the slot of the parameter, or for 0 in the highest slot with one, and starts
;; it.
;; Out: A = 0 or the error, carry = set for an error
.proc InitMouse
    php
    sei
    jsr CallMouse::Init
    bcc Done
    plp
    ldx #ERROR_NO_DEVICE
    jmp Return2::WithError

    ;; The mouse is there.
    Done:
    plp
    jmp Return2
.endproc

;; Checks that the mouse has a slot, and that the slot still has mouse firmware.
;; Out: carry = set for an error, X = <ERROR_NOT_CONNECTED> then
.proc CheckMouse
    sep #%00100000
    .a8
    lda MouseSlot
    bmi Failed
    ora #SLOT_ROM_START >> 8
    xba
    lda #MOUSE_ID_PLACE
    tax
    rep #%00100000
    .a16
    lda l:0,x
    cmp #MOUSE_ID
    bne Failed
    clc
    rts

    ;; There is no mouse.
    Failed:
    rep #%00110000
    sec
    ldx #ERROR_NOT_CONNECTED
    rts
.endproc

;; Calls a routine of the mouse firmware, whose offset in the slot's page is in a table in that page. The end goes on
;; into <RunEmulation>, which returns to the caller.
;; In: A = the parameter, for the routine's A
;; Out: carry = set if the routine has an error
;; Entry:
;;   Set = calls SETMOUSE
;;   Serve = calls SERVEMOUSE
;;   Read = calls READMOUSE
;;   Clear = calls CLEARMOUSE
;;   Position = calls POSMOUSE
;;   Clamp = calls CLAMPMOUSE
;;   Home = calls HOMEMOUSE
;;   GetClamp = calls the routine for the limits
;;   Init = finds the mouse and calls INITMOUSE; the slot is the function's parameter
.proc CallMouse
    ;; The address of the routine's offset, and then of the routine less one, for the rts.
    Place = $05

    ;; Calls SETMOUSE.
    Set:
    pea MOUSE_ROUTINES
    bra CallIt

    ;; Calls SERVEMOUSE.
    Serve:
    pea MOUSE_ROUTINES + 1
    bra CallIt

    ;; Calls READMOUSE.
    Read:
    pea MOUSE_ROUTINES + 2
    bra CallIt

    ;; Calls CLEARMOUSE.
    Clear:
    pea MOUSE_ROUTINES + 3
    bra CallIt

    ;; Calls POSMOUSE.
    Position:
    pea MOUSE_ROUTINES + 4
    bra CallIt

    ;; Calls CLAMPMOUSE.
    Clamp:
    pea MOUSE_ROUTINES + 5
    bra CallIt

    ;; Calls HOMEMOUSE.
    Home:
    pea MOUSE_ROUTINES + 6
    bra CallIt

    ;; Calls the routine for the limits.
    GetClamp:
    pea MOUSE_ROUTINES + 8
    bra CallIt

    ;; Finds the mouse, and calls INITMOUSE.
    Init:
    sep #%00110000
    .a8
    .i8
    lda 10,s
    phb
    pea 0
    plb
    plb
    cmp #0
    beq LookForSlot
    rep #%00110000
    .a16
    .i16
    and #7
    xba
    ora #SLOT_ROM_START + MOUSE_ID_PLACE
    tax
    lda a:0,x
    cmp #MOUSE_ID
    beq HaveMouse
    bne NoMouse

    ;; Looks from slot 7 down.
    LookForSlot:
    rep #%00110000
    ldx #SLOT_ROM_START + $0700 + MOUSE_ID_PLACE

    ;; Does the slot have mouse firmware?
    NextSlot:
    lda a:0,x
    cmp #MOUSE_ID
    beq HaveMouse
    txa
    sec
    sbc #$0100
    tax
    cmp #SLOT_ROM_START + MOUSE_ID_PLACE
    bne NextSlot

    ;; There is no mouse.
    NoMouse:
    sep #%00100000
    .a8
    lda #NO_MOUSE
    sta MouseSlot
    rep #%00110000
    .a16
    plb
    sec
    rts

    ;; Keeps the slot.
    HaveMouse:
    plb
    txa
    xba
    sep #%00110000
    .a8
    .i8
    and #7
    sta MouseSlot
    rep #%00110000
    .a16
    .i16
    pea MOUSE_ROUTINES + 7

    ;; Calls the routine whose place is on the stack.
    CallIt:
    pha
    phd
    tsc
    tcd
    sep #%00100000
    .a8
    lda MouseSlot
    rep #%00100000
    .a16
    bpl FindRoutine

    ;; The mouse has gone, so the machine stops.
    Failed:
    rep #%00110000
    pea ERROR_NOT_CONNECTED
    pea 0
    pea 0
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher

    ;; Checks the slot, and finds the routine.
    FindRoutine:
    xba
    and #$0700
    ora #$1000
    tax
    lda l:SLOT_ROM_START + MOUSE_ID_PLACE - $1000,x
    cmp #MOUSE_ID
    bne Failed
    txa
    and #~$1000 & $FFFF
    ora Place
    sta Place
    tax
    sep #%00100000
    .a8
    lda l:0,x
    dec a
    sta Place
    lda MouseSlot
    ora #SLOT_ROM_START >> 8

    ; X and Y have the slot as $Cn and $n0, as the firmware wants.
    tax
    asl a
    asl a
    asl a
    asl a
    tay
    rep #%00100000
    .a16
    pld
    pla
.endproc

.endif

;; Runs a routine in bank $00 in emulation mode, from native mode. The caller pushes the routine's address less one
;; and jumps here, and the return takes it off.
;;
;; The routine runs with the slots' firmware as a program sees it, on the stack page: a stack pointer that is
;; elsewhere gives way to the one that the firmware keeps for emulation mode. It runs at the program's speed. The code
;; also asks for the slow one for a routine in a slot with a card, but then sets the program's again.
;; In: A = the routine's A, X = its X, Y = its Y
;; Out: A = what the routine leaves in it, X = the same, Y = the same, carry = the routine's, overflow = the same
.proc RunEmulation
    ;; The state register.
    State = $03

    ;; The speed register.
    Speed = $04

    ;; The data bank.
    DataBank = $05

    ;; The routine's A.
    InA = $06

    ;; The routine's address less one, and later its A and its flags.
    Routine = $07

    sep #%00110000
    .a8
    .i8
    pha
    phb
    lda #0
    pha
    plb
    lda SpeedRegister
    pha
    lda a:StateRegister
    pha
    lda #STATE_LANGUAGE_CARD_ROM
    sta a:StateRegister
    phd
    tsc
    tcd
    phx
    rep #%00100000
    .a16
    lda Routine
    inc a
    xba
    sep #%00100000
    .a8
    cmp #(SLOT_ROM_START >> 8) + 8
    bcs SetStack
    and #$F0
    cmp #SLOT_ROM_START >> 8
    bne SetStack
    rep #%00100000
    .a16
    lda Routine
    inc a
    xba
    sep #%00100000
    .a8
    and #7
    cmp #3
    bne CheckOther
    lda l:Slot3RomState
    and #SLOT_3_CARD
    bra SetSpeed

    ;; A slot that is not slot 3 has a bit in <SlotRomSelect>.
    CheckOther:
    tax
    lda SlotRomSelect

    ;; Moves the slot's bit to the carry.
    NextBit:
    ror a
    dex
    bpl NextBit
    lda #0
    ror a

    ;; A has bit 7 set for a slot with a card.
    SetSpeed:
    trb SpeedRegister

    ;; Keeps the stack pointer in Y, and takes one in page 1.
    SetStack:
    plx
    rep #%00110000
    .a16
    .i16
    txa
    xba
    sep #%00100000
    .a8
    tya
    rep #%00100000
    .a16
    tax
    tsc
    tay
    sep #%00100000
    .a8

    ; The high byte of the stack pointer.
    xba
    dec a
    beq PushAll
    lda #1
    xba
    lda EmulationStack
    rep #%00100000
    .a16
    tcs

    ;; Pushes the old stack pointer, D, and what the return needs.
    PushAll:
    phy
    rep #%00100000
    txa
    sep #%00110000
    .a8
    .i8
    tay
    xba
    tax
    phd

    ; The rts at <Return> takes this.
    pea Finish - 1
    lda InternalCxRomState
    pha
    rep #%00100000
    .a16
    lda Routine
    pha
    sep #%00110000
    .a8
    lda InA
    pea 0
    pld
    brl Go

    ;; The routine has ended, with 8-bit registers. Puts everything back.
    Finish:
    pld
    sta Routine
    php
    pla
    sta Routine + 1
    rep #%00110000
    .a16
    .i16
    pla
    tcs
    sep #%00110000
    .a8
    .i8
    pld
    pla
    sta a:StateRegister
    pla
    sta SpeedRegister
    plb
    sep #%00110000
    pla
    pla
    plp
    rep #%00110000
    .a16
    .i16
    rts

    ;; Pushes a way back from emulation mode, and goes there.
    Go:
    .a8
    .i8
    xba
    txa
    rep #%00110000
    .a16
    .i16
    plx
    phk
    pea Back - 1
    pea NATIVE_RETURN - 1

    ; The routine's address less one, for the rts at <EMULATION_RETURN>. The one before it is where the routine's own
    ; rts goes, and the first is for the rtl there.
    phx
    sep #%00110000
    .a8
    .i8
    tax
    xba
    xba
    lda l:SpeedRegister
    and #~SPEED_FAST & $FF
    ora ProgramSpeed
    sta l:SpeedRegister
    xba
    phb

    ; The rtl goes to bank $00, which the data bank has.
    pea EMULATION_RETURN - 1
    sta l:InternalCxRomOff
    rtl

    ;; The routine comes back here, from `NativeReturn`.
    Back:
    sep #%00110000
    xba
    phb
    pea 0
    plb
    plb
    lda #SPEED_FAST
    tsb SpeedRegister
    lda 2,s
    bpl ShowSlots
    sta InternalCxRomOn

    ;; Goes on at <Finish>.
    Return:
    plb
    pla
    xba
    rts

    ;; The slots had their own firmware.
    ShowSlots:
    sta InternalCxRomOff
    bra Return
.endproc
.a16
.i16
