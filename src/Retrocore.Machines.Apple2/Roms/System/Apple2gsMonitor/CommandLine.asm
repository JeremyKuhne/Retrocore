; retrocore: style=strict
;; The Monitor's entry and command line: the older reset, the * prompt, the hexadecimal number reader, the return of the
;; program's speed, and the 65C816's vectors ($FF59-$FFFF).

; Startup: ResetToMonitor, at $FF59.
.scope Startup continued

;; Resets the screen and the hooks (<ResetScreenAndHooks>), then enters the Monitor.
;;
;; At $FF59.
;; Also: OLDRST (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ResetToMonitor
    .assert * = $FF59, "Startup::ResetToMonitor must stay at $FF59."
    jsr ResetScreenAndHooks
    bra EnterMonitor
.endproc

.endscope

;; Prompts with "*" and reads a line.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
.proc ReadCommandLine
    lda #'*'
    sta PromptCharacter
    jmp GetLineAfterReturn
.endproc

;; Enters the Monitor with a beep, with decimal mode cleared.
;;
;; At $FF65. A key that is no command comes here too.
;; Also: MON (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc EnterMonitor
    .assert * = $FF65, "EnterMonitor must stay at $FF65."
    cld
    jmp BeepAndEnter
.endproc

;; The Monitor's command line: gives the saved registers their standard values, prompts with "*", reads a line, and runs
;; its commands, then prompts again.
;;
;; At $FF69, which `CALL -151` enters from BASIC.
;; Entry:
;;   KeepRegisters = prompts, and leaves the saved registers
;;   Prompt = the same, at the address that the earlier Monitors' programs use
;;   NoPrompt = runs the commands in <InputBuffer>
;; Also: MONZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc CommandLine
    .assert * = $FF69, "CommandLine must stay at $FF69."
    jsr Commands::ResetRegisters

    ;; Prompts for a line, and leaves the saved registers.
    KeepRegisters:
    nop

    ;; Prompts for a line, and leaves the saved registers.
    ;;
    ;; At $FF6D.
    ;; Also: MONZ2 (IIGSFR87)
    Prompt:
    .assert * = $FF6D, "CommandLine::Prompt must stay at $FF6D."
    jsr ReadCommandLine

    ;; Runs the commands in <InputBuffer>, from its start.
    ;;
    ;; At $FF70.
    ;; Also: MONZ4 (IIGSFR87)
    NoPrompt:
    .assert * = $FF70, "CommandLine::NoPrompt must stay at $FF70."
    jsr StartLine

    ;; Reads a number and the character after it, and runs that command.
    ;; In: CommandPosition = the index in <InputBuffer>
    ;; Also: NXTITM (A2RM78, A2RM79, IIEROM82, IIETRM85)
    NextItem:
    jsr ReadCommandNumber
    sty CommandPosition
    ldy #Commands::Routines - Commands::Keys

    ;; Looks the character up in the key table, from its end.
    ;; Also: CHRSRCH (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Search:
    dey
    bmi EnterMonitor
    cmp a:Commands::Keys,y
    bne Search

    ; Runs it, then goes on after it.
    jsr Commands::RunCommand
    ldy CommandPosition
    jmp NextItem
.endproc

; Hexadecimal numbers.

;; The decimal digits, which <ReadHexNumber> tells from other characters by their value EOR "0".
DECIMAL_DIGITS = 10

;; The lowest code <ReadHexNumber> gives a letter digit: "A"'s. The codes from it up are "A" to "F".
HEX_LETTER_CODE = (('A' ^ '0') + Commands::KEY_CODE_OFFSET) & $FF

; Commands: the digits of a number, after the command line.
.scope Commands continued

;; Shifts a hexadecimal digit into A2, then copies the number to A1 and A3 and reads on.
;;
;; At $FF8A.
;; In: A = the digit, in bits 0-3
;; Entry:
;;   NextBit = shifts the top bit of A into A2 X + 1 times
;; Also: DIG (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ShiftDigit
    .assert * = $FF8A, "Commands::ShiftDigit must stay at $FF8A."
    ; The digit's 4 bits, from the top of A.
    ldx #3
    asl a
    asl a
    asl a
    asl a

    ;; Shifts the top bit of A into A2 X + 1 times.
    ;; In: A = the bits, X = the count less one
    ;; Also: NXTBIT (A2RM78, A2RM79, IIEROM82, IIETRM85)
    NextBit:
    asl a
    rol Address2
    rol Address2High
    dex
    bpl NextBit
    ; Falls into CopyNumber.
.endproc

;; Copies the number in A2 to A1 and A3, unless a command is waiting for it, then reads the next character.
;;
;; It starts with X = $FF, so that <Address2High>,X is <Address2> in page zero.
;; In: X = $FF
;; Out: X = 1
;; Also: NXTBAS (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc CopyNumber
    lda CommandMode
    bne Next
    lda Address2High,x
    sta Address1High,x
    sta Address3High,x

    ;; The next byte: the high one after the low one, then the next character.
    ;; Also: NXTBS2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Next:
    inx
    beq CopyNumber
    bne ReadHexNumber::NextCharacter
.endproc

.endscope

;; Reads a hexadecimal number of up to four digits from the input line into A2, and returns the character after it as a
;; command code. The command line does not use it (<ReadCommandNumber>).
;;
;; At $FFA7. Each digit also copies the number to A1 and A3 unless a command is waiting (<CommandMode>). The code is
;; (character EOR "0") + $89, as <Commands::Keys> holds them. An apostrophe makes the character after it 8 bits of the
;; number (<Commands::LetterOrQuote>).
;; In: Y = the index in <InputBuffer>
;; Out: A = the code, Y = the index after the character, Address2/Address2High = the number, X = 1 after a digit, 0 when
;;     none
;; Entry:
;;   NextCharacter = reads the next character of the number
;; Also: GETNUM (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ReadHexNumber
    .assert * = $FFA7, "ReadHexNumber must stay at $FFA7."
    ldx #0
    stx Address2
    stx Address2High

    ;; Reads the next character of the number.
    ;;
    ;; At $FFAD.
    ;; In: Y = the index in <InputBuffer>
    ;; Also: NXTCHR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
    NextCharacter:
    .assert * = $FFAD, "ReadHexNumber::NextCharacter must stay at $FFAD."
    jsr NextInputCharacter
    nop

    ; 0 to 9 are digits as they are, and A to F become $FA to $FF.
    eor #'0'
    cmp #DECIMAL_DIGITS
    bcc Commands::ShiftDigit
    ; The carry is set.
    adc #Commands::KEY_CODE_OFFSET - 1
    cmp #HEX_LETTER_CODE
    jmp Commands::LetterOrQuote
.endproc

; Commands: running a routine, after ReadHexNumber.
.scope Commands continued

;; Runs the command at index Y of <Commands::Keys>, by returning to its routine's address minus one.
;;
;; At $FFBE. The routine is entered as <Commands> says.
;; In: Y = the command's index
;; Out: A = CommandMode, Y = 0, CommandMode = 0
;; Keeps: X
;; Also: TOSUB (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc RunCommand
    .assert * = $FFBE, "Commands::RunCommand must stay at $FFBE."
    lda #COMMAND_PAGE
    pha
    lda a:Routines,y
    pha
    lda CommandMode
    ; Falls into ClearMode, which returns to the routine.
.endproc

.endscope

;; Clears <CommandMode>, so that no command is waiting for a number.
;;
;; At $FFC7.
;; Out: Y = 0
;; Keeps: A, X
;; Also: ZMODE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ClearMode
    .assert * = $FFC7, "ClearMode must stay at $FFC7."
    ldy #0
    sty CommandMode
    rts
.endproc

;; Gets an instruction's length, with Y = 0 when it is done, for <GetInstructionLength>.
;; In: A = the opcode, carry = clear for a 65C816 and set for a 6502
.proc GetLengthByProcessor
    ldy #0
    bra ToInstructionLength
.endproc
    ; Unused.
    .byte $EF

;; Starts a line of commands: at the buffer's start, with no command waiting, and at the program's speed
;; (<RestoreSpeed>).
;; Out: Y = 0
.proc StartLine
    stz CommandPosition
    jsr ClearMode
    ; Falls into RestoreSpeed.
.endproc

;; Gives the speed register the program's speed, <ProgramSpeed>.
;;
;; At $FFD6, which the firmware calls in its own bank.
;; Out: A = the register's value
;; Keeps: X, Y
;; Entry:
;;   Merge = sets the register to A with the program's speed
.proc RestoreSpeed
    .assert * = $FFD6, "RestoreSpeed must stay at $FFD6, where the firmware calls it."
    lda SpeedRegister
    and #.lobyte(~SPEED_FAST)

    ;; Sets the speed register to A with the program's speed added.
    ;; In: A = the disk motors' bits
    Merge:
    ora ProgramSpeed
    sta SpeedRegister
    rts
.endproc
    ; Unused.
    .byte $00

; The 65C816's vectors, for native mode and then for emulation mode. The hardware shows ROM here to an interrupt
; whatever the language card shows.

;; The native mode vectors, from $FFE4: COP, BRK, ABORT and NMI, a word that the 65C816 does not use, and IRQ.
NativeVectors:
.assert * = $FFE4, "The native mode vectors must be at $FFE4."
    .word CoprocessorEntry
    .word NativeBreakEntry
    .word AbortEntry
    .word NmiJump
    .word $E2E6
    .word InterruptEntry

;; Goes to <InstructionLength>, for <GetLengthByProcessor>.
.proc ToInstructionLength
    jmp InstructionLength
.endproc
    ; Unused.
    .byte $00

;; The emulation mode vectors, from $FFF4: COP, a word that differs in each ROM and that the 65C816 does not use, ABORT,
;; NMI, reset, and IRQ and BRK.
EmulationVectors:
.assert * = $FFF4, "The emulation mode vectors must be at $FFF4."
    .word CoprocessorEntry
.if ROM_VERSION = 0
    .word $FFF2
.elseif ROM_VERSION = 1
    .word $67E9
.else
    .word $6250
.endif
    .word AbortEntry
    .word NmiJump
    .word Startup::Reset
    .word InterruptEntry
