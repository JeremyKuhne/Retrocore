; retrocore: style=strict
;; The commands
;;
;; A command is the command character, an optional number, a letter and, for some, a word more, up to a carriage return:
;; Control-I 80N, or Control-A 14 BAUD and return. <Commands::Continue> takes one character at a time, whether a program
;; prints them or a person types them, and <CommandState> keeps its place.

; An entry's modes and what follows it.

;; A command's modes: the printer mode has it. It is bit 7, for a BIT.
FOR_PRINTER = $80

;; A command's modes: communications mode has it. It is bit 6, for a BIT.
FOR_COMMUNICATIONS = $40

;; A command's modes: it works when Pascal calls too.
FOR_PASCAL = $20

;; A command's modes: it works in every one.
FOR_ALL = FOR_PRINTER | FOR_COMMUNICATIONS | FOR_PASCAL

;; A command runs as soon as its letter comes. Without this, its last byte goes in <Parameter>.
RUN_NOW = $10

;; One command, three bytes: its letter, where it works and what the state becomes, and its last byte.
;; Parameters:
;;   letter = the letter
;;   flags = the modes that have it (FOR_*), <RUN_NOW>, and the next state (STATE_*)
;;   last = the low byte of its routine's address less 1, for an RTS, or the <Modes> bit it turns on or off
.macro Command letter, flags, last
    .byte letter
    .byte flags
    .byte last
.endmacro

;; The low byte of a command routine's address, less 1, as the RTS that calls it takes it.
;; Parameters:
;;   routine = the routine, in page <COMMAND_PAGE>
.define ROUTINE(routine) .lobyte(routine - 1)

;; The page all the commands' routines start in.
COMMAND_PAGE = $CD

;; The page all of <Commands::States>' routines start in.
STATE_PAGE = $CE

;; The commands without a number, ending with a 0.
;; Also: CMDTBL (SSCM81)
CommandTable:
    Command 'B', FOR_COMMUNICATIONS | FOR_PASCAL | STATE_RUN_AT_RETURN, ROUTINE(Commands::SendBreak)
    Command 'T', FOR_COMMUNICATIONS | STATE_RUN_AT_RETURN, ROUTINE(Commands::EnterTerminal)
    ; C makes the card end long lines itself: its flag is the bit of CommandState that terminal mode has.
    Command 'C', FOR_PRINTER | STATE_RUN_AT_RETURN, ROUTINE(Commands::EnterTerminal)
    Command 'Q', FOR_COMMUNICATIONS | STATE_RUN_AT_RETURN, ROUTINE(Commands::QuitTerminal)
    Command 'R', FOR_PRINTER | FOR_COMMUNICATIONS | STATE_RUN_AT_RETURN, ROUTINE(Commands::ResetCard)
    Command 'Z', FOR_ALL | STATE_RUN_AT_RETURN, ROUTINE(Commands::IgnoreCommands)
    Command 'I', FOR_PRINTER | RUN_NOW | STATE_IDLE, ROUTINE(Commands::EchoToScreen)
    Command 'K', FOR_PRINTER | RUN_NOW | STATE_IDLE, ROUTINE(Commands::DropFeeds)
    ; These take E or D after a space, to enable or disable.
    Command 'E', FOR_COMMUNICATIONS | STATE_SKIP_WORD, MODE_ECHO
    Command 'F', FOR_ALL | STATE_SKIP_WORD, MODE_KEYBOARD
    Command 'L', FOR_ALL | STATE_SKIP_WORD, MODE_ADD_FEEDS
    Command 'X', FOR_ALL | STATE_SKIP_WORD, MODE_XOFF
    Command 'T', FOR_PRINTER | STATE_SKIP_WORD, MODE_TABS
    Command 'S', FOR_COMMUNICATIONS | STATE_SKIP_WORD, MODE_SHIFT
    Command 'M', FOR_ALL | STATE_SKIP_WORD, MODE_DISCARD_FEEDS
    .byte 0

