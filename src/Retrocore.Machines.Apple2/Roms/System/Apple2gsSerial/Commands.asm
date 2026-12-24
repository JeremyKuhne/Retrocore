; retrocore: style=strict
;; The commands among the characters ($4B7D-$4E62), which start with the port's command character.
;;
;; IIGSFR87's chapter 5 has the commands: a letter, some after a number, or a letter with E or D for on and off.

;; Looks at a character that a program or the keyboard gives, and does the command that it ends.
;; In: A = the character
;; In: X = the port's page
;; Out: carry = clear when it was a command's, set when it is to be sent
;; Out: A = the character
;; Uses: Y
.proc ParseCharacter
    pha
    bit CommandState,x
    bmi InCommand
    ldy PortState,x
    bmi NotCommand
    eor CommandCharacter,x
    asl a
    bne NotCommand

    ; A command starts, with a question mark as the cursor.
    lda CursorCharacter
    sta PreviousCursor
    lda #COMMAND_CURSOR
    sta CursorCharacter
    jmp EndCommand::StartAnother

    ;; The character is to be sent.
    NotCommand:
    sec

    ;; Returns the character.
    Return:
    pla
    rts

    ;; Goes on with a command: an E or a D after its first letter, or anything else.
    InCommand:
    xba
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    xba
    and #CAPITAL_BITS
    pha
    lda CommandState,x
    bit #COMMAND_SECOND
    bne SecondLetter
    pla
    bra FirstLetter

    ;; Leaves blanks out.
    SecondLetter:
    pla
    pha
    cmp #' ' & CAPITAL_BITS
    bne LookAtSecond
    clc
    pla
    bra Return

    ;; Takes the first letter's number out of the state.
    LookAtSecond:
    lda CommandState,x
    pha
    and #COMMAND_LETTER
    sta CommandLetter,x
    pla
    and #<~(COMMAND_SECOND | COMMAND_LETTER)
    sta CommandState,x
    pla
    phx
    pha
    lda CommandLetter,x
    tax
    pla
    cmp #'E' & ASCII_BITS
    bne NotOn
    jmp TurnOn

    ;; Not E.
    NotOn:
    cmp #'D' & ASCII_BITS
    beq TurnOff

    ; Neither: with a return or the command character, L and B are commands of their own. The other letters are not, and
    ; the character typed is then looked at as one of its own, so the return becomes the command character.
    plx
    phx
    cmp CommandCharacter,x
    php
    pha
    lda CommandLetter,x
    tax
    pla
    plp
    beq Again
    cmp #Ascii::CR
    beq Alone

    ; Any other character ends the command, and is sent.
    plx
    lda PreviousCursor
    sta CursorCharacter
    asl CommandState,x
    lsr CommandState,x
    bra NotCommand

    ;; Another command starts after this one.
    Again:
    plx
    phx
    inc CommandState,x
    lda CommandLetter,x
    tax

    ;; Does the first letter's command.
    Alone:
    lda l:FIRMWARE_BANK + TwoLetterCommands,x
    bra FindCommand

    ;; A letter that E or D can follow, or a whole command.
    FirstLetter:
    phx
    ldx #TWO_LETTER_COMMANDS - 1

    ;; Looks for it among those with E or D.
    FindTwoLetter:
    cmp l:FIRMWARE_BANK + TwoLetterCommands,x
    beq EndCommand::WaitForSecond
    dex
    bpl FindTwoLetter

    ;; Looks for it among the commands that are one letter.
    FindCommand:
    ldx #ONE_LETTER_COMMANDS - 1

    ;; Compares one.
    CompareCommand:
    cmp l:FIRMWARE_BANK + OneLetterCommands,x
    bne NextCommand
    jmp EndCommand::RunCommand

    ;; Goes on to the one before.
    NextCommand:
    dex
    bpl CompareCommand

    ; No letter: a control character becomes the command character.
    plx
    pla
    pha
    and #ASCII_BITS
    cmp #' ' & ASCII_BITS
    bcs CheckDigit
    sta CommandCharacter,x

    ;; Adds a digit to the number: ten times the number and the digit. Anything else ends the command.
    CheckDigit:
    eor #'0' & ASCII_BITS
    cmp #10
    bcs EndCommand
    ldy #10

    ;; Adds the number once more.
    AddNumber:
    adc CommandNumber
    dey
    bne AddNumber
    pha
    lda #FLOW_NUMBER
    ora FlowModes,x
    sta FlowModes,x
    pla
    bra EndCommand::StoreNumber

    ;; LE is the command L, and LD the command K.
    LineFeed:
    lda #'L' & ASCII_BITS
    plp
    bcs FindCommand
    lda #'K' & ASCII_BITS
    bra FindCommand

    ;; Turns a mode on, with the carry set. The byte is the opcode of bcc, which is not taken: its operand is the clc.
    TurnOn:
    sec
    .byte BCC_OPCODE

    ;; Turns a mode off, with the carry clear.
    ;; In: X = the first letter's place in <TwoLetterCommands>
    TurnOff:
    clc
    php
    cpx #LETTER_LINE_FEEDS
    beq LineFeed
    cpx #LETTER_TABS
    bne NotTabs
    jmp SetTabs

    ;; Not A.
    NotTabs:
    cpx #LETTER_LINE_ENDS
    beq SetLineEnds
    cpx #LETTER_BUFFERS
    beq SetBuffers
    jmp SetLineMode
