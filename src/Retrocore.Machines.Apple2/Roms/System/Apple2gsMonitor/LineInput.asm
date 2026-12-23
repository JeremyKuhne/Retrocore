; retrocore: style=strict
;; The delay, the range pointers, keyboard input and line input ($FCA8-$FDA1).

;; Waits, for a time that A gives: 2.5 A*A + 13.5 A + 13 cycles of the slow speed, whatever the speed was.
;;
;; At $FCA8. The time is a minimum. The machine runs at the slow speed meanwhile.
;; In: A = the count, 0 for 256
;; Out: A = 0, carry = set; in ROM 00, set when the speed was fast
;; Keeps: X, Y
;; Also: WAIT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc Delay
    .assert * = $FCA8, "Delay must stay at $FCA8."
    .if ROM_VERSION = 0
    ; The count to the accumulator's high byte, and the fast speed's bit to the stack.
    xba
    lda SpeedRegister
    and #SPEED_FAST
    pha
    .else
    ; The count to the stack, and the speed to the accumulator's high byte.
    pha
    lda SpeedRegister
    xba
    lda #SPEED_FAST
    .endif
    trb SpeedRegister
    bra CountDown
.endproc

;; Steps A4 and then A1 to the next address, and compares A1 with A2 before the step.
;;
;; At $FCB4.
;; Out: carry = set when A1 was at A2 or past it
;; Keeps: X, Y
;; Also: NXTA4 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc NextInRangeAndTarget
    .assert * = $FCB4, "NextInRangeAndTarget must stay at $FCB4."
    inc Address4
    bne NextInRange
    inc Address4High
    ; Falls into NextInRange.
.endproc

