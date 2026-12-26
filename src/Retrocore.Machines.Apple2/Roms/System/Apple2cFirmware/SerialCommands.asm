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

;; The cursor in terminal mode.
;; Also: TERMCUR (IICREF84)
TERMINAL_CURSOR = '_'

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

;; Z: turns the commands off, and the line's width with them.
;; Also: CMDZ (IICREF84)
.proc TurnCommandsOff
    plx
    stz LineWidth,x
    lda #0
    bra RunCommand::StoreCommandCharacter
.endproc

;; N and Return: set the line's width, unless the number is 0, and the flags.
;; In: X = the command's index
;; Also: CMDCR (IICREF84), CMDN (IICREF84)
.proc SetWidth
    ply
    lda CommandNumber
    beq SetFlags::ForPort
    sta LineWidth,y

    ; Skips the next instruction, as the number is not 0.
    .byte OPCODE_BEQ
.endproc

;; I, K and L: change the flags.
;; In: X = the command's index
;; Entry:
;;   ForPort = does it for the port in Y
;;   EndCommand = ends the command, for the port in X
;; Also: CMDI (IICREF84), CMDK (IICREF84), CMDL (IICREF84)
.proc SetFlags
    ply

    ;; Does it for the port in Y.
    ;; In: X = the command's index, Y = the port
    ;; Also: CMDI2 (IICREF84)
    ForPort:
    lda Flags,y
    and FlagsKept,x
    ora FlagsSet,x
    sta Flags,y
    tya
    tax

    ;; Ends the command, for the port in X.
    ;; Also: CDONE2 (IICREF84)
    EndCommand:
    bra RunCommand::End
.endproc

;; P: puts the number's last three bits in the command register's upper three, for the parity.
;; In: Y = the port's chip
;; Also: CMDP (IICREF84)
.proc SetParity
    dey
    ; Falls into SetFormat, for the register before the control register.
.endproc

;; D: puts the number's last three bits in the control register's upper three, for the stop bits and the character's.
;; In: Y = the port's chip
;; Also: CMDD (IICREF84)
.proc SetFormat
    lda #%00011111
    sec

    ; Skips the next byte, the opcode of SetSpeed's lda. The lda's operand is then the opcode of a beq, which is not
    ; taken and skips SetSpeed's clc.
    .byte OPCODE_BCC
.endproc

;; B: puts the number's last four bits in the control register's lower four, for the speed.
;; In: Y = the port's chip
;; Also: CMDB (IICREF84)
.proc SetSpeed
    lda #%11110000
    clc

    ; The bits kept are in A, and the carry set moves the number's bits to the upper three.
    and ChipControl,y
    sta KeptBits
    plx
    lda CommandNumber
    and #%00001111
    bcc Combine
    asl a
    asl a
    asl a
    asl a
    asl a

    ;; Also: NOSHIFT (IICREF84)
    Combine:
    ora KeptBits
    iny
    bra SendBreak::Store
.endproc
.assert %11110000 = OPCODE_BEQ, "SetSpeed's mask is beq's opcode, which SetFormat's bcc needs."

;; S: sends a break for about 233 milliseconds.
;; In: Y = the port's chip
;; Entry:
;;   Store = stores A in the command register, or with Y one further the control register, and ends the command
;; Also: CMDS (IICREF84)
.proc SendBreak
    lda ChipCommand,y
    pha
    ora #COMMAND_BREAK
    sta ChipCommand,y
    lda #BREAK_TIME

    ;; Waits about a millisecond.
    ;; Also: MSWAIT (IICREF84)
    Wait:
    ldx #MILLISECOND

    ;; Also: MSLOOP (IICREF84)
    WaitLoop:
    pha
    pla
    dex
    bne WaitLoop
    dec a
    bne Wait
    pla
    plx

    ;; Stores A in the command register, or with Y one further in the control register, and ends the command.
    ;; In: A = the value, X = the port, Y = the port's chip
    ;; Also: CMDP2 (IICREF84)
    Store:
    sta ChipCommand,y
    bra SetFlags::EndCommand

    ;; How long the break is, in milliseconds.
    BREAK_TIME = 233

    ;; The loops of 12 cycles in a millisecond.
    MILLISECOND = 83
.endproc