.endproc

;; Ends a command, or starts another when its state says so.
;; In: X = the port's page, the character on the stack
;; Out: carry = clear
;; Entry:
;;   StartAnother = starts a command
;;   StoreNumber = goes on with the command, with A as its number
.proc EndCommand
    lda CommandState,x
    lsr a
    bcs StartAnother
    lda PreviousCursor
    sta CursorCharacter

    ;; Keeps the carry as the bit that a command has started.
    KeepStarted:
    php
    asl CommandState,x
    plp
    ror CommandState,x
    pla
    rts

    ;; The first letter of a command that an E or a D follows. B after a number is a command of one letter.
    ;; In: A = the letter, X = its place in <TwoLetterCommands>
    WaitForSecond:
    cmp #'B' & ASCII_BITS
    bne StoreLetter
    txa
    plx
    phx
    pha
    lda FlowModes,x
    plx
    bit #FLOW_NUMBER
    bne RunCommand

    ;; Keeps the letter's place in the state.
    StoreLetter:
    txa
    plx
    ora CommandState,x
    ora #COMMAND_SECOND
    sta CommandState,x
    sec
    bra KeepStarted

    ;; Does a command of one letter, with the port's page and the character on the stack.
    ;; In: X = its place in <OneLetterCommands>
    RunCommand:
    lda #>(SetNumberedMode - 1)
    pha
    lda l:FIRMWARE_BANK + CommandRoutines,x
    pha
    rts

    ;; Starts a command.
    StartAnother:
    lda CommandState,x
    and #COMMAND_STARTED | COMMAND_TERMINAL
    sta CommandState,x
    lda FlowModes,x
    and #<~FLOW_NUMBER
    sta FlowModes,x
    lda #0

    ;; Keeps the number.
    StoreNumber:
    sta CommandNumber
    sec
    bra KeepStarted
.endproc

;; CE and CD: ends the lines that are full, or not.
;; In: S = the stack, with the carry's flags, the port's page and the character on it
.proc SetLineEnds
    plp
    plx
    lda #<~FLOW_LINE_END
    and FlowModes,x
    bcc Store
    ora #FLOW_LINE_END

    ;; Keeps the modes.
    Store:
    sta FlowModes,x
    jmp EndCommand
.endproc

;; XE, FE, ME and EE, and XD, FD, MD and ED: a bit of <LineModes>.
;; In: X = the first letter's place in <TwoLetterCommands>
;; In: S = the stack, with the carry's flags, the port's page and the character on it
.proc SetLineMode
    txa
    clc
    asl a
    adc #COMMAND_RETURN - 1
    tax
    plp
    bcs Set
    inx

    ;; Its bits are in <ModeMasks> and <ModeBits>.
    Set:
    jmp SetNumberedMode::SetMode
.endproc

;; BE and BD: uses buffers, or not.
;; In: S = the stack, with the carry's flags, the port's page and the character on it
.proc SetBuffers
    plp
    plx
    php
    sei
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    lda FlowModes,x
    and #<~FLOW_BUFFERED
    bcc Store
    ora #FLOW_BUFFERED

    ;; Keeps the modes.
    Store:
    sta FlowModes,x
    jsr StopInterrupts
    plp
    bcc End
    phx
    jsr PrepareQueues
    jsr EnableInterrupts
    plx

    ;; Ends the command.
    End:
    jmp SetNumberedMode::End

.if ROM_VERSION != 0
    ; Unused.
    .byte 0, 0, 0, 0
.endif
.endproc

;; Z: sends everything from now on, without ending lines.
;; In: S = the stack, with the port's page and the character on it, as for each command below
.proc IgnoreCommands
    plx
    stz LineLength,x
    lda #STATE_NO_COMMANDS
    ora PortState,x
    sta PortState,x
    bra SetNumberedMode::End
.endproc

;; N and the return, which take the line's length from the number, if it is not 0; then I, K, L and N, and what
;; <SetLineMode> has: a change of <LineModes>.
;; In: X = the command's place in <OneLetterCommands>, or in <ModeMasks>
;; Entry:
;;   SetMode = changes the modes only
;;   End = ends any command, with X = the port's page
.proc SetNumberedMode
    ply
    lda CommandNumber
    beq Change
    sta LineLength,y

    ; The opcode of beq, which is not taken after a number that is not 0: its operand is the ply.
    .byte BEQ_OPCODE

    ;; Takes the port's page.
    SetMode:
    ply

    ;; Changes the bits.
    Change:
    lda LineModes,y
    and l:FIRMWARE_BANK + ModeMasks,x
    ora l:FIRMWARE_BANK + ModeBits,x
    sta LineModes,y
    tyx

    ;; Ends the command.
    End:
    jmp EndCommand
.endproc