;; The commands with a number before the letter, ending with a 0.
;; Also: CMDTBL1 (SSCM81)
NumberCommandTable:
    Command 'B', FOR_ALL | RUN_NOW | STATE_SKIP_LINE, ROUTINE(Commands::SetBaud)
    Command 'P', FOR_ALL | RUN_NOW | STATE_SKIP_LINE, ROUTINE(Commands::SetParity)
    Command 'D', FOR_ALL | RUN_NOW | STATE_SKIP_LINE, ROUTINE(Commands::SetFormat)
    Command 'F', FOR_ALL | RUN_NOW | STATE_SKIP_LINE, ROUTINE(Commands::SetPageDelay)
    Command 'L', FOR_ALL | RUN_NOW | STATE_SKIP_LINE, ROUTINE(Commands::SetFeedDelay)
    Command 'C', FOR_ALL | RUN_NOW | STATE_SKIP_LINE, ROUTINE(Commands::SetReturnDelay)
    Command 'T', FOR_PRINTER | FOR_COMMUNICATIONS | RUN_NOW | STATE_SKIP_LINE, ROUTINE(Commands::SetLetters)
    Command 'N', FOR_PRINTER | RUN_NOW | STATE_IDLE, ROUTINE(Commands::SetWidth)
    Command 'S', FOR_COMMUNICATIONS | RUN_NOW | STATE_SKIP_LINE, ROUTINE(Commands::SetScreenSlot)
    .byte 0

.assert .hibyte(*) = COMMAND_PAGE, "The commands' routines start in one page."

;; The commands' routines, and what runs them.
;;
;; A routine that runs at once has the command's number in A, X = $Cn and Y = $n0. One that waits for the carriage
;; return has X = $Cn and Y = $n0.
.scope Commands

;; Chooses how letters show: `nT`, 0 to 3.
;; In: X = $Cn, Parameter = the option
;; Also: TRANCMD (SSCM81)
.proc SetLetters
    lda #.lobyte(~OPTIONS_LETTERS)
    ldy #7
    bne SetPageDelay::Store         ; Always.
.endproc

;; Chooses the delay after a carriage return: `nC`, 0 to 3.
;; In: X = $Cn, Parameter = the delay
;; Also: CRCMD (SSCM81)
.proc SetReturnDelay
    lda #.lobyte(~OPTIONS_RETURN_DELAY)
    ldy #5
    bne SetPageDelay::Store         ; Always.
.endproc

;; Chooses the delay after a line feed: `nL`, 0 to 3.
;; In: X = $Cn, Parameter = the delay
;; Also: LFCMD (SSCM81)
.proc SetFeedDelay
    lda #.lobyte(~OPTIONS_FEED_DELAY)
    ldy #3
    bne SetPageDelay::Store         ; Always.
.endproc

;; Chooses the delay after a form feed: `nF`, 0 to 3.
;; In: X = $Cn, Parameter = the delay
;; Entry:
;;   Store = stores any two bits of <Options>, with A as the bits to keep and Y as the bits' place plus 1
;; Also: FFCMD (SSCM81)
.proc SetPageDelay
    lda #.lobyte(~OPTIONS_PAGE_DELAY)
    ldy #1

    ;; Also: DELAYSET (SSCM81)
    Store:
    and Options,x
    sta NewBits
    lda Parameter,x
    and #OPTION_MASK

    ; The first of Y's shifts left only undoes this one right.
    clc
    ror a

    ;; Also: ROTATE (SSCM81)
    Shift:
    rol a
    dey
    bne Shift
    ora NewBits
    sta Options,x
    rts
.endproc

;; Shows characters through the card in another slot, or on the Apple's screen for slot 0: `nS`.
;;
;; Naming this card's own slot does nothing.
;; In: A = the slot, X = $Cn
;; Also: SSLOTCMD (SSCM81)
.proc SetScreenSlot
    and #7
    asl a
    asl a
    asl a
    sta NewBits
    asl a
    cmp SlotOffset
    beq Done
    lda CommandState,x
    and #.lobyte(~SCREEN_SLOT)
    ora NewBits
    sta CommandState,x

    ; The first character goes to the start of that card's page, as PR# does.
    lda #0
    sta ScreenEntry,x

    ;; Also: SSLOTCMD1 (SSCM81)
    Done:
    rts
.endproc