;; R: resets the port's chip and the hooks, and ends terminal mode.
;; In: Y = the port's chip
;; Also: CMDR (IICREF84)
.proc ResetPort
    sta ChipStatus,y
    lda EightyColumns::FirmwareOff
    asl a

    ; The video firmware's hooks, or without it the Monitor's.
    jsr SetVideoHooks
    bcc EndTerminal
    jsr ResetHooks
    ; Falls into EndTerminal.
.endproc

;; Q: ends terminal mode.
;; Also: CMDQ (IICREF84)
.proc EndTerminal
    clc

    ; Skips the next instruction.
    .byte OPCODE_BCS
.endproc

;; T: starts terminal mode.
;; Also: CMDT (IICREF84)
.proc StartTerminal
    sec
    plx
    jsr SetTerminalMode
    bra SetFlags::EndCommand
.endproc

;; Starts or ends terminal mode, with its cursor and the receiver's interrupt, which fills the serial buffer, and with
;; the keyboard's buffer.
;;
;; It starts it only while the input hook is the port's, and otherwise does nothing. When it is on already, it leaves
;; the mode and the cursor, and does the rest: the interrupts, and both buffers emptied. It leaves interrupts on.
;; In: X = the port, carry = set to start it, clear to end it
;; Keeps: X
;; Also: SETTERM (IICREF84)
.proc SetTerminalMode
    lda Mode,x
    bit #MODE_TERMINAL
    bcc End
    bne SetInterrupts

    ; The compare leaves the carry set when it goes on.
    cpx InputHookHigh
    bne FlushKeys::Return
    ora #MODE_TERMINAL
    ldy CursorBeforeCommand
    sty CursorBeforeTerminal
    ldy #TERMINAL_CURSOR
    bra Store

    ;; Also: STCLR (IICREF84)
    End:
    beq SetInterrupts
    and #<~MODE_TERMINAL
    ldy CursorBeforeTerminal

    ;; The cursor of the mode is the one that comes back after a command.
    ;; Also: STSET (IICREF84)
    Store:
    sta Mode,x
    sty CursorBeforeCommand
    sty EightyColumns::CursorCharacter

    ;; Also: STWASOK (IICREF84)
    SetInterrupts:
    ldy ChipIndex,x
    cli
    php
    sei
    lda ChipCommand,y
    ora #COMMAND_NO_RECEIVE_INTERRUPT
    bcc StoreCommand
    and #<~COMMAND_NO_RECEIVE_INTERRUPT

    ;; Also: CMDT2 (IICREF84)
    StoreCommand:
    sta ChipCommand,y

    ; The carry becomes EXTERNAL_BUFFERED for the keyboard, and the port the buffer's owner.
    lda #0
    ror a
    sta KeyInterruptMode
    bpl SetOwner
    stz WritePosition
    stz ReadPosition
    txa

    ;; Also: CMDT3 (IICREF84)
    SetOwner:
    sta SerialBufferOwner
    plp
    ; Falls into FlushKeys.
.endproc

;; Empties the keyboard's buffer: both positions become the same, the port's number, which is as good as any.
;; In: X = $C1 or $C2
;; Keeps: A, X, Y
;; Entry:
;;   Return = the return, which <Serial::SetTerminalMode> shares
;; Also: FLUSH (IICREF84)
.proc FlushKeys
    stx KeyWritePosition
    stx KeyReadPosition

    ;; Also: STRTS (IICREF84)
    Return:
    rts

    ; Unused.
    .byte $00, $00
.endproc

.endscope

.scope Names continued

;; Goes to the next character of <NameCodes>.
;; In: A = the character before, X = the one's place before
;; Also: ZZNM2 (IICREF84)
.proc NextCharacter
    inx
    jmp DecodeCharacter
.endproc

.endscope

;; The ports' settings at power-up, which the Monitor copies to $0478 up in auxiliary memory: for each port the serial
;; chip's control and command registers, <Serial::Flags> and <Serial::LineWidth>.
;;
;; Port 1, for a printer: 9600 baud, 8 bits and 2 stop bits, no parity, a line feed after each Return, 80 columns. Port
;; 2, for a modem: 300 baud, 8 bits and 1 stop bit, no parity, communications.
;; Also: COMTBL (IICREF84)
PortDefaults:
    .byte %10011110, %00001011, Serial::FLAG_LINE_FEED, 80
    .byte %00010110, %00001011, Serial::FLAG_COMMUNICATIONS, 0
.assert * = $CB30, "The video firmware must start at $CB30."
