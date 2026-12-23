; retrocore: style=strict
;; The VIOROM monitor's commands but for the cassette's, for Viorom.asm.

;; The monitor's commands. Each starts after its letter has been read, with B = 1, and returns to the prompt.
.scope Commands

;; J address: jumps to a program.
;; Also: JUMP (VIOFM77)
.proc Jump
    pop d
    ; Falls into Call.
.endproc

;; C address: calls a routine, which can return to the prompt.
;; Also: CALL1 (VIOFM77)
.proc Call
    call Console::ReadNumber
    pchl
.endproc

;; E address: shows a byte of memory and takes another for it. After a new byte or none, Return ends, - goes back to the
;; byte before, and anything else on to the next. The digits shift into the old byte, so with one digit the old low
;; digit becomes the high one.
;; Also: ENTR (VIOFM77)
.proc Enter
    call Console::ReadNumber
    NextByte:
    call Console::NewLine
    call WriteWord
    mov a,m
    mov e,a
    call WriteByte
    xchg
    call Console::ReadNumber::NextDigit
    xchg
    mov m,e
    dcx h
    cpi LINE_FEED
    rz
    cpi '-'
    jz NextByte
    inx h
    inx h
    jmp NextByte
.endproc

;; D start,end: shows memory, 16 bytes on a line or 8 on one of 40 columns. Waits for a key after 24 lines, or 12.
;; Also: DISP (VIOFM77)
.proc Display
    call ReadRange
    NextPage:
    lda Command
    rrc
    rrc
    mvi d,12
    jc NextLine
    mvi d,24

    ;; Shows a line, unless a key is pressed.
    ;; Also: DISP2 (VIOFM77)
    NextLine:
    call Console::NewLine
    in STATUS_PORT
    ani KEY_READY
    rnz
    mvi e,8
    lda Command
    rrc
    jc WriteAddress
    mvi e,16
    WriteAddress:
    call WriteWord

    ;; Shows a byte.
    ;; Also: DISP1 (VIOFM77)
    NextByte:
    mov a,m
    call WriteByte
    inx h
    dcx b
    mov a,b
    ora c
    rz
    dcr e
    jnz NextByte
    dcr d
    jnz NextLine
    call Console::Read
    jmp NextPage
.endproc

;; ESC: reads the character after an ESC, which the terminal already has. The sequence that places the cursor needs
;; two more, which the prompt's own Return and line feed are taken for. <Controls::Place> then puts the cursor far
;; outside the screen, and the prompt's ? goes into RAM.
;; Also: ESCAP (VIOFM77)
.proc EscapeSequence
    call Console::Read
    ret
.endproc

;; Writes a byte as two hexadecimal digits, and a space.
;; In: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: OHEXB (VIOFM77)
.proc WriteByte
    call Console::WriteHex
    mvi a,' '
    call Terminal::Write
    ret
.endproc

;; Writes a word as four hexadecimal digits, and a space.
;; In: HL = the word
;; Keeps: B, C, D, E, H, L
;; Also: OHEXHL (VIOFM77)
.proc WriteWord
    mov a,h
    call Console::WriteHex
    mov a,l
    call WriteByte
    ret
.endproc

;; P start,end: protects the 1K blocks of RAM 4A boards.
;; Also: PROT (VIOFM77)
.proc Protect
    inr b
    ; Falls into Unprotect.
.endproc

;; U start,end: lets 1K blocks of RAM 4A boards be written.
;; In: B = 1, or 2 to protect them
;; Also: UNPRT (VIOFM77)
.proc Unprotect
    call Console::ReadTwoNumbers

    ;; Puts what to do in the low bits of the blocks' numbers.
    ;; Also: MEMP (VIOFM77)
    MakeCommands:
    mov a,d
    ani BLOCK_BITS
    ora b
    mov d,a
    mov a,h
    ani BLOCK_BITS
    ora b

    ;; Does a block.
    ;; Also: PROT1 (VIOFM77)
    NextBlock:
    out PROTECTION_PORT
    cmp d
    rz
    adi 4
    jmp NextBlock
