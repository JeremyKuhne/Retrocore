; retrocore: style=strict
;; SOLOS's start, its command loop and tables, and the routines that read a command's parameters, for Solos.asm.
;;
;; A command is two letters: more are allowed and ignored. The loop reads a line on the screen, then finds its command
;; in <Commands::Table> or <CustomCommands>, reading it back from <ScreenMemory>, so the user can move about the screen
;; and reuse a line that is already there.

;; The commands, and what they share.
.scope Commands

;; Starts SOLOS: clears its variables and the screen, and waits for a command.
;;
;; Only the first 256 bytes of its memory are cleared, which hold all the variables but the file buffers.
;; Also: STRTA (SOLSM78)
.proc StartUp
    xra a
    mov c,a
    lxi h,SystemRam

    ;; Clears a byte.
    ;; Also: CLERA (SOLSM78)
    NextByte:
    mov m,a
    inx h
    inr c
    jnz NextByte

    lxi sp,StackTop
    call Display::Clear
    ; Falls into Reset.
.endproc

;; Stops the recorders, goes back to the keyboard and the display, and waits for a command.
;; Also: COMN1 (SOLSM78)
.proc Reset
    xra a
    out SystemStatus
    sta OutputPort
    sta InputPort
    ; Falls into NextCommand.
.endproc

;; Reads a command and runs it, forever.
;;
;; The line is read on the display, whatever <OutputPort> is, but the command prints on that port. The stack starts over
;; each time, so a program may leave anything on it.
;; Also: COMND (SOLSM78)
.proc NextCommand
    lxi sp,StackTop
    lda OutputPort
    push psw
    xra a
    sta OutputPort
    call Prompt
    call ReadLine
    pop psw
    sta OutputPort

    call RunLine
    jmp NextCommand
.endproc

;; Reads a line on the screen, where it stays: returns when the user ends it with Return, which clears the rest of
;; the row, or with a line feed, which leaves it. MODE starts over with a new prompt.
;; Entry:
;;   Echo = prints the character in B first
;; Also: GCLIN (SOLSM78)
.proc ReadLine
    call CharacterIn
    jz ReadLine
    ani CHARACTER_MASK
    jz Reset                        ; MODE, or Control-@

    mov b,a
    cpi Ascii::CR
    jz Display::ClearToEnd
    cpi Ascii::LF
    rz
    cpi Ascii::DEL
    jnz Echo
    mvi b,BACKSPACE

    ;; Prints the character, which may be one that moves the cursor.
    ;; Also: CONT (SOLSM78)
    Echo:
    call CharacterOut
    jmp ReadLine
.endproc

;; Runs the command on the cursor's row.
;;
;; The command starts with HL the start of the ROM, L in A too, and DE the address of its name on the screen. Its return
;; comes back to <NextCommand>.
;; Also: COPRC (SOLSM78)
.proc RunLine
    ; The command starts after the prompt, in column 1.
    call Display::HideCursor
    mvi c,1
    call Display::CursorRowAddress
    xchg

    lxi h,Start
    push h
    call SkipBlanks
    jz ShowError
    xchg

    lxi d,Table
    call Find
    cz FindCustom
    ; Falls into RunFound.
.endproc

;; Runs the command a search found, or shows the error when it found none.
;;
;; The HL for the command is on the stack.
;; In: zero = set when none was found, DE = the second letter of the entry, HL = the command's name on the screen
;; Also: DISP0 (SOLSM78)
.proc RunFound
    jz ShowErrorAt
    inx d
    xchg
    ; Falls into JumpThrough.
.endproc

;; Jumps to the routine whose address is in memory, taking its HL from the stack.
;; In: HL = where the address is
;; Also: DISPT (SOLSM78)
.proc JumpThrough
    mov a,m
    inx h
    mov h,m
    mov l,a

    ;; Jumps to HL, and gives the routine its HL, with L in A too.
    ;; Also: DISP1 (SOLSM78)
    Jump:
    xthl
    mov a,l
    ret
.endproc

;; Finds a command in <CustomCommands>.
;; In: HL = the command's name
;; Out: zero = set when it isn't there, DE = as from <Find>
;; Keeps: B, C, H, L
;; Also: FDCOU (SOLSM78)
.proc FindCustom
    lxi d,CustomCommands
    ; Falls into Find.
.endproc

;; Finds two letters in a table of commands, which a 0 ends.
;;
;; A user's command of one letter has a 0 for its second, which is then in A when it matches: so zero is set, as if it
;; weren't there, but DE is the entry's second byte.
;; In: HL = the letters, DE = the table
;; Out: zero = set when they aren't there, DE = the second letter of the entry, or the table's end
;; Keeps: B, C, H, L
;; Also: FDCOM (SOLSM78)
.proc Find
    ldax d
    ora a
    rz

    push h
    cmp m
    inx d
    jnz NextEntry
    inx h
    ldax d
    cmp m
    jnz NextEntry

    pop h
    ora a                           ; the second letter: zero is clear, but for a 0
    ret

    ;; Goes on to the next entry.
    ;; Also: NCOM (SOLSM78)
    NextEntry:
    inx d
    inx d
    inx d
    pop h
    jmp Find