;; P: the parity, 0 none, 1 odd, 2 none and 3 even.
;; In: Y = the port's chip, as for the commands below
.proc SetParity
    lda CommandNumber
    tyx
    eor l:FormatControl,x
    and #SCC_PARITY

    ;; Changes the bits that A has set, and gives the chip its registers.
    ChangeFormat:
    eor l:FormatControl,x
    sta l:FormatControl,x

    ;; Gives the chip its registers.
    Program:
    plx
    phx
.if ROM_VERSION = 0
    jsr ProgramPort
.else
    jsr UpdatePort
.endif
    plx
    bra SetNumberedMode::End
.endproc

;; D: the bits of a character and the stop bits, by IIGSFR87's table 5-2.
.proc SetDataFormat
    lda CommandNumber
    pha
    and #%00000011
    eor #%00000011
    tax
    lda l:FIRMWARE_BANK + ReceiveBits,x
    tyx
    eor l:ReceiveControl,x
    and #SCC_RECEIVE_BITS
    eor l:ReceiveControl,x
    sta l:ReceiveControl,x
    lsr a
    eor l:TransmitControl,x
    and #SCC_SEND_BITS
    eor l:TransmitControl,x
    sta l:TransmitControl,x

    ; Two stop bits from 4 up.
    pla
    asl a
    tyx
    eor l:FormatControl,x
    and #SCC_TWO_STOP_BITS
    bra SetParity::ChangeFormat
.endproc

;; B after a number: the baud rate, by IIGSFR87's table 5-1. 0 is the Control Panel's.
.proc SetBaud
    lda CommandNumber
    bne Given
    jsr ReadBaudSetting

    ;; The number is the rate's.
    Given:
    jsr ReadBaudSetting::Store
    bra SetParity::Program
.endproc

;; S: sends a break of 233 milliseconds.
.proc SendBreak
    plx
    phx
    lda l:NetworkFlag,x
    bmi Return
    tyx
    lda l:TransmitControl,x
    pha
    ora #SCC_SEND_BREAK
    ldx #SCC_TRANSMIT
    jsr WriteRegister
    clc
    ldx #247

    ;; Waits, twice for each count of X.
    Wait:
    lda #243

    ;; Counts down.
    Count:
    dec a
    bne Count
    ror a
    eor #%10000000
    rol a
    bcs Wait
    dex
    bne Wait
    pla
    ldx #SCC_TRANSMIT
    jsr WriteRegister

    ;; Ends the command.
    Return:
    plx
    jmp SetNumberedMode::End
.endproc

;; Q: ends terminal mode, and T starts it.
.proc ChangeTerminalMode
    clc

    ; The opcode of bcs, which is not taken: its operand is the sec.
    .byte BCS_OPCODE

    ;; T.
    Start:
    sec
    plx
    jsr SetTerminalMode
    jmp EndCommand
.endproc

;; R: disconnects BASIC from the port, and gives back its buffers.
;;
;; The Control Panel's settings come back with the next start of the port, not here.
.proc ResetCommand
    plx
    phx
    lda InternalCxRomState
    pha
    sta InternalCxRomOn
    lda PortState,x
    and #STATE_BASIC
    beq HooksDone
    clc
    jsr SetTerminalMode

    ; The 80-column firmware's hooks when it is on, or else the Monitor's.
    lda Columns80State
    asl a
    jsr ResumeOutput
    bcs HooksDone
    jsr FarResetScreen
    lda #$FF
    sta PreviousCursor

    ;; Puts the slots' ROM area back.
    HooksDone:
    pla
    bmi FreeBuffers
    sta InternalCxRomOff

    ;; Ends the interrupts, and gives back the memory.
    FreeBuffers:
    plx
    phx
    lda FlowModes,x
    and #FLOW_BUFFERED
    beq SendBreak::Return
    jsr StopInterrupts
    plx
    phx
    jsr FreeQueues
    bra SendBreak::Return
.endproc

;; Starts terminal mode when BASIC reads from the port, or ends it.
;; In: X = the port's page
;; In: carry = set to start it, clear to end it
;; Uses: A, Y
.proc SetTerminalMode
    lda CommandState,x
    bit #COMMAND_TERMINAL
    bcc End
    bne Return
    cpx InputHookHigh
    bne Return
    ora #COMMAND_TERMINAL
    pha
    lda PreviousCursor
    sta CursorBeforeTerminal
    pla
    ldy #TERMINAL_CURSOR
    bra Store

    ;; Ends it, unless it has ended.
    End:
    beq Return
    and #<~COMMAND_TERMINAL
    pha
    lda CursorBeforeTerminal
    tay
    pla

    ;; Keeps the state, and shows the cursor in Y.
    Store:
    sta CommandState,x
    tya
    sta PreviousCursor
    sta CursorCharacter

    ;; Returns.
    Return:
    rts
.endproc

;; AE and AD: BASIC's column follows the line's, or not.
;; In: S = the stack, with the carry's flags, the port's page and the character on it
.proc SetTabs
    plp
    plx
    lda #<~STATE_TABS
    and PortState,x
    bcc Store
    ora #STATE_TABS

    ;; Keeps the state.
    Store:
    sta PortState,x
    jmp EndCommand
.endproc
