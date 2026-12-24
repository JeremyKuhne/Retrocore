; retrocore: style=strict
;; The screens the machine stops at, $A4E6-$A5D3: a fatal system error, and no startup device.

; The fatal error's direct page and stack.

;; The address of the error's message, three bytes, in page zero.
ErrorMessage = $FB

;; Where <ShowFatalError> keeps the length of the message, plus one.
ErrorMessageEnd = $FF

;; The stack pointer <ShowFatalError> takes.
FATAL_ERROR_STACK = $017F

; The apple that slides under the message, in MouseText.

;; The line of the message of <NoStartupDevice>.
STARTUP_MESSAGE_LINE = 5

;; The line the apple slides along.
APPLE_LINE = 11

;; The window's first line under the message.
.if ROM_VERSION = 3
MESSAGE_WINDOW_TOP = STARTUP_MESSAGE_LINE + 1
.else
MESSAGE_WINDOW_TOP = APPLE_LINE
.endif

;; Where line <APPLE_LINE> of the text screen starts.
AppleLineBase = $05A8

;; The columns the apple slides across.
APPLE_COLUMNS = 38

;; MouseText's solid apple.
MOUSETEXT_SOLID_APPLE = $40

;; MouseText's open apple.
MOUSETEXT_OPEN_APPLE = $41

;; MouseText's line along the top of a character.
MOUSETEXT_OVERLINE = $4C

;; The passes of <Delay> while the credits show.
CREDITS_DELAYS = 16

.if ROM_VERSION = 3
;; The line that the firmware's credits start on.
FIRST_CREDITS_LINE = 6

;; The line that the hardware's credits start on.
SECOND_CREDITS_LINE = 15

;; The column that the hardware's credits start at.
SECOND_CREDITS_COLUMN = 2
.else
;; The line the credits start on.
CREDITS_LINE = 12
.endif

;; Control-N, which shows the credits with both Apple keys down.
KEY_CONTROL_N = Ascii::SO | $80

;; Stops the machine with a message and a code, for <SystemDeathVector>: the message, then the code in hexadecimal and
;; a bell, until the machine is reset.
;;
;; Its caller pushes the code, a word, and the message's address, a long, and calls it with jsl in native mode with
;; 16-bit registers. The message starts with its length.
;; In: carry = set for the firmware's message, "Fatal system error-> ", in place of the caller's
.proc ShowFatalError
    .a16
    .i16
    sei
    lda #0
.if ROM_VERSION = 3
    sta BusyWord
.endif
    tcd
.if ROM_VERSION = 0
    pea 0
.else
    pha
.endif
    plb
    plb
    lda 4,s
    sta ErrorMessage
    lda 6,s
    sta ErrorMessage + 2
    lda 8,s
    ldx #FATAL_ERROR_STACK
    txs
    pha
    sep #%00110000
    .a8
    .i8
    php
    lda #SPEED_FAST
    sta ProgramSpeed
    sta a:InternalCxRomOn
    lda #STATE_LANGUAGE_CARD_ROM
    tsb StateRegister
.if ROM_VERSION = 3
    jsr ShowTextScreen
.else
    jsr ToggleText
.endif
    jsr QuitWithoutCheck
    jsr CallHome
    plp
    bcs NoStartupDevice::WithFlags
    lda [ErrorMessage]
    inc a
    sta ErrorMessageEnd
    ldy #1

    ;; Prints a character of the message.
    NextCharacter:
    lda [ErrorMessage],y
    ora #$80
    phy
    jsr CallCharacterOut
    ply
    iny
    cpy ErrorMessageEnd
    bcc NextCharacter
.if ROM_VERSION != 0
    cli
.endif
    bcs NoStartupDevice::PrintCode
.endproc