.endproc

;; The bits of an address's high byte that are its 1K block's number.
BLOCK_BITS = $FC

;; H: loads a tape in Intel's hexadecimal format from the keyboard's port, until a record without data. The characters
;; are shown as they come, and C if a record's sum is wrong, which ends it.
;;
;; It doesn't work: <ReadHexByte> gives the sum of the bytes so far, not the byte, and keeps the sum in D, which has
;; the count of data bytes here. So a record goes to the wrong address, with the wrong bytes.
;; Also: INTEL (VIOFM77)
.proc LoadHex
    call Console::Read
    sbi ':'
    jnz LoadHex
    mov d,a
    call ReadHexByte
    ora a
    rz
    mov d,a
    call ReadHexByte
    mov h,a
    call ReadHexByte
    mov l,a
    call ReadHexByte

    ;; Reads a byte of data and stores it.
    ;; Also: DATA (VIOFM77)
    NextByte:
    call ReadHexByte
    mov m,a
    inx h
    dcr d
    jnz NextByte
    call ReadHexByte
    jz LoadHex
    mvi a,'C'
    call Terminal::Write
    ret
.endproc

;; Reads two hexadecimal digits. Anything else stops the command, but for G: <Console::DigitValue> leaves the zero flag
;; set for it, and <Tape::TypeError> then reads the cassette.
;; In: D = a sum
;; Out: A = the sum with the byte added, D = the same, E = the byte, zero = set if the sum is 0
;; Also: IBYTE (VIOFM77)
.proc ReadHexByte
    call Console::Read
    call Console::DigitValue
    jc Tape::TypeError
    add a
    add a
    add a
    add a
    mov e,a
    call Console::Read
    call Console::DigitValue
    jc Tape::TypeError
    add e
    mov e,a
    add d
    mov d,a
    ret
.endproc

;; Reads the first and last addresses of a range, and works out its length.
;; Out: HL = the first, BC = the length, DE = the last, A = the character after them
;; Also: SIZE (VIOFM77)
.proc ReadRange
    call Console::ReadTwoNumbers
    push psw
    mov a,e
    sub l
    mov c,a
    mov a,d
    sbb h
    mov b,a
    inx b
    pop psw
    ret
.endproc

;; M start,end,destination: copies memory.
;; Also: MOVE (VIOFM77)
.proc Move
    call ReadRangeAndNumber

    ;; Copies it.
    ;; Also: MOVE1 (VIOFM77)
    Copy:
    call Memory::Copy
    ret
.endproc

;; F start,end,byte: fills memory, by copying the first byte on.
;; Also: FILL (VIOFM77)
.proc Fill
    call ReadRangeAndNumber
    mov a,e
    mov m,a
    dcx b
    mov d,h
    mov e,l
    inx d
    jmp Move::Copy
.endproc

;; T start,end: tests memory with every value in each byte, which it puts back. The first byte that fails is shown,
;; with what it has and what it should have, and ends the test. It is left with the value that failed.
;;
;; The byte at the end address is not tested, but with only one address, or two that are the same, the count passes 0
;; and the test goes on until a byte fails or a key is pressed.
;; Also: MEMTEST (VIOFM77)
.proc Test
    call ReadRange
    dcx b

    ;; Tests a byte.
    ;; Also: MEM2 (VIOFM77)
    NextByte:
    xra a
    mov d,m

    ;; Tests a value.
    ;; Also: MEM1 (VIOFM77)
    NextValue:
    mov m,a
    cmp m
    jnz Failed
    dcr a
    jnz NextValue
    mov m,d
    in STATUS_PORT
    ani KEY_READY
    rnz
    inx h
    dcx b
    mov a,b
    ora c
    jnz NextByte
    ret

    ;; Shows the byte that failed.
    ;; Also: MEMERR (VIOFM77)
    Failed:
    inx h
    mov e,a
    call Console::WriteCell
    mov a,e
    jmp Console::WriteWordAt::WriteLast
