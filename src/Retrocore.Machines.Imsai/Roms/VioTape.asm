; retrocore: style=strict
;; The VIOROM monitor's cassette commands, for the MIO board at port 0, for Viorom.asm.
;;
;; A tape's file is a header record and its data records. Each record starts with its type and a length. The header has
;; a name of five characters and the first, last and start addresses, and a data record up to 128 bytes and their
;; checksum. The file starts with 32 bytes of <SYNC_BYTE>.

;; The cassette's commands and routines. A key pressed while a byte is awaited goes back to the monitor's prompt.
.scope Tape

;; The type of a header record.
HEADER_TYPE = $01

;; The type of a record of data that goes where the header says.
DATA_TYPE = $81

;; The characters in a file's name.
NAME_LENGTH = 5

;; The bytes of <SYNC_BYTE> that start a file, after the first.
MORE_SYNC_BYTES = 31

;; X, or X start,end,address: loads a file and calls the program at its start address.
;; Also: EXEC (VIOFM77)
.proc LoadAndRun
    dcr b
    ; Falls into Load.
.endproc

;; L, or L start,end,address: loads a file, where its header says or where the command does, and shows the three
;; addresses. Shows * for each record, or C for one whose sum is wrong.
;;
;; A file without a header does not load, even with the addresses given: <ReadHeader> has read the first record's type
;; by the time it finds that it is not a header's, and the type is then read again.
;; In: B = 1, or 0 to call the program
;; Also: LOAD (VIOFM77)
.proc Load
    push b
    call Console::ReadTwoNumbers
    mov a,d
    ora e
    jz UseHeader

    push h
    push d
    call Console::ReadNumber
    push h
    call ReadHeader
    jnz ReadRecords

    ; Drops the header's addresses.
    pop psw
    pop psw
    pop psw
    jmp ReadRecords
.endproc

;; Loads a file where its header says.
;; Also: HEADER (VIOFM77)
.proc UseHeader
    call ReadHeader
    ; Falls into TypeError.
.endproc

;; Reads the records if a header came, and stops the command with T if not, or for a wrong digit in a tape for the H
;; command. A G there comes with the zero flag set, so it reads the records (<Commands::ReadHexByte>).
;; In: zero = set if a header came
;; Also: ERR2 (VIOFM77)
.proc TypeError
    mvi a,'T'
    jz ReadRecords
    ; Falls into Stop.
.endproc

;; Shows a character and stops the command.
;; In: A = the character
;; Also: ERR1 (VIOFM77)
.proc Stop
    call Terminal::Write
    jmp Monitor::Prompt
.endproc

;; Reads a file's data records, shows its addresses, and calls the program if the command says so.
;;
;; It takes from the stack the start address, then the last, then the first, then the command's B.
;; Also: RDRCRDS (VIOFM77)
.proc ReadRecords
    pop b
    pop h
    pop d
    push b
    push h
    push d

    ; C = the records: a 128th of the length, rounded up, for a file of up to 32K.
    mov a,l
    sub e
    mov l,a
    mov a,h
    sbb d
    mov h,a
    dad h
    mov c,h
    inr c

    ;; Reads a record.
    ;; Also: RDRCRD (VIOFM77)
    NextRecord:
    call ReadByte

    ;; Tests its type, in A. Nothing comes here with a type already read.
    ;; Also: RDRCRD1 (VIOFM77)
    TestType:
    cpi DATA_TYPE
    jnz TypeError
    call ReadByte
    mov b,a
    lxi h,0

    ;; Reads a byte.
    ;; Also: RDATA (VIOFM77)
    NextByte:
    call ReadAndAdd
    stax d
    inx d
    dcr b
    jnz NextByte

    ; The record's own sum, its high byte first, brings the sum of its bytes to 0.
    push d
    xchg
    call ReadWord
    mov h,l
    mov l,a
    dad d
    mov a,h
    ora l
    mvi a,'C'
    cnz Terminal::Write
    jnz Wrong
    mvi a,'*'
    call Terminal::Write
    Wrong:
    pop d
    dcr c
    jnz NextRecord

    call Console::NewLine
    mvi c,3

    ;; Shows an address. The last is the start address.
    ;; Also: LP2 (VIOFM77)
    NextAddress:
    pop h
    call Commands::WriteWord
    dcr c
    jnz NextAddress
    pop psw
    rar
    rc
    pchl
.endproc

