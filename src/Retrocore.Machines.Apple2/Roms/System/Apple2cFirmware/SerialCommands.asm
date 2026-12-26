; retrocore: style=strict
;; The serial ports' commands, $C9C7-$CB2F: the characters after the command character that set the port, terminal mode
;; and the serial buffer it turns on, and the ports' settings at power-up.

.scope Serial continued

;; How many commands there are.
COMMAND_COUNT = 13

;; How many commands, the first ones, change the port's flags.
FLAG_COMMAND_COUNT = 5

;; Each command's routine, for <Serial::CommandLetters>, as the low byte of its address less 1: they are all in page
;; $CA.
;; Also: CMDTABLE (IICREF84)
CommandRoutines:
    .byte <(SetFlags - 1), <(SetFlags - 1), <(SetFlags - 1), <(SetWidth - 1), <(SetWidth - 1)
    .byte <(SetSpeed - 1), <(SetFormat - 1), <(SetParity - 1), <(EndTerminal - 1), <(ResetPort - 1)
    .byte <(SendBreak - 1), <(StartTerminal - 1), <(TurnCommandsOff - 1)
.assert * - CommandRoutines = COMMAND_COUNT, "A routine for each command."

;; The bits of <Serial::Flags> that each of the first five commands keeps: I the echo's others, K and L those but the
;; line feed's, N as I, and a Return all.
;; Also: MASK1 (IICREF84)
FlagsKept:
    .byte <~FLAG_ECHO, <~FLAG_LINE_FEED, <~FLAG_LINE_FEED, <~FLAG_ECHO, $FF
.assert * - FlagsKept = FLAG_COMMAND_COUNT, "A mask for each command of flags."

;; The bits of <Serial::Flags> that each of the first five commands sets.
;; Also: MASK2 (IICREF84)
FlagsSet:
    .byte FLAG_ECHO, 0, FLAG_LINE_FEED, 0, 0
.assert * - FlagsSet = FLAG_COMMAND_COUNT, "Bits for each command of flags."

;; The commands: I turns the echo on; K turns the line feed after a Return off, and L on; a number and N turn the echo
;; off and set the line's width, and a number and Return only set the width; a number and B set the speed, and D the
;; bits of a character, and P the parity; Q ends terminal mode, and T starts it; R resets the port; S sends a break; and
;; Z turns the commands off.
;; Also: CMDLIST (IICREF84)
CommandLetters:
    .byte 'I' & ASCII_BITS, 'K' & ASCII_BITS, 'L' & ASCII_BITS, 'N' & ASCII_BITS, Ascii::CR
    .byte 'B' & ASCII_BITS, 'D' & ASCII_BITS, 'P' & ASCII_BITS, 'Q' & ASCII_BITS, 'R' & ASCII_BITS
    .byte 'S' & ASCII_BITS, 'T' & ASCII_BITS, 'Z' & ASCII_BITS
.assert * - CommandLetters = COMMAND_COUNT, "COMMAND_COUNT letters."

;; Takes a character that belongs to a command: the command character, or while a command runs, what follows it.
;;
;; The cursor becomes <Serial::COMMAND_CURSOR> meanwhile.
;; In: A = the character, X = the port
;; Out: carry = clear when it took the character, set when it is no command's
;; Keeps: A, X
;; Also: COMMAND (IICREF84)
.proc TakeCommand
    pha
    bit Mode,x
    bmi RunCommand
    ldy CommandCharacter,x
    beq NotTaken
    eor CommandCharacter,x
    asl a
    bne NotTaken

    ; A command starts, with the number 0 in A.
    ldy EightyColumns::CursorCharacter
    sty CursorBeforeCommand
    ldy #COMMAND_CURSOR
    sty EightyColumns::CursorCharacter
    bra RunCommand::StoreNumber

    ;; Also: NOCMD (IICREF84)
    NotTaken:
    sec
    pla
    rts
.endproc

;; The cursor while a command is typed.
;; Also: CMDCUR (IICREF84)
COMMAND_CURSOR = '?'

;; Runs a character of a command: a letter of <Serial::CommandLetters>, a digit, or a control character, which becomes
;; the new command character. Any other ends the command, but for "-", which counts as a Return.
;;
;; The commands' routines get Y = the port's chip, X = the command's index in <Serial::CommandLetters>, and the port on
;; the stack, under it the character.
;; In: A = the character, X = the port, and the character pushed
;; Out: carry = clear, A = as it was pushed
;; Keeps: X
;; Entry:
;;   StoreCommandCharacter = makes A the command character, and ends the command
;;   StoreNumber = stores A as the number, and goes on with the command
;;   End = ends the command
;; Also: INCMD (IICREF84)
.proc RunCommand
    ldy ChipIndex,x
    and #CAPITAL_BITS
    phx
    ldx #COMMAND_COUNT - 1

    ;; Also: CMDLOOP (IICREF84)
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
    bcs End
    ldy #DECIMAL

    ;; Also: DIGLOOP (IICREF84)
    AddNumber:
    adc CommandNumber
    dey
    bne AddNumber

    ;; Stores A as the number, and goes on with the command.
    ;; Also: COMINIT (IICREF84)
    StoreNumber:
    sta CommandNumber
    sec
    bra SetMode

    ;; Ends the command.
    ;; Also: CDONE (IICREF84)
    End:
    clc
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

.endscope

.include "SerialSettings.asm"

.scope Names continued

;; Goes to the next character of <NameCodes>.
;; In: A = the character before, X = the one's place before
;; Also: ZZNM2 (IICREF84)
.proc NextCharacter
    inx
    jmp DecodeCharacter
.endproc

.endscope

.include "PortDefaults.asm"
.assert * = $CB30, "The video firmware must start at $CB30."
