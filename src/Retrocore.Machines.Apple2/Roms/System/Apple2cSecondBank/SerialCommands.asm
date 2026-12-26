; retrocore: style=strict
;; The serial ports' commands in the later IIc ROMs, $D000-$D248: the characters after the command character that set
;; the port, terminal mode, and the serial buffer it turns on. To the first ROM's they add words: a letter and then E,
;; to enable what it names, or D, to disable it.

.scope Serial continued

; <Serial::Mode>'s bits while a command is typed.

;; The first letter of a word came.
MODE_WORD = %00001000

;; The word's index in <Serial::WordLetters>.
MODE_WORD_INDEX = %00000111

;; The bits of <Serial::Mode> that stay when a word goes on.
MODE_WORD_KEPT = %11110000

;; With a word gone from the mode, the bit that says that the command character came in place of its second letter, so
;; that another command starts.
MODE_AGAIN = %00000001

;; How many letters start a word.
WORD_COUNT = 5

;; The index of L, whose words are the commands L and K, in <Serial::WordLetters>.
WORD_LINE_FEED = 0

;; The index of C in <Serial::WordLetters>.
WORD_COLUMNS = 4

;; Takes a character that belongs to a command: the command character, or while a command runs, what follows it.
;;
;; The cursor becomes <Serial::COMMAND_CURSOR> meanwhile.
;; In: A = the character, X = the port
;; Out: carry = clear when it took the character, set when it is no command's
;; Keeps: A, X
;; Entry:
;;   NotTaken = returns with the carry set
;;   Return = pulls the character, and returns
;; Also: COMMAND (IICREF84)
.proc TakeCommand
    .assert * = $D000, "Serial::TakeCommand must stay at $D000."
    pha
    bit Mode,x
    bmi RunCommand
    ldy CommandCharacter,x
    beq NotTaken
    eor CommandCharacter,x
    asl a
    bne NotTaken
    ldy EightyColumns::CursorCharacter
    sty CursorBeforeCommand
    ldy #COMMAND_CURSOR
    sty EightyColumns::CursorCharacter
    jmp FindLetter::StartCommand

    ;; Returns with the carry set.
    ;; Also: NOCMD (IICREF84)
    NotTaken:
    sec

    ;; Pulls the character, and returns.
    Return:
    pla
    rts
.endproc

;; Runs a character of a command: the first of a word or a one-letter command, or the second of a word.
;;
;; After a word's first letter, E or D ends the word. A character whose code is 0, or a blank, is passed over, and the
;; word goes on after it. A Return runs the first letter as a command by itself, and the command character does too and
;; then starts another command. After any other character there is no
;; command, and the character goes on to the port.
;; In: A = the character, X = the port, and the character pushed
;; Out: carry = clear when it took the character, set when it is no command's, A = as it was pushed
;; Keeps: X
;; Also: INCMD (IICREF84)
.proc RunCommand
    ldy ChipIndex,x
    and #CAPITAL_BITS
    pha
    lda Mode,x
    bit #MODE_WORD
    bne SecondLetter
    pla
    bra FindWord

    ;; The character after a word's first letter.
    SecondLetter:
    pla
    pha
    cmp #0
    bne EndWord
    clc
    pla
    bra TakeCommand::Return

    ;; Takes the word out of the mode, and its index out into <KeptBits>.
    EndWord:
    lda Mode,x
    pha
    and #MODE_WORD_INDEX
    sta KeptBits
    pla
    and #MODE_WORD_KEPT
    sta Mode,x
    pla
    phx
    ldx KeptBits
    cmp #'E' & ASCII_BITS
    beq RunWord
    cmp #'D' & ASCII_BITS
    beq RunWord::Disable
    plx
    phx
    cmp CommandCharacter,x
    php
    ldx KeptBits
    plp
    beq Again
    cmp #Ascii::CR
    beq OneLetter

    ; No command, and no part of one: the cursor comes back, and the mode loses MODE_COMMAND.
    plx
    lda CursorBeforeCommand
    sta EightyColumns::CursorCharacter
    asl Mode,x
    lsr Mode,x
    bra TakeCommand::NotTaken

    ;; The command character: another command starts after the letter's.
    Again:
    plx
    phx
    inc Mode,x
    ldx KeptBits

    ;; The letter is a command by itself. Only L is one: for the others the character that came after it, a Return or
    ;; the command character, becomes the command character.
    OneLetter:
    lda WordLetters,x
    bra FindLetter
.endproc

;; Looks for the first letter of a word, and otherwise goes on with the one-letter commands.
;; In: A = the character, as a capital without bit 7, X = the port, Y = the port's chip, and the character pushed
.proc FindWord
    phx
    ldx #WORD_COUNT - 1

    ;; The next letter, from the last.
    Next:
    cmp WordLetters,x
    beq StartWord
    dex
    bpl Next
    ; Falls into FindLetter.
.endproc