;; Sets the baud rate: `nB`, a 6551 rate, 1 to 15, or 0 for the switches'.
;; In: A = the rate, Y = $n0
;; Keeps: X, Y
;; Entry:
;;   FromSwitches = sets the switches' rate
;;   StoreControl = stores in the register at <SerialControl> `,y`, with A as the bits to keep and <NewBits> the rest
;; Also: BAUDCMD (SSCM81)
.proc SetBaud
    and #$0F
    bne Store

    ;; Also: BAUDCMD1 (SSCM81)
    FromSwitches:
    lda Switches1,y
    lsr a
    lsr a
    lsr a
    lsr a

    ;; Also: BAUDCMD2 (SSCM81)
    Store:
    ora #CONTROL_INTERNAL_CLOCK
    sta NewBits
    lda #CONTROL_FORMAT

    ;; Also: CTLREGSET (SSCM81)
    StoreControl:
    sta KeptBits
    lda SerialControl,y
    and KeptBits
    ora NewBits
    sta SerialControl,y
    rts
.endproc

;; Sets the parity: `nP`, 0 to 7, the command register's bits 7-5.
;; In: A = the parity, Y = $n0
;; Keeps: X
;; Also: PARITYCMD (SSCM81)
.proc SetParity
    ; One less in Y makes what follows store in the command register.
    .assert SerialCommand = SerialControl - 1, "SetParity reaches the command register as the control register less 1."
    dey
    ; Falls into SetFormat.
.endproc

;; Sets the data format: `nD`, 0 to 7, the control register's bits 7-5: the stop bits and the word length.
;; In: A = the format, Y = $n0
;; Keeps: X, Y
;; Entry:
;;   Store = has the format in A's bits 7-5 already
;; Also: DATACMD (SSCM81)
.proc SetFormat
    asl a
    asl a
    asl a
    asl a
    asl a

    ;; Also: DATACMD1 (SSCM81)
    Store:
    sta NewBits
    lda #CONTROL_CLOCK
    bne SetBaud::StoreControl       ; Always.
.endproc

;; Turns terminal mode on: `T`. In the printer mode, where `C` runs it, ends long lines with a carriage return.
;; In: X = $Cn
;; Keeps: X, Y
;; Also: TERMCMD (SSCM81)
.proc EnterTerminal
    ; Shift the flag out, and a 1 in.
    asl CommandState,x
    sec
    bcs QuitTerminal::Store         ; Always.
.endproc

;; Turns the card off: `R`. BASIC goes back to the screen and keyboard, and the 6551 drops its lines.
;; In: X = $Cn, Y = $n0
;; Out: X = $Cn
;; Also: RESETCMD (SSCM81)
.proc ResetCard
    sta SerialStatus,y
    jsr SetScreen
    jsr SetKeyboard
    ldx ExpansionRomSlot
    ; Falls into QuitTerminal.
.endproc

;; Turns terminal mode off: `Q`.
;; In: X = $Cn
;; Keeps: X, Y
;; Entry:
;;   Store = shifts the carry in as the flag, the old one having gone out
;; Also: QUITCMD (SSCM81)
.proc QuitTerminal
    asl CommandState,x
    clc

    ;; Also: QCMD1 (SSCM81)
    Store:
    ror CommandState,x
    rts
.endproc

;; Sends a break: `B`.
;; In: Y = $n0
;; Out: X = $Cn
;; Keeps: Y
;; Also: BREAKCMD (SSCM81)
.proc SendBreak
    lda SerialCommand,y
    pha
    ora #COMMAND_BREAK
    sta SerialCommand,y
    lda #BREAK_MILLISECONDS
    jsr WaitMilliseconds
    pla
    sta SerialCommand,y
    rts
.endproc

;; Shows output on the screen, with the screen's line width: `I`.
;; In: X = $Cn
;; Keeps: X, Y
;; Also: ICMD (SSCM81)
.proc EchoToScreen
    lda #SCREEN_COLUMNS
    sta PrinterWidth,x
    lda #MODE_ECHO
    ora Modes,x
    bne DropFeeds::StoreModes       ; Always.
.endproc

;; Sends no line feeds after carriage returns: `K`.
;; In: X = $Cn
;; Keeps: X, Y
;; Entry:
;;   AndModes = keeps only the modes in A
;;   StoreModes = stores the modes in A
;; Also: KCMD (SSCM81)
.proc DropFeeds
    lda #.lobyte(~MODE_ADD_FEEDS)

    ;; Also: KCMD1 (SSCM81)
    AndModes:
    and Modes,x

    ;; Also: KCMD2 (SSCM81)
    StoreModes:
    sta Modes,x
    rts
.endproc

