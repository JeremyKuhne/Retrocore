; retrocore: style=strict
;; The serial firmware's entries ($4800-$4964), and BASIC's output and input with terminal mode.

;; The entries for the slots' ROMs, after ROM 00 slot 7's among them, and the last for the network's firmware alone, in
;; native mode with 8-bit registers.
;;
;; At $FF4800 in ROM 01, and at $FF0000 in ROM 03. They return far. Each one's routine says what it takes.
.proc SerialEntries

    ;; BASIC's three entries: <BasicPort>.
    Basic:
    jmp BasicPort

    ;; Pascal's four entries: <PascalPort>.
    Pascal:
    jmp PascalPort

    ;; The extended interface: <ExtendedCall>.
    Extended:
    jmp ExtendedCall

    ;; The characters for the network to print: <TakeQueued>.
    Take:
    jmp TakeQueued

.endproc

;; Prints or reads a character for BASIC, which `PR#1`, `IN#1`, `PR#2` and `IN#2` connect to the port.
;;
;; The first call starts the port, unless one did since the last character, reset or change in the Control Panel, and
;; puts the port's own entries in BASIC's hooks.
;; In: A = the character to print, or the one under the cursor
;; In: X = the port's page
;; In: overflow = set at the entry that `PR#` and `IN#` leave in the hook
;; In: carry = at the other two entries, set for input and clear for output
;; Out: A = the character read, or the one printed
;; Keeps: Y
.proc BasicPort
    phy
    pha
    stx ExpansionRomSlot
    jsr NoteBasicCall

    ; The port's flag is not 0 after a start, and 0 after a character, a reset or a change in the Control
    ; Panel.
    lda l:PrinterPortFlag - PORT_BASE,x
    php
    lda #$FF
    bvs Store
    inc a

    ;; Keeps the flag.
    Store:
    sta l:PrinterPortFlag - PORT_BASE,x
    plp
    bvc Go
    bne Connect
    jsr StartPort

    ;; Finds out which hook the call came through, and points it at the entry for the characters after this one.
    Connect:
    cpx OutputHookHigh
    bne ConnectInput
    lda #BASIC_OUTPUT_ENTRY
    cmp OutputHook
    beq ConnectInput
    sta OutputHook

    ;; Output.
    Output:
    clc
    bra Go

    ;; The output hook is another device's, or points at the port already, so the call is for input.
    ConnectInput:
    cpx InputHookHigh
    bne Output
    lda #BASIC_INPUT_ENTRY
    sta InputHook

    ;; Carry set is input.
    Go:
    bcs SerialInput
    jmp SerialOutput
.endproc

;; Reads a character for BASIC from the port or, unless it is turned off, the keyboard, or runs terminal mode until a
;; character ends it.
;; In: A, Y = on the stack, from <BasicPort>
;; Out: A = the character
.proc SerialInput

    ; Puts the character under the cursor back in 40 columns.
    pla
    bit Columns80State
    bmi InternalRom
    ldy CursorColumn
    sta (TextBase),y

    ;; The 80-column firmware has to be there: turns the internal ROM on in the slots' ROM area.
    InternalRom:
    xba
    lda InternalCxRomState
    pha
    sta InternalCxRomOn
    xba
    bra ShowTheCursor

    ;; A key that is no command: input ends with it, or terminal mode sends it.
    KeyRead:
    bit CommandState,x
    bvc Return
    jsr SendCharacter::Echoed
    bra ShowTheCursor

    ;; Looks for a key.
    LookForKey:
    pla
    jsr WaitWithCursor
    bpl Wait
    jsr ParseCharacter
    bcs KeyRead

    ; Q and R end the input with Control-X, which has BASIC start the line again.
    and #CAPITAL_BITS
    cmp #'Q' & ASCII_BITS
    beq CancelLine
    cmp #'R' & ASCII_BITS
    bne ShowTheCursor

    ;; Returns Control-X.
    CancelLine:
    lda #Ascii::CAN | $80

    ;; Puts the slots' ROM area back, and returns with A.
    Return:
    ply
    bmi KeepY
    sta InternalCxRomOff

    ;; The Y that BASIC had.
    KeepY:
    ply
    rtl

    ;; A Control-R came through the port: ends terminal mode.
    EndTerminal:
    clc

    ;; Carry set starts terminal mode, and clear ends it.
    ChangeTerminal:
    jsr SetTerminalMode

    ;; Shows the cursor.
    ShowTheCursor:
    jsr ShowCursor

    ;; Keeps the character under the cursor.
    Wait:
    pha

    ;; Looks for a character, and for a key while the keyboard is on.
    Look:
    jsr ReceiveCharacter
    bcs Received
    lda LineModes,x
    and #LINE_NO_KEYBOARD
    beq LookForKey
    bra Look

    ;; Puts the character under the cursor back.
    Received:
    tay
    pla
    phy
    jsr StoreCharacter
    pla

    ; While the port has a command character, Control-Q and Delete are left out, and Control-R and Control-T from the
    ; other end change terminal mode.
    ldy CommandCharacter,x
    beq Take
    ora #%10000000
    cmp #KEY_XON
    beq ShowTheCursor
    cmp #Ascii::DEL | $80
    beq ShowTheCursor
    cmp #Ascii::DC2 | $80
    beq EndTerminal
    cmp #Ascii::DC4 | $80
    beq ChangeTerminal

    ;; Returns it, or prints it in terminal mode.
    Take:
    bit CommandState,x
    bvc Return
    jsr FarCharacterOut
    bra ShowTheCursor
