; retrocore: style=strict
;; The Apple IIgs's 80-column firmware, $CEFC-$CFFF: the wait for a key, which blinks the cursor, the keyboard read
;; directly or through the Event Manager when it runs, and the entry that starts 80-column output again.

; The Toolbox's Event Manager.

;; The Toolbox's <EMStatus>: whether the Event Manager is running.
TOOL_EM_STATUS = $0606

;; The Toolbox's <GetNextEvent>, in the Event Manager: takes the next event of the kinds asked for.
TOOL_GET_NEXT_EVENT = $0A06

;; The Toolbox's <EventAvail>, in the Event Manager: looks at the next event of the kinds asked for, without taking it.
TOOL_EVENT_AVAILABLE = $0B06

;; The events <EventKeys::GetKeyEvent> asks for: key down, auto-key and desk accessory.
KEY_EVENTS = %0000010000101000

;; The kind of a desk accessory event, which the Event Manager makes of the keys that ask for a desk accessory.
DESK_ACCESSORY_EVENT = 10

;; <EventKind>'s bank, the high word of the address the Toolbox takes.
EVENT_BANK = .bankbyte(EventKind)

;; <EventKind>'s address in its bank, the low word of the address the Toolbox takes.
EVENT_OFFSET = .loword(EventKind)

;; Looks for a key once, at the fast speed, with the cursor on the screen, which it blinks when it is time: it writes
;; <HiddenCharacter> and saves what was there. The firmware's own cursor in 80 columns does not blink.
;;
;; When there is a key, it puts back the character under the cursor and takes the key. It counts
;; the word at <RandomSeed> up at every call, and <BlinkCount> down at every 256th. It ends at the program's speed.
;; In: A = the character under the cursor
;; Out: negative = set when there was a key, A = the key, with its high bit set, or the character when there was none
;; Keeps: X
.proc WaitWithCursor

    ; Two bytes of the stack: the speed, and the place for the flags to return.
    xba
    lda SpeedRegister
    ora #SPEED_FAST
    pha
    pha
    sta SpeedRegister
    xba
    pha

    ; The seed, and the blink when its count runs out.
    inc RandomSeed
    bne Look
    inc RandomSeedHigh
    lda BlinkCount
    dec a
    sta BlinkCount
    bpl Look
    jsr StartBlink
    lda CursorCharacter
    beq Look

    ; The hidden character and the one on the screen change places.
    phy
    jsr Screen::ReadAtCursor
    pha
    lda HiddenCharacter
    tay
    pla
    sta HiddenCharacter
    tya
    jsr Screen::WriteAtCursor
    ply

    ;; Looks for a key, and stores the flags under the speed.
    Look:
    pla
    jsr CheckKey
    php
    php
    xba
    pla
    sta 3,s
    xba
    plp
    bpl Return

    ; A key: the character back, then the key.
    jsr Screen::WriteAtCursor
    jsr TakeKey

    ;; The program's speed and the flags back.
    Return:
    xba
    pla
    and #<~SPEED_FAST
    ora ProgramSpeed
    sta SpeedRegister
    xba
    plp
    rts
.endproc

;; Starts output through the 80-column firmware again, as it was: the hooks (<SetSlot3Hooks>), the firmware's own
;; cursor, the alternate characters, and the mode with everything but <MODE_ESCAPES> clear. Firmware lower in this bank
;; calls it.
;; Keeps: X, Y
.proc ResumeOutput
    jsr SetSlot3Hooks
    lda #0
    sta CursorCharacter
    lda #<~MODE_ESCAPES
    trb EightyColumns::Mode
    sta AlternateCharactersOn
    rts
.endproc

;; Takes a key from the keyboard itself, for <TakeKey>.
;; Out: A = the key, with its high bit set, negative = set
;; Keeps: X, Y
;; Entry:
;;   Done = returns, with the flags as they are
.proc TakeKeyboardKey
    lda Keyboard
    bpl TakeKey
    sta KeyboardStrobe

    ;; The return, with the flags as they are.
    Done:
    rts
.endproc