;; Steps A1 to the next address, and compares it with A2 before the step.
;;
;; At $FCBA.
;; Out: carry = set when A1 was at A2 or past it
;; Keeps: X, Y
;; Also: NXTA1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc NextInRange
    .assert * = $FCBA, "NextInRange must stay at $FCBA."
    lda Address1
    cmp Address2
    lda Address1High
    sbc Address2High
    inc Address1
    bne Done
    inc Address1High

    ;; Also: RTS4B (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Done:
    rts
.endproc

;; Does nothing: the earlier Monitors' cassette header, which the Apple IIgs has no cassette for.
;;
;; At $FCC9.
;; Keeps: A, X, Y
;; Also: HEADR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc WriteCassetteHeader
    .assert * = $FCC9, "WriteCassetteHeader must stay at $FCC9."
    rts
.endproc

;; What makes a lowercase letter a capital: its bit 5 cleared.
UPPERCASE_MASK = $DF

;; Gets the next character of the input line, with lowercase letters made capitals.
;; In: Y = the index in <InputBuffer>
;; Out: A = the character, Y = the index after it
;; Keeps: X
;; Also: UPMON (IIETRM85)
.proc NextInputCharacter
    lda InputBuffer,y
    iny
    cmp #'a'
    bcc Done
    cmp #'z' + 1
    bcs Done
    and #UPPERCASE_MASK
    Done:
    rts
.endproc

;; The rest of <Delay>: counts down, then puts the speed back.
;;
;; In ROM 00 the count comes in the accumulator's high byte and the fast speed's bit on the stack. In the others the
;; count comes on the stack and the speed to put back in the accumulator's high byte.
.proc CountDown
    .if ROM_VERSION = 0
    xba
    .else
    pla
    .endif
    sec

    ;; Waits for the rest of A's count.
    ;; Also: WAIT2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Outer:
    pha

    ;; Counts A down.
    ;; Also: WAIT3 (A2RM78, IIEROM82, IIETRM85)
    Inner:
    sbc #1
    bne Inner
    pla
    sbc #1
    bne Outer
    .if ROM_VERSION = 0
    ; asl leaves A = 0, and the carry set when Delay found the fast speed.
    pla
    tsb SpeedRegister
    asl a
    .else
    xba
    sta SpeedRegister
    xba
    .endif
    rts
.endproc

;; Takes a character that <ScreenOutDirect> has, when <OutputState> asks for it: turns 80 columns on, or makes the
;; character the cursor. Otherwise it goes on in <ScreenOutDirect::Checked>.
;;
;; The character comes in the accumulator's high byte.
.proc CheckOutputState
    lda OutputState
    asl a
    bmi TurnOn80
    xba
    bcc Print

    ; Bit 7: the character is the cursor from now on.
    sta CursorCharacter
    lda #CURSOR_TAKEN
    bra SetOutputState::Store

    ;; Prints the character.
    Print:
    cmp #' '
    jmp ScreenOutDirect::Checked
.endproc

; Escape: reading its keys.
.scope Escape continued

;; Reads a key, then has the firmware translate it as an escape-mode key.
;;
;; At $FD02.
;; Out: A = the key
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
;; Also: RDESC (IIEROM82, IIETRM85)
.proc ReadEscapeKey
    jsr ReadKey
    ldy #FIRMWARE_ESCAPE_KEY

    ;; Goes to the firmware function in Y; <KeyboardIn> branches here too.
    ToFirmware:
    bra PrintPcAndDecode::ToFirmware
.endproc

;; Reads a key with the 80-column firmware taking escape sequences: clearing <ExpansionRomSlot>'s bit 7 tells it to.
;; Out: A = the key
.proc ReadKeyAllowEscape
    lsr ExpansionRomSlot
    ; Falls into ReadKey.
.endproc

.endscope

;; Reads a key through the input hook, <InputHook>, with the cursor shown.
;;
;; At $FD0C.
;; Out: A = the key, with its high bit set
;; Keeps: X
;; Entry:
;;   NoCursor = reads the key without showing the cursor first
;; Also: RDKEY (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ReadKey
    .assert * = $FD0C, "ReadKey must stay at $FD0C."
    ldy #FIRMWARE_READ_KEY
    bne ShowCursorAndRead

    ;; Reads a key through the input hook, without showing the cursor first. The Firmware Reference calls it FD10.
    ;;
    ;; At $FD10.
    ;; Out: A = the key, with its high bit set
    ;; Keeps: X
    NoCursor:
    .assert * = $FD10, "ReadKey::NoCursor must stay at $FD10."
    bra ReadKeyFromHook
.endproc

;; Turns the 80-column firmware on.
;; Out: OutputState = 0
.proc TurnOn80
    ldy #FIRMWARE_TURN_ON_80
    bra PrintPcAndDecode::ToFirmware
.endproc
    ; Unused.
    .byte $00, $00

;; Reads a key through the input hook, <InputHook>.
;;
;; At $FD18.
;; Out: A = the key, with its high bit set
;; Keeps: X
;; Also: RDKEY1 (IIGSFR87)
.proc ReadKeyFromHook
    .assert * = $FD18, "ReadKeyFromHook must stay at $FD18."
    jmp (InputHook)
.endproc

;; The keyboard's input routine, the input hook's default: waits for a key, from the Event Manager when it runs, then
;; clears the strobe.
;;
;; At $FD1B.
;; Out: A = the key, with its high bit set
;; Keeps: X
;; Also: KEYIN (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc KeyboardIn
    .assert * = $FD1B, "KeyboardIn must stay at $FD1B."
    ldy #FIRMWARE_KEYBOARD_IN
    bra Escape::ReadEscapeKey::ToFirmware
.endproc

;; The rest of <ReadKey>: runs the firmware function in Y, which shows the cursor in 40 columns, then reads the
;; key.
;; In: Y = the function's number
.proc ShowCursorAndRead
    jsr CallFirmware
    bra ReadKey::NoCursor
.endproc

;; The position in <InputBuffer> from which each character typed rings the bell: 248, eight before the buffer's end.
INPUT_WARNING = $F8

;; The parts of <GetLine> that handle a character once it is in the buffer: echoing it, its editing keys, and cancelling
;; the line.
.scope LineInput

;; Looks at a character after its echo: one that became the cursor is taken out of the line again.
;; In: A = the character, X = its position in <InputBuffer>
.proc CheckEcho
    jsr CheckCursorTaken
    bcs GetLine::NextCharacter
    cmp #KEY_BACKSPACE
    bra EditingKeys
    ; Unused.
    .byte $00, $00
.endproc

.endscope

; Escape: the escape-mode loop.
.scope Escape continued

;; Escape mode: reads and performs escape commands, then reads the next character.
;;
;; At $FD2F.
;; Also: ESC (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Sequence
    .assert * = $FD2F, "Escape::Sequence must stay at $FD2F."
    jsr ReadEscapeKey
    jsr NextKey
    ; Falls into ReadCharacter.
.endproc

.endscope

;; Reads a character, performing escape sequences (cursor moves) instead of returning them.
;;
;; At $FD35.
;; Out: A = the character
;; Keeps: X
;; Also: RDCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ReadCharacter
    .assert * = $FD35, "ReadCharacter must stay at $FD35."
    jsr Escape::ReadKeyAllowEscape
    cmp #KEY_ESCAPE
    beq Escape::Sequence
    rts
.endproc

;; Runs the user's interrupt handler, through <UserIrqVector>. The firmware's interrupt code jumps here.
;;
;; At $FD3D.
;; Also: IRQUSER (IIETRM85)
.proc CallUserIrq
    .assert * = $FD3D, "CallUserIrq must stay at $FD3D, where the firmware jumps."
    jmp (UserIrqVector)
.endproc

; LineInput: the characters of the line.
.scope LineInput continued

;; Control-U in 80 columns: has the firmware get the character under the cursor, stores it in the line, then echoes it.
;; In: X = the position in <InputBuffer>
;; Also: PICKFIX (IIETRM85)
.proc PickUnderCursor
    ldy #FIRMWARE_CHARACTER_UNDER_CURSOR
    jsr CallFirmware
    ldy CursorColumn
    sta InputBuffer,x
    ; Falls into Echo.
.endproc

;; Echoes a character typed into the line, other than Return, then performs the backspace key and Control-X, and rings
;; the bell near the buffer's end. The 256th character cancels the line.
;; In: X = the character's position in <InputBuffer>, A = the character
;; Also: NOTCR (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Echo
    jsr CharacterOut
    lda InputBuffer,x
    bra CheckEcho
.endproc

;; Performs the backspace key and Control-X; any other character stays in the line.
;; In: A = the character, X = its position in <InputBuffer>, zero = set for the backspace key
.proc EditingKeys
    beq GetLine::TakeBack
    cmp #KEY_CONTROL_X
    beq Cancel

    ; The bell from INPUT_WARNING on.
    cpx #INPUT_WARNING
    bcc Next
    jsr Beep

    ;; Goes on with the next position; past the buffer's end, falls into <LineInput::Cancel>.
    ;; Also: NOTCR1 (A2RM79, IIETRM85)
    Next:
    inx
    bne GetLine::NextCharacter
    ; Falls into Cancel.
.endproc

;; Cancels the input line: prints a backslash and starts again on a new line.
;; Also: CANCEL (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Cancel
    lda #'\'
    jsr CharacterOut
    ; Falls into GetLineAfterReturn.
.endproc

.endscope

;; Prints a Return, then reads a line as <GetLine> does.
;;
;; At $FD67.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Also: GETLNZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc GetLineAfterReturn
    .assert * = $FD67, "GetLineAfterReturn must stay at $FD67."
    jsr PrintReturn
    ; Falls into GetLine.
.endproc

;; Reads a line into <InputBuffer> after printing the prompt character in <PromptCharacter>.
;;
;; At $FD6A. Backspace and Delete take back a character, Control-X cancels the line, and the right arrow (Control-U)
;; takes the character under the cursor.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Entry:
;;   Prompt = reads a line after printing A
;;   NoPrompt = reads a line without printing the prompt
;;   TakeBack = takes back a character; at the line's start, starts the line again
;;   NextCharacter = reads the next character; Control-U takes the one under the cursor
;; Also: GETLN (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc GetLine
    .assert * = $FD6A, "GetLine must stay at $FD6A."
    lda PromptCharacter

    ;; Reads a line after printing A as the prompt.
    ;;
    ;; At $FD6C. A cancelled line starts again with the prompt in <PromptCharacter>.
    ;; In: A = the prompt
    ;; Out: X = the line's length, InputBuffer,X = the Return that ends it
    ;; Also: GETLN0 (IIGSFR87)
    Prompt:
    .assert * = $FD6C, "GetLine::Prompt must stay at $FD6C."
    jsr CharacterOut

    ;; Reads a line without printing the prompt.
    ;;
    ;; At $FD6F.
    ;; Out: X = the line's length, InputBuffer,X = the Return that ends it
    ;; Also: GETLN1 (A2RM79, IIETRM85, IIGSFR87)
    NoPrompt:
    .assert * = $FD6F, "GetLine::NoPrompt must stay at $FD6F."
    ldx #1

    ;; Takes back a character; at the line's start, starts the line again.
    ;; Also: BCKSPC (A2RM78, A2RM79, IIEROM82, IIETRM85)
    TakeBack:
    txa
    beq GetLineAfterReturn
    dex

    ;; Reads the next character; Control-U takes the one under the cursor.
    ;; Also: NXTCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85)
    NextCharacter:
    jsr ReadCharacter
    cmp #KEY_RIGHT_ARROW
    bne Store
    lda (TextBase),y
    bit Columns80State
    bmi LineInput::PickUnderCursor
    ; Unused.
    nop

    ;; Stores the character in the line, and echoes it unless it is a Return.
    ;; Also: ADDINP (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Store:
    jsr StoreInputCharacter
    cmp #KEY_RETURN
    bne LineInput::Echo
    ; Falls into ClearAndPrintReturn.
.endproc

;; Clears the rest of the line, then prints a Return.
;;
;; At $FD8B.
;; Out: A = a Return
;; Keeps: X
;; Also: CROUT1 (A2RM79, IIETRM85, IIGSFR87)
.proc ClearAndPrintReturn
    .assert * = $FD8B, "ClearAndPrintReturn must stay at $FD8B."
    jsr ClearToEndOfLine
    ; Falls into PrintReturn.
.endproc

;; Prints a Return.
;;
;; At $FD8E.
;; Out: A = a Return
;; Keeps: X, Y
;; Also: CROUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc PrintReturn
    .assert * = $FD8E, "PrintReturn must stay at $FD8E."
    lda #KEY_RETURN
    bra CharacterOut
.endproc

;; Prints a Return, then <Address1>/<Address1High> as "AAAA:".
;;
;; At $FD92.
;; Out: Y = 0, A = a colon
;; Uses: X
;; Entry:
;;   YX = prints a Return, then YX
;; Also: PRA1 (A2RM78, A2RM79, IIEROM82, IIGSFR87)
.proc PrintAddress
    .assert * = $FD92, "PrintAddress must stay at $FD92."
    ldy Address1High
    ldx Address1

    ;; Prints a Return, then YX as "AAAA:".
    ;; In: Y = the address's high byte, X = its low byte
    ;; Out: Y = 0, A = a colon
    ;; Uses: X
    ;; Also: PRYX2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    YX:
    .assert * = $FD96, "PrintAddress::YX must stay at $FD96."
    jsr PrintReturn
    jsr PrintYX
    ldy #0
    lda #':'
    bra CharacterOut
.endproc
