; retrocore: style=strict
;; The VIOROM monitor's keyboard, its numbers and text, and the table of its commands, for Viorom.asm.

;; What the monitor reads and writes.
.scope Console

;; Reads a key, and shows it. Return also moves down a line, and Control-C starts the monitor again.
;; Out: A = the key, or <LINE_FEED> for Return
;; Keeps: B, C, D, E, H, L
;; Also: CHIN (VIOFM77)
.proc Read
    call ReadKey
    cpi CONTROL_C
    jz Monitor::Start
    call Terminal::Write
    cpi RETURN
    cz NewLine
    ret
.endproc

;; Waits for a key.
;; Out: A = the key, with bit 7 clear
;; Keeps: B, C, D, E, H, L
;; Also: CHIN1 (VIOFM77)
.proc ReadKey
    in STATUS_PORT
    ani KEY_READY
    jz ReadKey
    in KEYBOARD_DATA
    ani $7F
    ret
.endproc

    .res 13, 0                      ; unused

;; Reads two hexadecimal numbers. With only one, both are it.
;; Out: HL = the first, DE = the second, A = the character after them
;; Keeps: B, C
;; Also: PARM2 (VIOFM77)
.proc ReadTwoNumbers
    call ReadNumber
    mov d,h
    mov e,l
    cpi LINE_FEED
    rz
    cpi ','
    jz ReadSecond
    cpi ' '
    rnz

    ;; Reads the second.
    ;; Out: DE = it
    ;; Also: PARM3 (VIOFM77)
    ReadSecond:
    xchg
    call ReadNumber
    xchg
    ret
.endproc

;; Moves the cursor to the start of the next line.
;; Out: A = <LINE_FEED>
;; Keeps: B, C, D, E, H, L
;; Also: CRLF (VIOFM77)
.proc NewLine
    mvi a,RETURN
    call Terminal::Write
    mvi a,LINE_FEED
    call Terminal::Write
    ret
.endproc

;; Reads a hexadecimal number, of which the last four digits count, up to a character that isn't a digit.
;; Out: HL = the number, or 0 without a digit, A = the character after it
;; Keeps: B, C, D, E
;; Also: IHEX (VIOFM77)
.proc ReadNumber
    lxi h,0
    NextDigit:
    call Read
    push psw
    call DigitValue
    jnc AddDigit
    pop psw
    ret

    ;; Adds a digit.
    ;; Also: IHEX1 (VIOFM77)
    AddDigit:
    dad h
    dad h
    dad h
    dad h
    add l
    mov l,a
    pop psw
    jmp NextDigit
.endproc

;; Gets the value of a hexadecimal digit, a capital from A to F.
;; In: A = the character
;; Out: A = the value, carry = set if it isn't a digit
;; Keeps: B, C, D, E, H, L
;; Also: ASBI (VIOFM77)
.proc DigitValue
    sui '0'
    rc
    cpi 10
    jc Turn
    sui 'A' - '0'
    rc
    adi 10
    cpi 16

    ;; Makes carry mean an error.
    ;; Also: ASBI1 (VIOFM77)
    Turn:
    cmc
    ret
.endproc

;; Shows two bytes of memory and their address, on a line of their own.
;; In: HL = the address after the first
;; Out: HL = as it was
;; Keeps: B, C, D, E
;; Also: SRCPNT (VIOFM77)
.proc WriteWordAt
    call WriteCell
    mov a,m

    ;; Shows the byte in A.
    ;; Also: SRCPNT1 (VIOFM77)
    WriteLast:
    call WriteHex
    ret
.endproc

;; Shows a byte of memory and its address, on a line of their own.
;; In: HL = the address after it
;; Out: HL = as it was
;; Keeps: B, C, D, E
;; Also: PNTMEM (VIOFM77)
.proc WriteCell
    call NewLine

    ; Shows them where the cursor is.
    WriteAfter:
    dcx h
    call Commands::WriteWord
    mov a,m
    call Commands::WriteByte
    inx h
    ret
.endproc

;; Writes a byte as two hexadecimal digits.
;; In: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: OHEX (VIOFM77)
.proc WriteHex
    push psw
    rrc
    rrc
    rrc
    rrc
    call WriteDigit
    pop psw
    call WriteDigit
    ret
.endproc

;; Writes the low 4 bits of a byte as a hexadecimal digit.
;; In: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: BIAS (VIOFM77)
.proc WriteDigit
    ani $0F

    ; The first DAA leaves a carry, and 0 in the high digit, only for A to F.
    adi $90
    daa
    aci $40
    daa
    call Terminal::Write
    ret
.endproc

;; Writes text on a new line. The firmware doesn't use it.
;; In: HL = the text, which a 0 ends
;; Also: MSG (VIOFM77)
.proc WriteLine
    call NewLine
    ; Falls into WriteText.
.endproc

;; Writes text.
;; In: HL = the text, which a 0 ends
;; Keeps: B, C, D, E
;; Also: MSGNC (VIOFM77)
.proc WriteText
    mov a,m
    ora a
    rz
    call Terminal::Write
    inx h
    jmp WriteText
.endproc

.endscope

; The monitor's table.
.scope Tables continued

;; The monitor's commands.
;; Also: CMDTBL (VIOFM77)
MonitorCommands:
    Entry 'H', Commands::LoadHex
    Entry 'R', Commands::SetBuffer
    Entry 'G', Tape::WriteSync
    Entry 'A', Tape::Align
    Entry 'V', Commands::Verify
    Entry 'I', Commands::Input
    Entry 'O', Commands::Output
    Entry 'T', Commands::Test
    Entry 'J', Commands::Jump
    Entry 'C', Commands::Call
    Entry 'D', Commands::Display
    Entry 'E', Commands::Enter
    Entry 'M', Commands::Move
    Entry 'F', Commands::Fill
    Entry 'U', Commands::Unprotect
    Entry 'P', Commands::Protect
    Entry 'L', Tape::Load
    Entry 'S', Commands::Search
    Entry 'X', Tape::LoadAndRun
    Entry ESCAPE_CODE, Commands::EscapeSequence
    .byte 0

.endscope