.endproc

;; An entry in a table of commands.
;; Parameters:
;;   letters = the command's two letters
;;   routine = its routine
.macro Command letters, routine
    .byte letters
    .word routine
.endmacro

;; SOLOS's commands.
;; Also: COMTAB (SOLSM78)
Table:
    Command "TE", Terminal
    Command "DU", Dump
    Command "EN", Enter
    Command "EX", Execute
    Command "GE", Get
    Command "SA", Save
    Command "XE", GetAndRun
    Command "CA", Catalog
    Command "SE", Set
    Command "CU", Custom
    .byte 0
.assert * - Table = 10 * COMMAND_SIZE + 1, "Ten commands, then the end."

.endscope

.scope Display continued ; the control characters, among the tables

;; An entry of <Display::Controls>.
;; Parameters:
;;   character = the control character
;;   routine = its routine
.macro ControlCharacter character, routine
    .byte character
    .word routine
.endmacro

;; The control characters the display acts on, and what each does. The others are put on the screen,
;; but for a null and a delete, which do nothing.
;; Also: TBL (SOLSM78)
Controls:
    ControlCharacter KEY_CLEAR & CHARACTER_MASK, Clear
    ControlCharacter KEY_UP & CHARACTER_MASK, CursorUp
    ControlCharacter KEY_DOWN & CHARACTER_MASK, CursorDown
    ControlCharacter KEY_LEFT & CHARACTER_MASK, CursorLeft
    ControlCharacter KEY_RIGHT & CHARACTER_MASK, CursorRight
    ControlCharacter KEY_HOME & CHARACTER_MASK, Home
    ControlCharacter Ascii::CR, CarriageReturn
    ControlCharacter Ascii::LF, LineFeed
    ControlCharacter BACKSPACE, Backspace
    ControlCharacter Ascii::ESC, StartEscape
    .byte 0

.endscope

;; The output driver of each pseudo port.
;; Also: OTAB (SOLSM78)
OutputDrivers:
    .word Display::Print
    .word SerialOut
    .word ParallelOut
    .word UserOut
.assert * - OutputDrivers = PSEUDO_PORTS * 2, "Each pseudo port has an output driver."

;; The input driver of each pseudo port.
;; Also: ITAB (SOLSM78)
InputDrivers:
    .word KeyboardIn
    .word SerialIn
    .word ParallelIn
    .word UserIn
.assert * - InputDrivers = PSEUDO_PORTS * 2, "Each pseudo port has an input driver."
.assert >(* - 1) = >OutputDrivers, "SelectDriver adds only to the address's low half."

.scope Commands continued ; what SET sets

;; What the SET command sets, by the first two letters: TAPE, S=, I=, O=, N=, CIN, COUT, XEQ, `TYPE` and CRC.
;; Also: SETAB (SOLSM78)
Settings:
    Command "TA", SetTapeSpeed
    Command "S=", SetDisplaySpeed
    Command "I=", SetInput
    Command "O=", SetOutput
    Command "N=", SetNulls
    Command "CI", SetUserInput
    Command "CO", SetUserOutput
    Command "XE", SetFileStart
    Command "TY", SetFileType
    Command "CR", SetChecksums
    .byte 0
.assert * - Settings = 10 * COMMAND_SIZE + 1, "Ten settings, then the end."

.endscope

; The user's and the parallel port's drivers.

;; Runs the user's input routine, <UserInputDriver>: pseudo port 3's input. Without one, returns to SOLOS's commands.
;; Out: A = the character, zero = set when there is none
;; Also: ERRIT (SOLSM78)
.proc UserIn
    push h
    lhld UserInputDriver
    jmp UserOut::Run
.endproc

;; Runs the user's output routine, <UserOutputDriver>: pseudo port 3's output. Without one, returns to SOLOS's commands.
;; In: B = the character
;; Entry:
;;   Run = runs the routine at HL, whose HL is on the stack
;; Also: ERROT (SOLSM78)
.proc UserOut
    push h
    lhld UserOutputDriver

    ;; Runs the routine at HL, unless that is 0.
    ;; Also: ERRO1 (SOLSM78)
    Run:
    mov a,l
    ora h
    jz Commands::Reset
    xthl
    ret
.endproc