;; Looks for a letter of <Serial::CommandLetters>, and runs its routine. Otherwise a digit goes into the number, a
;; control character becomes the new command character, and any other ends the command, but for "-", which counts as a
;; Return.
;;
;; The commands' routines get Y = the port's chip, X = the command's index in <Serial::CommandLetters>, and the port on
;; the stack, under it the character.
;; In: A = the character, as a capital without bit 7, Y = the port's chip, and the port pushed, under it the character
;; Out: carry = clear, A = as it was pushed, X = the port
;; Entry:
;;   StoreCommandCharacter = makes A the command character, and ends the command
;;   StartCommand = starts a command
;; Also: CMDLOOP (IICREF84)
.proc FindLetter
    ldx #COMMAND_COUNT - 1

    ;; The next letter, from the last.
    Next:
    cmp CommandLetters,x
    beq GoToCommand
    dex
    bpl Next

    ; No command.
    plx
    pla
    pha
    and #ASCII_BITS
    cmp #Ascii::SP
    bcs CheckDigit

    ;; Makes A the command character, and ends the command, as such a character is no digit.
    ;; Also: CMDZ2 (IICREF84)
    StoreCommandCharacter:
    sta CommandCharacter,x

    ;; Adds a digit to ten times the number.
    ;; Also: CKDIG (IICREF84)
    CheckDigit:
    eor #'0' & ASCII_BITS
    cmp #DECIMAL
    bcs FinishCommand
    ldy #DECIMAL

    ;; Also: DIGLOOP (IICREF84)
    AddNumber:
    adc CommandNumber
    dey
    bne AddNumber
    bra StoreNumber

    ;; Starts a command, with no word and the number 0.
    StartCommand:
    lda Mode,x
    and #MODE_COMMAND | MODE_TERMINAL
    sta Mode,x
    lda #0

    ;; Stores A as the number, and goes on with the command.
    ;; Also: COMINIT (IICREF84)
    StoreNumber:
    sta CommandNumber
    sec
    bra FinishCommand::SetMode
.endproc

;; Runs a word: its first letter's index is in X, and its second letter was E.
;;
;; LE is the command L, and LD the command K. XE and XD turn XON and XOFF on and off, FE and FD the keyboard while the
;; port waits, and MD and ME whether line feeds that come go to the program: they are flags (<Serial::SetFlags>). CE
;; sets the line's width to the one at power-up, and CD to none.
;; In: X = the word's index in <Serial::WordLetters>, and the port pushed, under it the character
;; Entry:
;;   Disable = the same for D
.proc RunWord
    sec

    ; Skips the next instruction.
    .byte OPCODE_BCC

    ;; The same for D.
    Disable:
    clc
    php
    cpx #WORD_LINE_FEED
    beq RunLineFeed
    cpx #WORD_COLUMNS
    beq RunColumns

    ; A word's two entries among the flags' masks, E's first.
    txa
    clc
    asl a
    adc #WORD_FLAGS - 2
    tax
    plp
    bcs Set
    inx

    ;; Changes the flags.
    Set:
    jmp SetFlags
.endproc

;; Ends the command, or starts another when the command character came for a word's second letter.
;; In: X = the port, and the character pushed
;; Out: carry = clear, A = as it was pushed
;; Keeps: X, Y
;; Entry:
;;   SetMode = makes the carry <Serial::MODE_COMMAND>
;; Also: CDONE (IICREF84)
.proc FinishCommand
    lda Mode,x

    ; Bit 0 is MODE_AGAIN. The carry stays clear.
    lsr a
    bcs FindLetter::StartCommand
    lda CursorBeforeCommand
    sta EightyColumns::CursorCharacter

    ;; Makes the carry <Serial::MODE_COMMAND>.
    ;; Also: CMSET (IICREF84)
    SetMode:
    php
    asl Mode,x
    plp
    ror Mode,x
    pla
    rts
.endproc

;; L's words: LE is the command L, and LD the command K. The carry is on the stack, set for E.
.proc RunLineFeed
    lda #'L' & ASCII_BITS
    plp
    bcs FindLetter
    lda #'K' & ASCII_BITS
    bra FindLetter
.endproc

;; Keeps the word's index in the mode until its second letter comes.
;; In: X = the index in <Serial::WordLetters>, and the port pushed, under it the character
.proc StartWord
    txa
    plx
    ora Mode,x
    ora #MODE_WORD
    sta Mode,x
    sec
    bra FinishCommand::SetMode
.endproc

;; Goes to a command's routine, through an rts.
;; In: X = the command's index in <Serial::CommandLetters>
;; Also: CMFOUND (IICREF84)
.proc GoToCommand
    lda #>SetWidth
    pha
    lda CommandRoutines,x
    pha
    rts
.endproc