.endproc

;; Prints a character for BASIC: moves to BASIC's column first, ends a line that is full, and leaves BASIC's column
;; where the modes ask for it.
;; In: A, Y = on the stack, from <BasicPort>
;; Out: A = the character
.proc SerialOutput
    lda LineModes,x
    asl a
    ply
    phy
    lda PortState,x
    bit #STATE_NO_COMMANDS
    bne Send
    lda LineLength,x
    php
    lda CursorColumn
    plp
    bcs Echoing
    beq CheckColumn
    cmp LineLength,x
    bcc CheckColumn

    ; BASIC's column is past the line's end: goes on from the line's own.
    lda LineColumn,x

    ;; BASIC's column behind the line's may be a comma's: 8 or 16 are columns of the next field.
    CheckColumn:
    cmp LineColumn,x
    bcs SetColumn
    cmp #8
    beq Comma
    cmp #16
    bne EndLine

    ;; The field's start after the line's column.
    Comma:
    ora #%11110000
    and LineColumn,x
    clc
    adc CursorColumn

    ;; Keeps the column.
    SetColumn:
    sta CursorColumn
    bra EndLine

    ;; With the screen showing what is sent, BASIC's column is the screen's.
    Echoing:
    cmp WindowWidth
    bcc EndLine
    stz CursorColumn

    ;; Sends a return at the end of a full line, with the character's bit 7, or, after a blank, bit 7 of the Y that
    ;; sending it left.
    EndLine:
    lda FlowModes,x
    bit #FLOW_LINE_END
    beq MoveToColumn
    lda LineLength,x
    beq MoveToColumn
    lda LineColumn,x
    cmp LineLength,x
    bcc MoveToColumn
    lda #Ascii::CR << 1
    cpy #%10000000
    ror a
    jsr SendCharacter::Send

    ;; Sends blanks up to BASIC's column.
    MoveToColumn:
    ply
    phy
    lda LineColumn,x
    cmp CursorColumn
    bcs Send
    lda #(' ' & ASCII_BITS) << 1
    cpy #%10000000
    ror a
    jsr SendCharacter::Send
    bra EndLine

    ;; Sends the character, or takes it as a part of a command.
    Send:
    tya
    jsr SendCharacter
    bit LineModes,x
    bmi Return

    ; Within 8 characters of the line's end, BASIC's column is as near the window's end, so that BASIC ends the line.
    lda LineLength,x
    beq Tabs
    sec
    lda LineColumn,x
    sbc LineLength,x
    cmp #<-8
    bcc Tabs
    clc
    adc WindowWidth
    bra StoreColumn

    ;; Else it is the line's with tabs on, and 0 without.
    Tabs:
    lda PortState,x
    and #STATE_TABS
    beq StoreColumn
    lda LineColumn,x

    ;; Sets BASIC's column, and after ROM 00 the 80-column firmware's.
    StoreColumn:
    sta CursorColumn
.if ROM_VERSION != 0
    bit Columns80State
    bpl Return
    sta EightyColumns::CursorColumn
.endif

    ;; Returns far, with the character.
    Return:
    pla
    ply
    rtl
.endproc
