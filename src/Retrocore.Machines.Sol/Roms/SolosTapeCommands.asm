; retrocore: style=strict
;; SOLOS's tape commands, for Solos.asm: GET, XEQ, SAVE and CATALOG, with the reading of a file's name and the error
;; that every command shows.

.scope Commands continued ; the tape commands

;; Reads a file's name from a command into <FileHeader>, and the recorder after it into <TapeUnit>.
;; In: DE = the parameter before it
;; Also: NAMES (SOLSM78)
.proc ReadFileName
    lxi h,FileHeader
    ; Falls into ReadName.
.endproc

;; Reads a file's name from a command into a header, and the recorder after it into <TapeUnit>.
;;
;; The name is up to five characters, padded with zeros; it is all zeros when it is left out. A slash after it comes
;; before the recorder, 1 or 2; without one it is 1. A longer name ends the command with an error.
;; In: DE = the parameter before it, HL = the <TapeHeader>
;; Out: DE = the character after the name, or the recorder's number, A = the recorder's motor, as in <TapeUnit>
;; Also: NAME (SOLSM78)
.proc ReadName
    call NextWord
    mvi b,NAME_LENGTH + 1

    ;; Copies a character.
    ;; Also: NAME1 (SOLSM78)
    NextCharacter:
    ldax d
    cpi Ascii::SP
    jz Pad
    cpi '/'
    jz Pad
    mov m,a
    inx d
    inx h
    dcr b
    jnz NextCharacter
    ; Falls into ShowError: the name is too long.
.endproc

;; Ends a command with an error: puts a question mark on the screen where the command went wrong.
;; In: DE = the character's address in <ScreenMemory>
;; Also: ERR1 (SOLSM78)
.proc ShowError
    xchg
    ; Falls into ShowErrorAt.
.endproc

;; Ends a command with an error, as <ShowError> does.
;; In: HL = the character's address in <ScreenMemory>
;; Also: ERR2 (SOLSM78)
.proc ShowErrorAt
    mvi m,'?'
    jmp Reset
.endproc

;; Pads the name that <ReadName> copied, and reads the recorder's number.
;; In: A = the character that ended the name, DE = its address, HL = where the padding goes, B = how much there is
;; Out: DE = that character, or the recorder's number, A = the recorder's motor, as in <TapeUnit>
;; Also: NFIL (SOLSM78)
.proc Pad
    mvi m,0
    inx h
    dcr b
    jnz Pad

    cpi '/'
    mvi a,DEFAULT_NUMBER
    jnz ToMotor
    inx d
    call SkipBlanks
    sui '0'

    ;; Turns the number into the recorder's motor bit: an odd number is recorder 1, an even one 2.
    ;; Also: DEFLT (SOLSM78)
    ToMotor:
    ani 1
    mvi a,TAPE_1
    jnz Store
    .assert TAPE_2 = TAPE_1 / 2, "Recorder 2's motor bit is the next one down."
    rar                             ; ANI cleared carry

    ;; Stores it.
    ;; Also: STUNT (SOLSM78)
    Store:
    sta TapeUnit
    ret
.endproc

;; XEQ (name(/unit) (addr)): loads a program from a tape, as <Get> does, and runs it at the start address in its header.
;;
;; This byte is the opcode of `mvi a`, which takes <Get>'s first instruction, `xra a`, as its value, $AF: so A, which
;; says whether to run the program, isn't 0.
;; Also: TXEQ (SOLSM78)
.proc GetAndRun
    .byte $3E                       ; `mvi a,$AF`, skipping the XRA
    ; Falls into Get, past its first instruction.
.endproc