;; Sets the line width, and turns the screen and tabs off: `nN`, 40 to 255. A smaller number does nothing.
;; In: A = the width, X = $Cn
;; Keeps: X, Y
;; Also: NCMD (SSCM81)
.proc SetWidth
    cmp #SCREEN_COLUMNS
    bcc IgnoreCommands::Return
    sta PrinterWidth,x
    lda #.lobyte(~(MODE_ECHO | MODE_TABS))
    bne DropFeeds::AndModes         ; Always.
.endproc

;; Takes no more commands: `Z`. A character without its bit 7 can't match one with bit 7 set.
;; In: X = $Cn
;; Keeps: X, Y
;; Also: ZCMD (SSCM81)
.proc IgnoreCommands
    asl CommandCharacter,x
    sec
    ror CommandCharacter,x

    ;; Also: ZCMDRTS (SSCM81)
    Return:
    rts
.endproc

;; Takes a command's next character.
;; In: A = the command's state, X = $Cn, Character = the character
;; Out: X = $Cn
;; Also: CMDPROC (SSCM81)
.proc Continue
    tay
    lda Character
    and #.lobyte(~HIGH_BIT)

    ; Spaces count only at the end of a word that E or D follows.
    cmp #' '
    bne CheckReturn
    cpy #STATE_SKIP_WORD
    beq WordEnded
    rts

    ;; Also: CMDPROC1 (SSCM81)
    WordEnded:
    lda #STATE_ENABLE
    bne SetState                    ; Always.

    ;; Also: CMDPROC2 (SSCM81)
    CheckReturn:
    ; A carriage return ends any command.
    cmp #RETURN_CODE
    bne RunState
    jsr ClearState
    cpy #STATE_RUN_AT_RETURN
    beq RunCommand
    rts

    ;; Also: CMDPROC3 (SSCM81)
    RunCommand:
    ; An RTS goes to the address pushed, plus 1.
    lda #COMMAND_PAGE
    pha
    lda Parameter,x
    pha
    ldy SlotOffset
    rts

    ;; Also: CMDPROC4 (SSCM81)
    RunState:
    sta Work
    lda #STATE_PAGE
    pha
    lda States,y
    pha
    lda Work
    rts
.endproc

;; What each state does with a character: the low byte of its routine's address less 1, by the state.
;; Also: STATETBL (SSCM81)
States:
    .byte ROUTINE(Unknown)          ; <STATE_IDLE>, which never comes here.
    .byte ROUTINE(FirstCharacter)
    .byte ROUTINE(NumberOrLetter)
    .byte ROUTINE(SetState::Done)
    .byte ROUTINE(EnableOrDisable)
    .byte ROUTINE(Unknown)          ; No state is 5.
    .byte ROUTINE(SetState::Done)
    .byte ROUTINE(SetState::Done)

;; Takes the character after the command character.
;; In: A = the character, X = $Cn
;; Also: CSTATE1 (SSCM81)
.proc FirstCharacter
    ; The command character twice sends it.
    cmp CommandCharacter,x
    bne CheckDigit
    dec CommandState,x
    jmp WriteSerial

    ;; Also: CSTATE1A (SSCM81)
    CheckDigit:
    cmp #'0'
    bcc CheckControl
    cmp #'9' + 1
    bcs CheckControl
    and #$0F
    sta Parameter,x
    lda #STATE_NUMBER
    bne SetState                    ; Always.

    ;; Also: CSTATE1B (SSCM81)
    CheckControl:
    ; Another control character becomes the command character.
    cmp #' '
    bcs Letter
    sta CommandCharacter,x
    jmp ClearState

    ;; Also: CSTATE1C (SSCM81)
    Letter:
    ldy #CommandTable - CommandTable
    beq FindCommand                 ; Always.
.endproc

;; Takes a digit of a command's number, or the letter after it.
;; In: A = the character, X = $Cn
;; Also: CSTATE2 (SSCM81)
.proc NumberOrLetter
    ; Work holds the letter, so A can go.
    eor #'0'
    cmp #10
    bcs Letter

    ; The digit, and ten times the number so far. A number past 255 loses its high bits, and the carry that is lost with
    ; them is added back in at the next step, or after the last not at all.
    ldy #10

    ;; Also: ACCLOOP (SSCM81)
    AddNumber:
    adc Parameter,x
    dey
    bne AddNumber
    sta Parameter,x
    beq SetState::Done              ; Always: Y is 0.

    ;; Also: CSTATE2A (SSCM81)
    Letter:
    ldy #NumberCommandTable - CommandTable
    bne FindCommand                 ; Always.