.endproc

;; I port: reads a port and shows the byte. It builds the IN in RAM, at the address that the R command gave.
;; Also: INPORT (VIOFM77)
.proc Input
    dcr b
    ; Falls into Output.
.endproc

;; O port,byte: writes a byte to a port. It builds the OUT in RAM, at the address that the R command gave.
;; In: B = 1, or 0 to read the port
;; Also: OUTPORT (VIOFM77)
.proc Output
    call Console::ReadTwoNumbers

    ; Makes OUT_OPCODE for 1, and IN's, 8 more, for 0.
    mov a,b
    rlc
    rlc
    rlc
    xri $08
    ori OUT_OPCODE
    mov d,l
    lhld InstructionBuffer
    mov m,a
    cmp m
    rnz
    push h
    inx h
    mov m,d
    inx h
    mvi m,RET_OPCODE
    lxi h,Done
    xthl
    mov a,b
    ora a
    mov a,e
    pchl

    ;; Shows the byte that a port gave.
    ;; Also: IORET (VIOFM77)
    Done:
    rnz
    call WriteByte
    ret
.endproc

;; The 8080's OUT.
OUT_OPCODE = $D3

;; The 8080's RET.
RET_OPCODE = $C9

;; R address: says where <Input> and <Output> have three bytes of RAM.
;; Also: RAMFND (VIOFM77)
.proc SetBuffer
    call Console::ReadNumber
    shld InstructionBuffer
    ret
.endproc

;; V start,end,other: compares memory with other memory, and shows the bytes that differ.
;; Also: CMPBLK (VIOFM77)
.proc Verify
    call ReadRangeAndNumber

    ;; Compares a byte.
    ;; Also: CMPBLK1 (VIOFM77)
    NextByte:
    ldax d
    cmp m
    inx h
    inx d
    jz Same
    call Console::WriteCell
    xchg
    call Console::WriteCell::WriteAfter
    xchg

    ;; Goes on, unless a key is pressed.
    ;; Also: CMPB1 (VIOFM77)
    Same:
    dcx b
    mov a,b
    ora c
    rz
    in STATUS_PORT
    ani KEY_READY
    rnz
    jmp NextByte
.endproc

;; S start,end,word,mask: looks for a word with its high byte first in memory, and shows where it is. Memory's
;; words are ANDed with the mask, or not without one, and the word is not.
;; Also: SEARCH (VIOFM77)
.proc Search
    call ReadRangeAndNumber
    push h
    lxi h,-1 & $FFFF
    cpi LINE_FEED
    cnz Console::ReadNumber
    xthl

    ;; Compares a word. The mask is on the stack.
    ;; Also: SEARCH1 (VIOFM77)
    NextByte:
    mov a,m
    xthl
    ana h
    cmp d
    xthl
    inx h
    jnz Different
    mov a,m
    xthl
    ana l
    cmp e
    xthl
    cz Console::WriteWordAt

    ;; Goes on to the next byte.
    ;; Also: CMP16 (VIOFM77)
    Different:
    dcx b
    mov a,b
    ora c
    jnz NextByte
    pop b
    ret
.endproc

;; Reads the first and last addresses of a range, and another number.
;; Out: HL = the first, BC = the length, DE = the number, A = the character after them
;; Also: PARM4 (VIOFM77)
.proc ReadRangeAndNumber
    call ReadRange
    jmp Console::ReadTwoNumbers::ReadSecond
.endproc

.endscope

;; The copy that the terminal and the monitor share.
.scope Memory

;; Copies bytes from the first to the last.
;; In: HL = the first byte, DE = where it goes, BC = the count, which may be 0
;; Out: HL = the address after the last byte, DE = the one after where it went, BC = 0
;; Also: MVCUP (VIOFM77)
.proc Copy
    mov a,b
    ora c
    rz
    mov a,m
    stax d
    dcx b
    inx h
    inx d
    jmp Copy
.endproc

.endscope