;; Takes the byte waiting at the parallel port, if any: pseudo port 2's input.
;; Out: A = the byte, zero = set when there is none
;; Keeps: B, C, D, E, H, L
;; Also: PASTAT (SOLSM78)
.proc ParallelIn
    in SystemStatus
    cma                             ; the ready bit is 0 when a byte is waiting
    ani PARALLEL_RECEIVED
    rz

    in ParallelData
    ret
.endproc

;; Sends a byte to the parallel port once its device can take one: pseudo port 2's output.
;; In: B = the byte
;; Keeps: B, C, D, E, H, L
;; Also: PROUT (SOLSM78)
.proc ParallelOut
    in SystemStatus
    ani PARALLEL_SEND_READY
    jnz ParallelOut                 ; 0 when it is ready

    mov a,b
    out ParallelData
    ret
.endproc

.scope Commands continued ; the prompt, and a command's parameters

;; Starts a new line with the prompt, `>`.
;; Also: PROMPT (SOLSM78)
.proc Prompt
    call NewLine
    mvi b,'>'
    jmp CharacterOut
.endproc

;; Prints a line feed, a carriage return and <NullCount> nulls. A count over 128 sends none.
;; Also: CRLF (SOLSM78)
.proc NewLine
    mvi b,Ascii::LF
    call CharacterOut
    mvi b,Ascii::CR
    call CharacterOut

    lda NullCount
    mov c,a

    ;; Prints a null, until the count is past 0.
    ;; Also: NULOT (SOLSM78)
    NextNull:
    dcr c
    rm
    xra a
    call PrintCharacter
    jmp NextNull
.endproc

;; Reads a command's next parameter, a hexadecimal number that may be left out.
;; In: DE = the parameter before it
;; Out: HL = the number, or as it was when there is none, A = the number's low byte, or 1 (<DEFAULT_NUMBER>)
;; Also: PSCAN (SOLSM78)
.proc OptionalNumber
    call NextWord
    mvi a,DEFAULT_NUMBER
    rz
    call ParseNumber
    mov a,l
    ret
.endproc

;; Finds the next parameter of a command: goes past the rest of this one, to the first blank or just past the first
;; equal sign within 12 characters, then past the blanks.
;; In: DE = this parameter
;; Out: DE = the next one, A = its first character, zero = set when there is none
;; Keeps: B, H, L
;; Also: SBLK (SOLSM78)
.proc NextWord
    mvi c,12

    ;; Looks at the next character.
    ;; Also: SBLK1 (SOLSM78)
    NextCharacter:
    ldax d
    cpi Ascii::SP
    jz SkipBlanks
    inx d
    cpi '='
    jz SkipBlanks
    dcr c
    jnz NextCharacter
    ret
.endproc

;; Finds the first character that isn't a blank, within 10.
;; In: DE = where to look
;; Out: DE = the character's address, A = the character, zero = set when all were blanks
;; Keeps: B, H, L
;; Entry:
;;   NextCharacter = looks at C characters
;; Also: SCHR (SOLSM78)
.proc SkipBlanks
    mvi c,10

    ;; Looks at the next character.
    ;; Also: SCHR1 (SOLSM78)
    NextCharacter:
    ldax d
    cpi Ascii::SP
    rnz
    inx d
    dcr c
    rz
    jmp NextCharacter
.endproc

;; Reads a command's next parameter, a hexadecimal number that must be there: without it the command ends with an error.
;; In: DE = the parameter before it
;; Out: HL = the number, DE = the character that ended it, A = that character
;; Also: SCONV (SOLSM78)
.proc RequiredNumber
    call NextWord
    jz ShowError
    ; Falls into ParseNumber.
.endproc

;; Reads a hexadecimal number, which a blank, a slash or a colon ends. Of a long one, the last four digits count.
;; Anything else ends the command with an error, but for the characters from `;` to `@`, which count as 4 to 9.
;; In: DE = the number's first digit
;; Out: HL = the number, DE = the character that ended it, A = that character
;; Keeps: B, C
;; Also: SHEX (SOLSM78)
.proc ParseNumber
    lxi h,0

    ;; Looks at the next character.
    ;; Also: SHE1 (SOLSM78)
    NextCharacter:
    ldax d
    cpi Ascii::SP
    rz
    cpi '/'
    rz
    cpi ':'
    rz

    ;; Adds a digit to the number.
    ;; Also: HCONV (SOLSM78)
    AddDigit:
    dad h
    dad h
    dad h
    dad h
    call DigitValue
    jnc ShowError
    add l
    mov l,a
    inx d
    jmp NextCharacter
.endproc

;; Turns a hexadecimal digit into its value.
;; In: A = the character
;; Out: A = the value, carry = clear when it is no digit
;; Keeps: B, C, D, E, H, L
;; Also: HCOV1 (SOLSM78)
.proc DigitValue
    sui '0'
    cpi 10
    rc
    sui LETTER_OFFSET
    cpi 16
    ret
.endproc

.endscope
