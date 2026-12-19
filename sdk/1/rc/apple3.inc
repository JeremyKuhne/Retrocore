; retrocore: style=strict
;; The portable macros' routines on the Apple III under SOS: .CONSOLE, through SOS calls
;;
;; `rc/6502.inc` includes it inside <Rc> on an Apple III target under `sos`. SOS's console driver owns the screen and
;; the keyboard, so the routines open .CONSOLE the first time one of them runs and write and read through it. The
;; console shows lowercase letters. A line is edited as the console driver edits one: the left arrow, Control-H,
;; rubs out, and Control-X starts the line again, until the line fills its room. Keys past the line's room are read
;; and dropped, unseen, until Return, except that a room of one character shows a second key before dropping it. The
;; console's automatic line feed is off, so <RC_NEWLINE> writes a Return and a line feed. SOS's TERMINATE call would
;; blank the screen, so <Exit> waits instead, as a bare program does.

;; SOS's call that sends a control code to a device, D_CONTROL.
DEVICE_CONTROL_CALL = $83

;; D_CONTROL's count of parameters.
DEVICE_CONTROL_COUNT = 3

;; SOS's call that gives a device's number from its name, GET_DEV_NUM.
DEVICE_NUMBER_CALL = $84

;; GET_DEV_NUM's count of parameters.
DEVICE_NUMBER_COUNT = 2

;; The console's D_CONTROL code that sets its echo flags.
CONTROL_ECHO = 11

;; The echo flag that shows the keys a READ takes.
ECHO_ON = $80

;; NEWLINE's mode that ends a READ at the new-line character.
NEWLINE_ON = $80

.section DATA

;; Whether <Open> has opened .CONSOLE: 0 until it has.
Opened:
    .byte 0

;; .CONSOLE's pathname: its length, then its name.
ConsoleName:
    .byte ConsoleNameEnd - ConsoleName - 1, ".CONSOLE"
ConsoleNameEnd:

;; OPEN's parameters for .CONSOLE.
OpenList:
    .byte OPEN_COUNT
    .word ConsoleName

;; The console's reference number, which OPEN gives.
OpenReference:
    .byte 0
    .word 0
    .byte 0

;; GET_DEV_NUM's parameters for .CONSOLE.
DeviceNumberList:
    .byte DEVICE_NUMBER_COUNT
    .word ConsoleName

;; The console's device number, which GET_DEV_NUM gives.
DeviceNumber:
    .byte 0

;; NEWLINE's parameters: a READ ends at the Return.
NewlineList:
    .byte NEWLINE_COUNT

;; The console's reference number, for NEWLINE.
NewlineReference:
    .byte 0
    .byte NEWLINE_ON, CONSOLE_RETURN

;; D_CONTROL's parameters for the echo flags in <EchoFlags>.
EchoList:
    .byte DEVICE_CONTROL_COUNT

;; The console's device number, for D_CONTROL.
EchoDevice:
    .byte 0
    .byte CONTROL_ECHO
    .word EchoFlags

;; The echo flags <EchoList> sets: <ECHO_ON>, or 0 for none.
EchoFlags:
    .byte 0

;; WRITE's parameters, for the characters at <Written>.
WriteList:
    .byte WRITE_COUNT

;; The console's reference number, for WRITE.
WriteReference:
    .byte 0
    .word Written

;; How many characters of <Written> WRITE writes.
WriteCount:
    .word 0

;; What <PutChar> writes: a character, or a Return and a line feed.
Written:
    .byte 0, CONSOLE_LINE_FEED

;; READ's parameters.
ReadList:
    .byte READ_COUNT

;; The console's reference number, for READ.
ReadReference:
    .byte 0

;; Where READ puts what it reads.
ReadBuffer:
    .word 0

;; How many characters READ may read.
ReadRequest:
    .word 0

;; How many characters READ read.
ReadCount:
    .word 0

.section BSS

;; A key <GetKey> reads, or <GetLine> drops.
Key:
    .res 1

.section CODE

;; Opens .CONSOLE the first time a routine runs, finds its device number and turns on its new-line mode. If it cannot
;; be opened, the program stops there, as it has nowhere to write.
;; Keeps: X, Y
.proc Open
    lda Opened
    bne Done
    stx SavedX
    sty SavedY
    SosCall OPEN_CALL, OpenList
    bne Failed
    SosCall DEVICE_NUMBER_CALL, DeviceNumberList
    bne Failed
    lda OpenReference
    sta NewlineReference
    sta WriteReference
    sta ReadReference
    lda DeviceNumber
    sta EchoDevice
    SosCall NEWLINE_CALL, NewlineList
    inc Opened
    ldx SavedX
    ldy SavedY

    Done:
    rts

    Failed:
    jmp Failed