;; C's words: CE sets the line's width to the one that the port has at power-up, and CD to none. On the stack are the
;; carry, set for E, and under it the port and the character.
.proc RunColumns
    plp
    plx
    bcs ToDefault
    stz LineWidth,x
    bra FinishCommand

    ;; The width from the settings at power-up.
    ToDefault:
    ldy WidthSetting,x
    jsr ReadSetting
    sta LineWidth,x
    bra FinishCommand
.endproc

.endscope

.include "../Apple2cFirmware/SerialSettings.asm"

.scope Serial continued

;; Each command's routine, for <Serial::CommandLetters>, as the low byte of its address less 1: they are all in page
;; $D1.
;; Also: CMDTABLE (IICREF84)
CommandRoutines:
    .byte <(SetFlags - 1), <(SetFlags - 1), <(SetFlags - 1), <(SetWidth - 1), <(SetWidth - 1)
    .byte <(SetSpeed - 1), <(SetFormat - 1), <(SetParity - 1), <(EndTerminal - 1), <(ResetPort - 1)
    .byte <(SendBreak - 1), <(StartTerminal - 1), <(TurnCommandsOff - 1)
.assert * - CommandRoutines = COMMAND_COUNT, "A routine for each command."

;; The bits of <Serial::Flags> that each of the first five commands keeps: I the echo's others, K and L those but the
;; line feed's, N as I, and a Return all. Then two bytes, for E and for D, for each of the words that X, F and M start.
;; Also: MASK1 (IICREF84)
FlagsKept:
    .byte <~FLAG_ECHO, <~FLAG_LINE_FEED, <~FLAG_LINE_FEED, <~FLAG_ECHO, $FF
.assert * - FlagsKept = WORD_FLAGS, "A mask for each command of flags, then the words'."
    .byte <~FLAG_XON_XOFF, <~FLAG_XON_XOFF, <~FLAG_NO_KEYBOARD, <~FLAG_NO_KEYBOARD
    .byte <~FLAG_KEEP_LINE_FEEDS, <~FLAG_KEEP_LINE_FEEDS

;; The bits of <Serial::Flags> that each of the first five commands sets, and then those words, as in
;; <Serial::FlagsKept>.
;; Also: MASK2 (IICREF84)
FlagsSet:
    .byte FLAG_ECHO, 0, FLAG_LINE_FEED, 0, 0
    .byte FLAG_XON_XOFF, 0, 0, FLAG_NO_KEYBOARD, 0, FLAG_KEEP_LINE_FEEDS

;; The index of the words' first byte in <Serial::FlagsKept> and <Serial::FlagsSet>.
WORD_FLAGS = 5

;; The commands: I turns the echo on; K turns the line feed after a Return off, and L on; a number and N turn the echo
;; off and set the line's width, and a number and Return only set the width; a number and B set the speed, and D the
;; bits of a character, and P the parity; Q ends terminal mode, and T starts it; R resets the port; S sends a break; and
;; Z turns the commands off.
;; Also: CMDLIST (IICREF84)
CommandLetters:
    .byte 'I' & ASCII_BITS, 'K' & ASCII_BITS, 'L' & ASCII_BITS, 'N' & ASCII_BITS, Ascii::CR
    .byte 'B' & ASCII_BITS, 'D' & ASCII_BITS, 'P' & ASCII_BITS, 'Q' & ASCII_BITS, 'R' & ASCII_BITS
    .byte 'S' & ASCII_BITS, 'T' & ASCII_BITS, 'Z' & ASCII_BITS

;; How many commands <Serial::CommandLetters> has.
COMMAND_COUNT = * - CommandLetters

;; The first letters of the words, as <Serial::RunWord> tells them.
WordLetters:
    .byte 'L' & ASCII_BITS, 'X' & ASCII_BITS, 'F' & ASCII_BITS, 'M' & ASCII_BITS, 'C' & ASCII_BITS
.assert * - WordLetters = WORD_COUNT, "WORD_COUNT letters."

;; The cursor while a command is typed.
;; Also: CMDCUR (IICREF84)
COMMAND_CURSOR = '?'

;; Reads a byte of the settings at power-up, which the Monitor copies to auxiliary memory's screen holes.
;; In: Y = its index
;; Out: A = the setting
;; Keeps: X, Y
.proc ReadSetting
    lda AuxReadState
    asl a
    lda Store80State
    php

    ; While 80STORE is on, the screen's addresses would not follow the read switch.
    sta Store80Off
    sta AuxReadOn
    lda PortSettings,y
    plp
    bcs RestoreStore
    sta AuxReadOff

    ;; Then 80STORE as it was, which negative tells.
    RestoreStore:
    bpl Done
    sta Store80On

    ;; Returns.
    Done:
    rts
.endproc

;; Where the settings at power-up are in auxiliary memory: four for each port.
PortSettings = $0478

;; The index of each port's width in <Serial::PortSettings>.
WidthSettings:
    .byte 3, 7

;; <Serial::WidthSettings>, indexed by the port.
WidthSetting = WidthSettings - PORT1

.endscope