;; Takes the key that is waiting, if there is one, from the keyboard or, when it runs, the Event Manager.
;; Out: negative = set when there was a key, A = the key, with its high bit set, or A as it was when there was none
;; Keeps: X, Y
.proc TakeKey
    jsr CheckKey
    bpl TakeKeyboardKey::Done
    bcc TakeKeyboardKey
    ; Falls into EventKeys::TakeEvent.
.endproc

;; The keyboard through the Toolbox's Event Manager, which takes the keyboard's interrupts while it runs.
;;
;; The Toolbox is called in native mode with 16-bit registers. The entries return in the caller's mode, with
;; every register but the one with the result as it was.
.scope EventKeys

;; Takes the next key event.
;; Out: negative = set when there was a key, A = the key, with its high bit set, or A as it was when there was none,
;;     carry = set
;; Keeps: X, Y
.proc TakeEvent
    pha
    phx
    phy
    clc
    xce
    php

    ; Carry set: take the event.
    sec
    jsr GetKeyEvent
    beq NoKey
    plp
    xce
    ply
    plx
    pla
    lda EventMessage
    ora #NORMAL_BIT
    sec
    rts
.endproc

.endscope

;; Looks for a key, without taking it, on the keyboard or, when it runs, in the Event Manager's queue.
;;
;; A desk accessory event is taken and gives no key: the Event Manager has done what it asked for. While the Event
;; Manager runs, <BlinkCount> stays 0, so that the cursor blinks at every 256th look.
;; Out: negative = set when there is a key, carry = set when the Event Manager runs
;; Keeps: A, X, Y
.proc CheckKey
    pha
    phx
    phy
    clc
    xce
    php
    rep #%00110000
    .a16
    .i16
    pea 0
    ldx #TOOL_EM_STATUS
    jsl ToolDispatcher
    pla
    bne UseEvents
    plp
    xce
    .a8
    .i8
    ply
    plx
    pla
    bra UseKeyboard

    ;; The Event Manager runs.
    UseEvents:
    sep #%00110000
    lda #0
    sta BlinkCount

    ; Carry clear: only look.
    clc
    jsr EventKeys::GetKeyEvent
    beq EventKeys::NoKey
    plp
    xce
    lda EventKind
    cmp #DESK_ACCESSORY_EVENT
    beq EventKeys::DropEvent
    sec
    ply
    plx
    pla
    sep #%10000000
    rts
.endproc

; EventKeys: the ends, and the call.
.scope EventKeys continued

;; No event: back to the caller's mode, then as <NoKey::ClearNegative>, with the carry set.
;; Entry:
;;   ClearNegative = takes Y, X and A back, and returns with negative clear and the carry set
.proc NoKey
    plp
    xce

    ;; Takes Y, X and A back, and returns with negative clear and the carry set.
    ClearNegative:
    sec
    ply
    plx
    pla
    rep #%10000000
    rts
.endproc

.endscope

;; The end of <CheckKey> when the Event Manager does not run: the keyboard's own flag.
;; Out: negative = set when there is a key, carry = clear
;; Keeps: A, X, Y
UseKeyboard:
    bit Keyboard
    clc
    rts

; EventKeys: the desk accessory event, and the call.
.scope EventKeys continued

;; Takes the desk accessory event that <CheckKey> found, and returns from it with no key.
.proc DropEvent
    jsr TakeEvent
    bra NoKey::ClearNegative
.endproc

;; Gets the next key or desk accessory event into <EventKind>.
;;
;; It returns with 16-bit registers, in native mode, where its callers' plp ends them.
;; In: carry = set to take the event, clear to look at it
;; Out: zero = set when there is none
.proc GetKeyEvent
    rep #%00110000
    .a16
    .i16
    pea 0
    pea KEY_EVENTS
    pea EVENT_BANK
    pea EVENT_OFFSET
    ldx #TOOL_GET_NEXT_EVENT
    bcs Call
    ldx #TOOL_EVENT_AVAILABLE

    ;; Calls the Event Manager.
    Call:
    jsl ToolDispatcher
    pla
    rts
    .a8
    .i8
.endproc

.endscope

    ; Unused, and at $CFFF the switch that releases the $C800 ROM.
    .byte $00, $00
.assert * = $D000, "The $C800 ROM must end at $CFFF."