.endproc

;; Writes a character through .CONSOLE; <RC_NEWLINE> writes a Return and a line feed.
;; In: A = the character, in ASCII
;; Keeps: A, X, Y
.proc PutChar
    pha
    jsr Open
    pla
    pha
    stx SavedX
    sty SavedY
    jsr WriteCharacter
    ldx SavedX
    ldy SavedY
    pla
    rts
.endproc

;; Writes a character through .CONSOLE, once it is open; <RC_NEWLINE> writes a Return and a line feed.
;; In: A = the character, in ASCII
.proc WriteCharacter
    sta Written
    ldx #1
    cmp #RC_NEWLINE
    bne Write
    inx

    Write:
    stx WriteCount
    SosCall WRITE_CALL, WriteList
    rts
.endproc

;; Sets the console's echo flags.
;; In: A = the flags, <ECHO_ON> or 0
.proc SetEcho
    sta EchoFlags
    SosCall DEVICE_CONTROL_CALL, EchoList
    rts
.endproc

;; Reads one key into <Key>, through .CONSOLE, with the echo as it is set.
;; Out: A = the key
.proc ReadKey
    lda #<Key
    sta ReadBuffer
    lda #>Key
    sta ReadBuffer + 1
    lda #1
    sta ReadRequest
    lda #0
    sta ReadRequest + 1
    SosCall READ_CALL, ReadList
    lda Key
    rts
.endproc

;; Waits for a key, without showing it.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for Return
;; Keeps: X, Y
.proc GetKey
    jsr Open
    stx SavedX
    sty SavedY
    lda #0
    jsr SetEcho
    jsr ReadKey
    pha
    lda #ECHO_ON
    jsr SetEcho
    pla
    ldx SavedX
    ldy SavedY
    rts
.endproc

;; Reads a line through the console driver's line editor straight into the program's buffer, then ends it with its 0
;; and starts a new line.
;; Out: A = the line's characters, without the 0
;; Keeps: X, Y
.proc GetLine
    jsr Open
    stx SavedX
    sty SavedY

    ; The line, up to its room: READ takes it as the user edits it, and ends at the Return. A READ of one byte takes
    ; no editing keys, so a room of one asks for two, the buffer's 0 included, and a second key shows, then is dropped.
    ldx #0
    lda LineRoom
    beq Full
    cmp #1
    bne AskForRoom
    lda #2

    ; Ask READ for the line.
    AskForRoom:
    sta ReadRequest
    lda #0
    sta ReadRequest + 1
    lda LineStore::Store + 1
    sta ReadBuffer
    lda LineStore::Store + 2
    sta ReadBuffer + 1
    SosCall READ_CALL, ReadList
    ldx ReadCount
    beq Full
    dex
    jsr LastCharacter
    cmp #CONSOLE_RETURN
    beq Ended
    ldx LineRoom

    ; The line has filled its room: the keys up to the Return are dropped, unseen.
    Full:
    stx LineCount
    lda #0
    jsr SetEcho

    NextDropped:
    jsr ReadKey
    cmp #CONSOLE_RETURN
    bne NextDropped
    lda #ECHO_ON
    jsr SetEcho
    ldx LineCount

    Ended:
    stx LineCount
    lda #RC_NEWLINE
    jsr WriteCharacter
    jsr EndLine
    ldx SavedX
    ldy SavedY
    rts
.endproc

;; Reads the character READ put last in the program's buffer.
;; In: X = its place in the buffer
;; Out: A = the character
;; Keeps: X, Y
.proc LastCharacter
    lda LineStore::Store + 1
    sta Address + 1
    lda LineStore::Store + 2
    sta Address + 2

    Address:
    lda $FFFF,x
    rts
.endproc

;; Clears the console's viewport and puts the cursor at its top left.
;; Keeps: X, Y
.proc Clear
    lda #CONSOLE_CLEAR
    jmp PutChar
.endproc

;; Waits for good, as SOS's TERMINATE would blank the screen; the Reset key, or the debugger, leaves it. It never
;; returns.
.proc Exit
    jmp Exit
.endproc