;; Shows "Check startup device!" (function $98), for <Apple2gsMonitor:Startup::PowerUp>, rings the bell, and slides an
;; apple back and forth until the machine is reset.
;; Entry:
;;   WithFlags = goes on for <ShowFatalError>, with the carry set for its own message
;;   PrintCode = prints the error's code, for <ShowFatalError>
.proc NoStartupDevice
    clc

    ;; Goes on for <ShowFatalError>, with the carry set for its own message.
    ;; In: carry = clear for "Check startup device!", set for the fatal error's message and code
    WithFlags:
    php
    jsr CallResetScreen
    jsr CallHome
    ldx #0
    ldy #STARTUP_MESSAGE_LINE
    jsr MoveCursor
    plp
    php
    bcs FatalError
    lda #MESSAGE_CHECK_STARTUP
    bra PrintIt

    ;; The fatal error's own message.
    FatalError:
    lda #MESSAGE_FATAL_ERROR

    ;; Prints it.
    PrintIt:
    jsr PrintMessage
    plp
    bcc Ring

    ;; Prints the error's code, for <ShowFatalError>, which pushed it.
    PrintCode:
    plx
    ply
    jsr PrintHexYX

    ;; The bell, then the apple. The window starts below the message.
    Ring:
    sta a:AlternateCharactersOn
    jsr RingBell
    lda #MESSAGE_WINDOW_TOP
    sta WindowTop

    ldy #0

    ;; Slides an open apple to the right, with an underscore in its last place but for the first.
    NextRight:
    beq DrawOpenApple
    lda #'_'
    sta AppleLineBase,y

    ;; Draws it, and waits.
    DrawOpenApple:
    lda #MOUSETEXT_OPEN_APPLE
    sta AppleLineBase + 1,y
    jsr WaitForFrame
    iny
    cpy #APPLE_COLUMNS
    bcc NextRight
    dey

    ;; Slides a solid apple back to the left, with an overline in its last place.
    NextLeft:
    lda #MOUSETEXT_OVERLINE
    sta AppleLineBase + 1,y
    lda #MOUSETEXT_SOLID_APPLE
    sta AppleLineBase,y
    jsr WaitForFrame
    dey
    bne NextLeft
    bra NextRight
.endproc

;; Waits for the end of the vertical blanking, this one or the next, and shows the credits when Control-N is down with
;; both Apple keys.
;;
;; The Apple IIgs's <DrawingState> is the other way round from the IIe's: bit 7 is set during the blanking.
;; Keeps: Y
.proc WaitForFrame
    lda Keyboard
    sta KeyboardStrobe
    cmp #KEY_CONTROL_N
    bne WaitForBlanking
    lda Button1
    bpl WaitForBlanking
    lda Button0
    bpl WaitForBlanking
    jsr ShowCredits

    ;; Waits for the blanking.
    WaitForBlanking:
    lda DrawingState
    bpl WaitForBlanking

    ;; Waits for its end.
    WaitForDrawing:
    lda DrawingState
    bmi WaitForDrawing
    rts
.endproc

;; Shows the names of the people who made the machine for some time, at the slow speed, then clears the window.
;; Keeps: Y
.proc ShowCredits
    phy
.if ROM_VERSION = 3
    jsr CallHome
    lda #FIRST_CREDITS_LINE
.else
    lda #CREDITS_LINE
.endif
    sta CV
    stz CursorColumn
    jsr CallVerticalTab
.if ROM_VERSION = 0
    lda #MESSAGE_CREDITS
    jsl PrintMessageVector
    jsr ShowPage
    lda #MESSAGE_HARDWARE_CREDITS
    jsl PrintMessageVector
    jsr ShowPage
    ply
    rts

    ;; Shows the page for some time, then clears the window.
    ShowPage:
.elseif ROM_VERSION = 3
    jsl PlayCreditsSound
    lda #MESSAGE_CREDITS
    jsr ShowPage
    lda #SECOND_CREDITS_LINE
    sta CV
    lda #SECOND_CREDITS_COLUMN
    sta CursorColumn
    jsr CallVerticalTab
    lda #MESSAGE_HARDWARE_CREDITS
    jsr ShowPage
    ply
    rts

    ;; Shows message A for some time, then clears the window.
    ShowPage:
    jsl PrintMessageVector
.else
    lda #MESSAGE_CREDITS
    jsl PrintMessageVector
.endif
    lda #SPEED_FAST
    trb SpeedRegister
    ldx #CREDITS_DELAYS

    ;; Waits.
    NextDelay:
    lda #$FF
    jsr Delay
    dex
    bne NextDelay
    lda #SPEED_FAST
    tsb SpeedRegister
    jsr CallHome
.if ROM_VERSION = 1
    ply
.endif
    rts
.endproc
