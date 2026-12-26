; retrocore: style=strict
;; What the serial ports' commands do, once the characters are known: the line's width, the port's flags, the speed and
;; the format, a break, a reset, and terminal mode with the serial buffer it turns on. The first ROM has this in its one
;; bank, and the later ones in the second.

.scope Serial continued

;; The cursor in terminal mode.
;; Also: TERMCUR (IICREF84)
TERMINAL_CURSOR = '_'

;; Z: turns the commands off, and the line's width with them.
;; Also: CMDZ (IICREF84)
.proc TurnCommandsOff
    plx
    stz LineWidth,x
    lda #0
    .if ROM_VERSION = $FF
    bra RunCommand::StoreCommandCharacter
    .else
    jmp FindLetter::StoreCommandCharacter
    .endif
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
    .if ROM_VERSION = $FF
    bra RunCommand::End
    .else
    jmp FinishCommand
    .endif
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
    .if ROM_VERSION = $FF
    jsr SetVideoHooks
    bcc EndTerminal
    jsr ResetHooks
    .else
    jsr SetBothHooks
    bcc EndTerminal
    jsr ResetBothHooks
    .endif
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

;; Empties the keyboard's buffer: both positions become the same, the port's number, which is as good as any. The third
;; ROM ($03) fails to set the second (<FlushedReadPosition>).
;; In: X = $C1 or $C2
;; Keeps: A, X, Y
;; Entry:
;;   Return = the return, which <Serial::SetTerminalMode> shares
;; Also: FLUSH (IICREF84)
.proc FlushKeys
    stx KeyWritePosition
    stx FlushedReadPosition

    ;; Also: STRTS (IICREF84)
    Return:
    rts
    .if ROM_VERSION = $FF

    ; Unused.
    .byte $00, $00
    .endif
.endproc

.endscope
