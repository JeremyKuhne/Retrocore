; retrocore: style=strict
;; 9K BASIC's cassette, for Basic8K.asm.

;; CLOAD and CSAVE, for the MIO's cassette, in the Tarbell way of recording.
.scope Cassette

;; The front panel's lights.
;; Also: SWCH (IMSB8K)
LIGHTS = $FF

;; The cassette's status, and its mode. This is also the port of the terminal's status.
;; Also: CASC (IMSB8K)
CASSETTE_STATUS = TERMINAL_STATUS

;; The cassette's data.
;; Also: CASD (IMSB8K)
CASSETTE_DATA = 0

;; The bit of <CASSETTE_STATUS> that says that the cassette is ready, by a jumper on the MIO.
;; Also: CFLAG (IMSB8K)
CASSETTE_READY = $04

;; Writes the tape.
WRITE_TAPE = $10

;; Reads the tape a byte at a time.
READ_BYTES = $20

;; Reads the tape, and gives a byte after every bit, to find where the bytes start.
READ_BITS = $60

;; What starts a file, after zeros.
TAPE_START = $3C

;; What follows it, <SYNC_COUNT> times, for the reader to find the bytes by.
SYNC = $E6

;; How many <SYNC> bytes there are.
SYNC_COUNT = 32

;; The first byte of a BASIC program's first record.
PROGRAM_FILE = $04

;; The first byte of its other records.
PROGRAM_DATA = $80 | PROGRAM_FILE

;; The most bytes in a record.
RECORD_SIZE = 128

;; The file's first record, which is put together in <LineBuffer>.
;; Members:
;;   NAME = the file's name, with spaces after it
;;   LENGTH = the bytes of the program
.struct FileHeader
    NAME .res 5
    LENGTH .word
.endstruct

;; Waits until the cassette is ready. <STOP_KEY> ends this.
;; Keeps: B, C, D, E, H, L
;; Also: WATCH (IMSB8K)
.proc Wait
    push b
    push d
    push h
    call PollKeys
    pop h
    pop d
    pop b
    in CASSETTE_STATUS
    ani CASSETTE_READY
    jz Wait
    ret
.endproc

;; Reads a byte.
;; Out: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: CASI (IMSB8K)
.proc ReadByte
    call Wait
    in CASSETTE_DATA
    ret
.endproc

;; Writes a record: its kind, its length, its bytes and a checksum, high byte first, which makes their sum 0.
;; In: D = the kind, E = the length, HL = the bytes
;; Out: DE = the address after them
;; Also: RECO (IMSB8K)
.proc WriteRecord
    mov a,d
    call WriteByte
    mov a,e
    call WriteByte
    mov b,e
    xchg
    lxi h,0

    ;; Writes a byte.
    ;; Also: NCHAR (IMSB8K)
    NextByte:
    ldax d
    call WriteByte
    inx d
    call AddToSum
    dcr b
    jnz NextByte
    dcx h
    mov a,h
    cma
    call WriteByte
    mov a,l
    cma
    ; Falls into WriteByte.
.endproc

;; Writes a byte.
;; In: A = the byte
;; Keeps: A, B, C, D, E, H, L
;; Also: CASO (IMSB8K)
.proc WriteByte
    push psw
    call Wait
    pop psw
    out CASSETTE_DATA
    ret
.endproc

;; Adds a byte to the checksum. When that carries it also shows the address.
;; In: A = the byte, HL = the sum, D = the address's high byte
;; Out: HL = the sum
;; Keeps: B, C, D, E
;; Also: CKSUM (IMSB8K)
.proc AddToSum
    add l
    mov l,a
    rnc
    inr h
    ; Falls into ShowAddress.
.endproc

;; Shows the address's high byte on the front panel.
;; Keeps: B, C, D, E, H, L
;; Also: SENSE (IMSB8K)
.proc ShowAddress
    mov a,d
    cma
    out LIGHTS
    ret
.endproc

;; Reads a record. A wrong checksum is a CK error.
;; In: HL = where its bytes go
;; Out: A = its kind, C = its length, DE = the address after the bytes
;; Also: RECI (IMSB8K)
.proc ReadRecord
    call ReadByte
    push psw
    call ReadByte
    mov c,a
    mov b,a
    xchg
    lxi h,0

    ;; Reads a byte.
    ;; Also: RECI1 (IMSB8K)
    NextByte:
    call ReadByte
    stax d
    inx d
    call AddToSum
    dcr b
    jnz NextByte
    push d
    call ReadByte
    mov d,a
    call ReadByte
    mov e,a
    dad d
    mov a,h
    ora l
    jnz ChecksumError
    pop d
    pop psw
    ret