;; Reads a file's header, showing its name.
;; Out: zero = set if there is one, which leaves its start address on the stack, over its last and its first
;; Also: RDHEAD (VIOFM77)
.proc ReadHeader
    call FindFile
    call ReadByte
    cpi HEADER_TYPE
    rnz
    call ReadByte
    mvi c,NAME_LENGTH

    ;; Shows a character of the name.
    ;; Also: NM1 (VIOFM77)
    NextCharacter:
    call ReadByte
    call Terminal::Write
    dcr c
    jnz NextCharacter
    mvi c,3

    ;; Puts an address on the stack, under the return address.
    ;; Also: ADDRS (VIOFM77)
    NextAddress:
    call ReadWord
    xthl
    push h
    dcr c
    jnz NextAddress
    call ReadWord
    xra a
    ret
.endproc

;; Finds the start of a file, and stops the command with I if it isn't one.
;; Also: CASINIT (VIOFM77)
.proc FindFile
    call FindByte
    mvi b,MORE_SYNC_BYTES

    ;; Reads another <SYNC_BYTE>.
    ;; Also: CASIN2 (VIOFM77)
    NextByte:
    call ReadByte
    cpi SYNC_BYTE
    mvi a,'I'
    jnz Stop
    dcr b
    jnz NextByte
    ret
.endproc

;; Writes a byte on the cassette. The flags come back as they were.
;; In: A = the byte
;; Keeps: A, B, C, D, E, H, L
;; Also: CASOUT (VIOFM77)
.proc WriteByte
    push psw
    Wait:
    in STATUS_PORT
    ani CASSETTE_READY
    jz Wait
    pop psw
    out CASSETTE_DATA
    ret
.endproc

;; G: writes <SYNC_BYTE> on the cassette until a key is pressed, for the A command to adjust the recorder by.
;; Also: GEN (VIOFM77)
.proc WriteSync
    call Console::ReadNumber
    mvi a,CASSETTE_WRITE
    out STATUS_PORT

    ;; Writes a byte.
    ;; Also: GEN1 (VIOFM77)
    NextByte:
    mvi a,SYNC_BYTE
    call WriteByte
    in STATUS_PORT
    ani KEY_READY
    rnz
    jmp NextByte
.endproc

;; Reads a byte from the cassette.
;; Out: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: CASIN (VIOFM77)
.proc ReadByte
    in STATUS_PORT
    rrc
    rrc
    jc Monitor::Prompt
    rrc
    jnc ReadByte
    in CASSETTE_DATA
    ret
.endproc

;; Reads a byte from the cassette and adds it to a sum.
;; In: HL = the sum
;; Out: A = the byte, HL = the sum with it
;; Keeps: B, C, D, E
;; Also: CASINCK (VIOFM77)
.proc ReadAndAdd
    call ReadByte

    ;; Adds the byte in A.
    ;; Also: CHKSUM (VIOFM77)
    Add:
    push b
    mov c,a
    mvi b,0
    dad b
    pop b
    ret
.endproc

;; A: fills the smallest screen, the top 6 lines of the largest, with what the cassette has, over and over, so that a
;; good recording of <WriteSync>'s bytes stands still while the recorder is adjusted. Each byte's place is first marked
;; with <CURSOR_BLOCK>.
;; Also: ALIGN (VIOFM77)
.proc Align
    call Console::Read
    call FindByte

    ;; Starts at the top.
    ;; Also: ALL4 (VIOFM77)
    NextScreen:
    lxi h,Screen
    lxi d,FEWEST_CHARACTERS + 1

    ;; Shows a byte.
    ;; Also: ALL3 (VIOFM77)
    NextByte:
    dcx d
    mov a,d
    ora e
    jz NextScreen
    mvi m,CURSOR_BLOCK
    call ReadByte
    mov m,a
    inx h
    jmp NextByte
.endproc

;; Reads the cassette by the bit until <SYNC_BYTE> comes, and has the MIO read bytes from there.
;; Also: BYTESET (VIOFM77)
.proc FindByte
    mvi a,CASSETTE_FIND
    out STATUS_PORT

    ;; Reads the last eight bits.
    ;; Also: BYTE1 (VIOFM77)
    NextBit:
    call ReadByte
    cpi SYNC_BYTE
    jnz NextBit
    mvi a,CASSETTE_READ
    out STATUS_PORT
    ret
.endproc

;; Reads two bytes from the cassette, the low one first.
;; Out: HL = the word, A = its high byte
;; Keeps: B, C, D, E
;; Also: CASWD (VIOFM77)
.proc ReadWord
    call ReadByte
    mov l,a
    call ReadByte
    mov h,a
    ret
.endproc

.endscope