;; GET (name(/unit) (addr)): loads a file from a tape, and prints its header. Without a name it loads the first one, and
;; without an address it loads it where its header says.
;; Also: TLOAD (SOLSM78)
.proc Get
    xra a
    push psw                        ; 0 for GET, $AF for XEQ
    lxi h,WantedHeader
    call ReadName
    lxi h,0
    call OptionalNumber

    ;; Finds the file. The header to look for is <WantedHeader>, or <FileHeader> without a name: the tape's headers are
    ;; read into that one, so the first of them matches itself.
    ;; Also: TLOA2 (SOLSM78)
    Load:
    xchg
    lxi h,WantedHeader
    mov a,m
    ora a
    jnz Named
    lxi h,FileHeader

    ;; Reads the file.
    ;; Also: TLOA3 (SOLSM78)
    Named:
    push h
    call TapeSettings
    pop h
    call Tape::ReadBlock
    jc TapeError
    call PrintHeader

    ; Runs a program, if its header allows it: not data, and with a 0 after the name.
    pop psw
    ora a
    rz
    lda FileType
    ora a
    jm TapeError
    lda FileHeader + TapeHeader::TERMINATOR
    ora a
    jnz TapeError
    lhld FileStart
    jmp Run
.endproc

;; SAVE name(/unit) addr1 addr2 (addr3): saves memory from addr1 to addr2 as a file on a tape. Its header says to load
;; it at addr1, or at addr3 if that is there. The type and start address are what the SET command, or the last header
;; read, left in <FileHeader>.
;; Also: TSAVE (SOLSM78)
.proc Save
    call ReadFileName
    call RequiredNumber
    push h
    call RequiredNumber
    xthl                            ; the end on the stack, the start in HL
    push h
    call OptionalNumber
    shld FileAddress

    ; The size is the end less the start, plus 1.
    pop h
    pop d
    push h
    mov a,e
    sub l
    mov l,a
    mov a,d
    sbb h
    mov h,a
    inx h
    shld FileSize
    push h

    call TapeSettings
    lxi h,FileHeader
    call Tape::WriteHeader
    pop d
    pop h
    jmp Tape::WriteData
.endproc

;; Prints ERROR and the last header read from the tape, and returns to SOLOS's commands.
;; Also: TAERR (SOLSM78)
.proc TapeError
    call NewLine
    mvi d,ERROR_TEXT_LENGTH
    lxi h,ErrorText
    call PrintText
    call PrintHeader
    jmp Reset
.endproc

;; What <TapeError> prints.
;; Also: ERRM (SOLSM78)
ErrorText:
    .byte "ERROR "

;; The length of <ErrorText>.
ERROR_TEXT_LENGTH = * - ErrorText

;; CATALOG (/unit): prints the header of each block on a tape, until MODE is pressed. Once ten
;; zeros are read, an error in the rest of them, in the 1 after them or in the header's 16 bytes ends it too.
;; Also: TLIST (SOLSM78)
.proc Catalog
    call ReadFileName
    call NewLine

    ;; Starts the recorder.
    ;; Also: LLIST (SOLSM78)
    StartTape:
    call TapeSettings
    mvi b,1
    call Tape::StartMotor

    ;; Prints the next header whose checksum is right or ignored.
    ;; Also: LIST1 (SOLSM78)
    NextHeader:
    call Tape::ReadHeader
    jc Reset
    jnz NextHeader
    call PrintHeader
    jmp NextHeader
.endproc

;; Puts the recorder and speed the commands use together, for <TapeControl>.
;; Out: A = the recorder's motor and the speed
;; Keeps: B, C, D, E
;; Also: ALOAD (SOLSM78)
.proc TapeSettings
    lxi h,TapeUnit
    lda TapeSpeed
    ora m
    ret
.endproc

;; Prints the name, type, load address and size in <FileHeader>, and starts a new line.
;; Also: NAOUT (SOLSM78)
.proc PrintHeader
    ; The spare byte before the header, the name, the 0 after it and the type: the zeros print as blanks.
    mvi d,1 + TapeHeader::TYPE + 1
    lxi h,FileHeader - 1
    call PrintText
    call PrintBlank

    lhld FileAddress
    call PrintWord
    lhld FileSize
    call PrintWord
    jmp NewLine
.endproc

;; Prints characters from memory, with a blank for each 0.
;; In: HL = the characters, D = how many
;; Keeps: E
;; Also: NLOOP (SOLSM78)
.proc PrintText
    mov a,m
    ora a
    jnz Print
    mvi a,Ascii::SP

    ;; Prints a character.
    ;; Also: CHRLI (SOLSM78)
    Print:
    call PrintCharacter
    inx h
    dcr d
    jnz PrintText
    ret
.endproc

.endscope
