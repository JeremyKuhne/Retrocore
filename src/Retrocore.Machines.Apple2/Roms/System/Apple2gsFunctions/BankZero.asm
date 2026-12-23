; retrocore: style=strict
;; Calls to the Monitor and the 80-column firmware in bank $00, $A8FC-$A98B, which the firmware in bank $FF makes
;; so that they run in emulation mode, with the program's hooks. Each entry loads the address of a routine, and
;; <CallBank0> calls it.

.if ROM_VERSION != 3
;; Calls <Apple2gsMonitor:ToggleTextPage2Copy>.
.proc CallToggleTextPage2Copy
    pea ToggleTextPage2 - 1
    bra CallBank0
.endproc
.endif

;; Calls <CursorUp>.
.proc CallCursorUp
    pea CursorUp - 1
    bra CallBank0
.endproc

;; Prints the address at <Address1> on a new line, with its bank and a colon.
;; Entry:
;;   YX = prints Y and X as an address, and a colon
.proc PrintAddress1
    jsr PrintBank
    ldx Address1
    ldy Address1High

    ;; Prints Y and X as an address, and a colon.
    ;; In: Y = the high byte, X = the low byte
    YX:
    pea PrintAddressYX - 1
    bra CallBank0
.endproc

;; Prints <TypedBank> on a new line, and a slash.
.proc PrintBank
    jsr CallReturn
    lda TypedBank
    jsr CallHexByte
    lda #'/'
    bra CallCharacterOut
.endproc

;; Calls <Apple2gsMonitor:GetLineAfterReturn>, which reads a line after a prompt.
.proc CallGetLine
    pea GetLineAfterReturn - 1
    bra CallBank0
.endproc

;; Calls <PrintHexDigit>.
;; In: A = the digit in bits 0-3
.proc CallHexDigit
    pea PrintHexDigit - 1
    bra CallBank0
.endproc

;; Prints Y and X as four hexadecimal digits.
;; In: Y = the high byte, X = the low byte
;; Entry:
;;   AX = prints A and X
.proc PrintHexYX
    tya

    ;; Prints A and X.
    ;; In: A = the high byte, X = the low byte
    AX:
    jsr CallHexByte
    txa
    ; Falls into CallHexByte.
.endproc

;; Calls <Apple2gsMonitor:PrintHexByte>.
;; In: A = the byte
;; Keeps: X
.proc CallHexByte
    pea PrintHexByte - 1
    ; Falls into CallBank0.
.endproc

;; Calls a routine in bank $00, in emulation mode: its rts goes to <Apple2gsMonitor:NativeReturn>, and from there to
;; <ReturnFromBank0>, which returns to this one's caller.
;;
;; It runs with the slots' ROMs and the speed of the program. The address of the routine, minus 1, is on the stack. The
;; routine gets A, X and Y, and what it leaves in them and the carry comes back.
;; Entry:
;;   Pushed = calls it with nothing to return to
.proc CallBank0
.if ROM_VERSION = 3
    jml Bank0Jump

    ;; Where <Bank0Jump> goes.
    Call:
.endif
    xba
    txa
    rep #%00110000
    .a16
    .i16
    plx
    phk
    pea ReturnFromBank0 - 1
    pea NativeReturn - 1
    phx
    sep #%00110000
    .a8
    .i8
    tax
    xba

    ;; Calls it with nothing to return to.
    Pushed:
    xba
    jsr RestoreSpeed
    xba
    phb
    pea EmulationReturn - 1
    sta InternalCxRomOff
    rtl
.endproc

;; Prints three blanks.
;; Out: X = 0
;; Entry:
;;   XBlanks = prints X blanks
.proc PrintTabBlanks
    ldx #3

    ;; Prints X blanks.
    ;; In: X = the count
    ;; Out: X = 0
    XBlanks:
    pea PrintXBlanks - 1
    bra CallBank0
.endproc

;; Prints a carriage return through the output hook.
.proc CallReturn
    lda #KEY_RETURN
    ; Falls into CallCharacterOut.
.endproc

;; Calls <Apple2gsMonitor:CharacterOut>, which prints a character through the output hook.
;; In: A = the character
.proc CallCharacterOut
    pea CharacterOut - 1
    bra CallBank0
.endproc

;; Calls <ScreenOut>, which prints a character on the screen.
;; In: A = the character
.proc CallScreenOut
    pea ScreenOut - 1
    bra CallBank0
.endproc

;; Goes back to the Monitor's command line, which keeps the saved registers, once the stack is as it was when it
;; called the firmware.
.proc GoToCommandLine
    pea KeepRegisters - 1
    bra CallBank0::Pushed
.endproc

;; Moves the cursor.
;; In: X = the column, Y = the line
.proc MoveCursor
    stx CursorColumn
    sty CV
    ; Falls into CallVerticalTab.
.endproc

;; Calls <VerticalTab>, which moves the cursor to its line.
.proc CallVerticalTab
    pea VerticalTab - 1
    bra CallBank0
.endproc

;; Calls the 80-column firmware's <Apple2gsFirmware:BasicInitialize>, or a card in slot 3 that takes its place.
;; In: A = the first character to print
.proc CallSlot3
    pea Slot3Entry - 1
    bra CallBank0
.endproc

;; Calls <Home>, which clears the window.
.proc CallHome
    pea Home - 1
    bra CallBank0
.endproc

;; Calls <Apple2gsMonitor:ResetScreenAndHooks>.
.proc CallResetScreen
    pea ResetScreenAndHooks - 1
    bra CallBank0
.endproc

;; Turns the 80-column firmware on (function $A2), for the character that <TURN_ON_80> waited for.
.proc TurnOn80
    lda #KEY_CONTROL_X
    jsr CallSlot3
    lda #0
    sta OutputState
    rts
.endproc