.endproc

;; CSAVE: writes the program to a file. The name's first five characters count.
;; In: HL = the text after the word
;; Also: CSAVE (IMSB8K)
.proc Save
    rst SKIP_SPACES
    mvi a,WRITE_TAPE
    out CASSETTE_STATUS
    push h
    mvi b,255
    xra a

    ;; Writes 255 zeros, and then what starts the file.
    ;; Also: NULS (IMSB8K)
    NextZero:
    call WriteByte
    dcr b
    jnz NextZero
    mvi a,TAPE_START
    call WriteByte
    mvi b,SYNC_COUNT
    mvi a,SYNC

    ;; Writes the <SYNC> bytes.
    ;; Also: SYNCS (IMSB8K)
    NextSync:
    call WriteByte
    dcr b
    jnz NextSync
    lxi h,LineBuffer
    mvi b,.sizeof(FileHeader::NAME)
    pop d

    ;; Copies a character of the name.
    ;; Also: FNAME (IMSB8K)
    CopyCharacter:
    mvi m,' '
    ldax d
    ora a
    jz NextCharacter
    mov m,a
    inx d

    ;; Goes to the next. Then the first record is written.
    ;; Also: BLANK (IMSB8K)
    NextCharacter:
    inx h
    dcr b
    jnz CopyCharacter
    lxi d,Program
    lhld ProgramEnd
    mov a,l
    sub e
    mov l,a
    mov a,h
    sbb d
    mov h,a
    inx h
    push h
    shld LineBuffer + FileHeader::LENGTH
    lxi d,(PROGRAM_FILE << 8) | .sizeof(FileHeader)
    lxi h,LineBuffer
    call WriteRecord
    lxi h,Program

    ;; Writes a record of <RECORD_SIZE> bytes, or of what is left.
    ;; Also: NXTRC (IMSB8K)
    NextRecord:
    xthl
    mov a,h
    ora l
    jz End
    lxi d,-RECORD_SIZE & $FFFF
    dad d
    jc Write
    mov a,l
    ani RECORD_SIZE - 1
    mov e,a
    lxi h,0

    ;; Writes it.
    ;; Also: RITE (IMSB8K)
    Write:
    xthl
    mvi d,PROGRAM_DATA
    call WriteRecord
    xchg
    jmp NextRecord

    ;; Ends the file.
    ;; Also: ERITE (IMSB8K)
    End:
    pop h
    ; Falls into RingBell.
.endproc

;; Rings the terminal's bell, and goes back for a command.
;; Also: BELL (IMSB8K)
.proc RingBell
    mvi a,BELL_CHARACTER
    call ShowCharacter
    jmp Commands::ShowReady
.endproc

;; CLOAD: reads the next BASIC program on the tape. A name after the word isn't looked at.
;; Also: CLOAD (IMSB8K)
.proc Load

    ;; Looks for a <SYNC>.
    ;; Also: NULL1 (IMSB8K)
    Restart:
    mvi a,READ_BITS
    out CASSETTE_STATUS

    ;; Reads until there is one.
    ;; Also: NULLS (IMSB8K)
    NextBit:
    call ReadByte
    out LIGHTS
    cpi SYNC
    jnz NextBit
    mvi a,READ_BYTES
    out CASSETTE_STATUS
    mvi b,SYNC_COUNT - 1

    ;; Reads the others, and the first record. If either is something else, it starts over.
    ;; Also: SYNC (IMSB8K)
    NextSync:
    call ReadByte
    out LIGHTS
    cpi SYNC
    jnz Restart
    dcr b
    jnz NextSync
    lxi h,LineBuffer
    call ReadRecord
    cpi PROGRAM_FILE
    jnz Restart
    lhld LineBuffer + FileHeader::LENGTH
    push h
    lxi h,Program

    ;; Reads a record, until the length is reached. Then the file's name is shown.
    ;; Also: NXTR (IMSB8K)
    NextRecord:
    call ReadRecord
    cpi PROGRAM_DATA
    jnz ChecksumError
    pop h
    mov a,l
    sub c
    mov l,a
    mov a,h
    mvi c,0
    sbb c
    mov h,a
    ora l
    xchg
    push d
    jnz NextRecord
    pop d
    xra a
    mov m,a
    dcx h
    shld ProgramEnd
    sta LineBuffer + FileHeader::LENGTH
    lda LineBuffer
    cpi ' '
    cnz ShowLine
    jmp RingBell
.endproc

.endscope