.endproc

;; Ends a command.
;; Out: X = $Cn
;; Keeps: Y
;; Also: ZEROSTATE (SSCM81)
.proc ClearState
    lda #STATE_IDLE
    ; Falls into SetState.
.endproc

;; Stores a command's state.
;; In: A = the state (STATE_*)
;; Out: X = $Cn
;; Keeps: Y
;; Also: SETOSTATE (SSCM81)
.proc SetState
    sta NewBits
    ldx ExpansionRomSlot
    lda CommandState,x
    and #.lobyte(~COMMAND_STATE)
    ora NewBits
    sta CommandState,x

    ;; Also: CDONE (SSCM81)
    Done:
    rts
.endproc

;; Turns <Parameter>'s flag of <Modes> on for E, or off for D.
;; In: A = the character, X = $Cn
;; Entry:
;;   Finish = skips the rest of the line
;; Also: CSTATE4 (SSCM81)
.proc EnableOrDisable
    tay
    lda Parameter,x
    cpy #'D'
    beq Disable
    cpy #'E'
    bne Unknown
    ora Modes,x
    bne StoreModes                  ; Always.

    ;; Also: CSTATE4A (SSCM81)
    Disable:
    eor #$FF
    and Modes,x

    ;; Also: CSTATE4B (SSCM81)
    StoreModes:
    sta Modes,x

    ;; Also: SETSTATE6 (SSCM81)
    Finish:
    lda #STATE_SKIP_LINE
    bne SetState                    ; Always.
.endproc

;; Notes for Pascal that a command was not known, and skips the rest of its line.
;; In: X = $Cn
;; Also: STATERR (SSCM81)
.proc Unknown
    lda #ERROR_BASE
    sta ErrorStatus,x
    bne EnableOrDisable::Finish     ; Always.
.endproc

;; Finds a command by its letter, among those the mode has, and starts it.
;; In: Work = the letter, X = $Cn, Y = the table's offset from <CommandTable>
;; Also: CMDSEARCH (SSCM81)
.proc FindCommand
    ;; The command's flags.
    Flags = NewBits

    lda CommandTable,y
    beq Unknown
    cmp Work
    beq CheckPascal
    iny

    ;; Also: CMDSEARCH1 (SSCM81)
    Skip:
    iny
    iny
    bne FindCommand                 ; Always.

    ;; Also: CMDMATCH (SSCM81)
    CheckPascal:
    iny
    lda CommandTable,y
    sta Flags
    and #FOR_PASCAL
    bne CheckMode
    lda Modes,x
    and #MODE_PASCAL
    bne Skip

    ;; Also: CMDMATCH1 (SSCM81)
    CheckMode:
    lda Modes,x
    lsr a
    lsr a
    bit Flags
    bcs CheckCommunications
    bpl Skip
    bmi Start                       ; Always.

    ;; Also: CMDMATCH2 (SSCM81)
    CheckCommunications:
    bvc Skip

    ;; Also: CMDEXEC (SSCM81)
    Start:
    lda Flags
    pha
    and #COMMAND_STATE
    jsr SetState
    iny
    pla
    and #RUN_NOW
    bne RunNow

    ; For later: the routine to run, or the flag to change.
    lda CommandTable,y
    sta Parameter,x
    rts

    ;; Also: CMDEXEC1 (SSCM81)
    RunNow:
    lda #COMMAND_PAGE
    pha
    lda CommandTable,y
    pha
    ldy SlotOffset
    lda Parameter,x
    rts
.endproc

.endscope

;; A carriage return, without bit 7.
RETURN_CODE = RETURN & $7F

;; How long a break lasts.
BREAK_MILLISECONDS = 233

.assert .hibyte(Commands::IgnoreCommands) = COMMAND_PAGE, "The commands' routines all start in one page."
.assert .hibyte(Commands::FirstCharacter) = STATE_PAGE, "The states' routines all start in one page."
.assert .hibyte(Commands::Unknown) = STATE_PAGE, "The states' routines all start in one page."

    ; The last byte of the shared pages, which nothing uses. The listing has 0 here.
    .byte $C2
