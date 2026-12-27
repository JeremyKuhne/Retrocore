; retrocore: style=strict

;; The files of Disk BASIC: opening, reading, writing and closing them, and programs in tokens.
;;
;; A file's block has its mode, its handle, the bytes of its record less 1, a character that was put back, its device,
;; which is the drive here, a byte that isn't used, the place in the buffer, and the flags. The buffer of 256 bytes is
;; after these 9 bytes.

;; Lets a hook's routine take what BASIC's routine has on the stack.
;;
;; It moves the frames of the call between slots, 6 bytes, or 14 when the ROM's slot is expanded, up past those bytes.
;; The call will return to IX in place of BASIC's routine.
;; In: IX = where to return, B in IY = the number of bytes, a high byte
;; Keeps: AF, BC, DE, HL
.proc TakeBasicStack
    EI
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF

    ; The return address in BASIC is above these registers and the call between slots, which has 8 bytes more for a
    ; slot that is expanded.
    LD A,[DiskRomSlot]
    ADD A,A
    LD HL,16
    JR NC,PutReturn
    LD L,24
    PutReturn:
    ADD HL,SP
    PUSH IX
    POP BC
    LD [HL],C
    INC HL
    LD [HL],B
    LD HL,10
    ADD HL,SP
    EX DE,HL
    JR CheckEnd
    MoveFrames:
    PUSH IY
    POP BC
    NextByte:
    LD C,[HL]
    LD A,[DE]
    LD [HL],A
    LD A,C
    LD [DE],A
    INC HL
    INC DE
    DJNZ NextByte
    CheckEnd:
    LD A,[DiskRomSlot]
    ADD A,A
    LD HL,18
    JR NC,Compare
    LD L,26
    Compare:
    ADD HL,SP
    LD A,E
    SUB L
    LD A,D
    SBC A,H
    JR C,MoveFrames
    PopAll:
    POP AF
    PopRegisters:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Takes a file for use, for <HookFileBlock>.
;; Out: HL = the file's block, A = its mode, zero = set if it isn't open
.proc FileBlockHook
    LD IX,ReturnInRam                   ; leave the rest of BASIC's routine out
    LD IY,2 * $100                      ; 2 bytes: the block's address
    CALL TakeBasicStack
    POP HL
    LD A,[HL]
    AND A
    RET
.endproc

;; Takes `LEN=` after the file's number in `OPEN`, for <HookOpenNumber>.
;; In: HL = the text, BASIC's stack = the mode and the device
;; Errors: Syntax error, Illegal function call for a length that isn't 1 to 256
.proc OpenNumberHook
    EI
    LD BC,$0100
    LD [RecordSize],BC
    CALL GetCharacter
    LD A,E
    RET Z

    ; Only a file on a disk, opened without `FOR`, can have it.
    PUSH AF
    PUSH HL
    LD A,[DiskRomSlot]
    ADD A,A
    LD HL,12
    JR NC,Check
    LD L,20
    Check:
    ADD HL,SP
    LD A,[HL]
    CP FILE_RANDOM
    JP NZ,SyntaxError
    INC HL
    LD A,[HL]
    CP DRIVE_LIMIT
    JP NC,SyntaxError
    POP HL
    CALL ExpectCharacter
    .byte TOKEN_FUNCTION
    CALL ExpectCharacter
    .byte FUNCTION_LEN
    CALL ExpectCharacter
    .byte TOKEN_EQUAL
    LD IX,Basic::EvaluateIndex
    CALL CallBasicIx
    DEC DE
    INC D
    DEC D
    JP NZ,IllegalFunctionCallError
    INC DE
    LD [RecordSize],DE
    POP AF
    RET
.endproc

;; Opens a file, for <HookOpenFile>.
;; In: carry = clear for a device that isn't a disk drive, E = the mode, D = the drive, FileName = the name,
;;   HL = the file's block, BASIC's stack = the file's number
;; Errors: File already open, Bad file number, File not found, Too many files
.proc OpenFileHook
    EI
    RET NC
    LD IX,ReturnInRam
    LD IY,$0400                         ; 4 bytes: AF and HL
    CALL TakeBasicStack
    CALL CheckNotOpen
    LD [CurrentFile],HL

    ; No handle, no record size, nothing put back, the drive, and an empty buffer.
    INC HL
    INC HL
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],D
    INC HL
    INC HL
    LD [HL],A
    LD A,E
    PUSH AF
    AND FILE_TOKENS | FILE_OUTPUT
    JR Z,NotOutput
    CreateFile:
    XOR A
    LD B,A
    LD C,DOS_CREATE
    CALL CallWithPath
    SetHandle:
    POP AF                              ; the mode
    LD HL,[CurrentFile]
    LD [HL],A
    INC HL
    LD [HL],B
    POP AF
    POP HL
    RET
    NotOutput:
    LD A,E
    CP FILE_RANDOM
    JR NZ,NotRandom
    LD HL,[CurrentFile]
    INC HL
    INC HL
    LD A,[RecordSize]
    DEC A
    LD [HL],A
    LD DE,[PathBuffer]
    XOR A
    LD C,DOS_OPEN
    CALL SearchNext::Call
    JR C,CreateFile                     ; there is no such file: make it
    JR SetHandle
    NotRandom:
    CP FILE_INPUT
    JR NZ,Append
    XOR A
    LD C,DOS_OPEN
    CALL CallWithPath

    ; For a program to load or a file to read, look at the first byte.
    LD HL,ProgramLoadFlag
    XOR A
    CP [HL]
    LD [HL],A
    JR NZ,SetHandle                     ; the caller has asked for no such look
    POP AF
    LD HL,[CurrentFile]
    LD [HL],A
    INC HL
    LD [HL],B
    DEC HL
    EX DE,HL
    LD HL,FILE_POSITION
    ADD HL,DE
    LD [HL],$FF                         ; the next byte is a new buffer's first
    PUSH HL
    EX DE,HL
    CALL ReadFileByte
    POP HL                              ; the byte goes back
    DEC HL
    DEC HL
    DEC HL
    LD [HL],A
    INC A
    JR NZ,Finish

    ; It is a program saved in tokens.

    ; It is a program in tokens.
    INC HL
    INC HL
    INC HL
    INC HL
    LD [HL],FILE_TOKENS
    Finish:
    POP AF
    POP HL
    RET

    ; Read the file up to a control Z or its end, and then go on writing there.
    Append:
    XOR A
    LD C,DOS_OPEN
    CALL CallWithPath
    POP AF
    LD HL,[CurrentFile]
    LD [HL],FILE_INPUT
    INC HL
    LD [HL],B
    DEC HL
    EX DE,HL
    LD HL,FILE_POSITION
    ADD HL,DE
    LD [HL],$FF
    EX DE,HL
    LD BC,0
    LD E,C
    LD D,B
    ;; Counts the bytes in DE and BC.
    NextByte:
    PUSH HL
    PUSH DE
    PUSH BC
    CALL ReadFileByte
    POP BC
    POP DE
    POP HL
    JR C,AtEnd
    INC BC
    LD A,C
    OR B
    JR NZ,NextByte
    INC DE
    JR NextByte
    AtEnd:
    PUSH BC
    LD [HL],FILE_OUTPUT
    INC HL
    LD B,[HL]
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    XOR A
    LD [HL],A
    POP HL                              ; DE and HL are the place now
    LD C,DOS_SEEK
    CALL FunctionsJump
    POP AF
    POP HL
    RET
.endproc

;; Reads a file's next byte, for <HookFileIn>.
.proc FileInHook
    LD IX,ReturnInRam
    LD IY,6 * $100
    CALL TakeBasicStack
    CALL ReadFileByte
    JP TakeBasicStack::PopRegisters
.endproc

;; Reads a file's next byte.
;; In: HL = the file's block
;; Out: A = the byte, carry = set at the end, with a control Z
;; Errors: Bad file mode
.proc ReadFileByte
    PUSH HL
    LD A,[HL]
    CP FILE_INPUT
    JP NZ,BadFileModeError
    LD E,L
    LD D,H
    INC HL
    INC HL
    INC HL

    ; Was one put back?
    LD A,[HL]
    AND A
    JR NZ,HaveByte

    ; Read 256 more bytes, if the buffer is used up.
    INC HL
    INC HL
    INC HL
    INC [HL]
    LD A,[HL]
    INC HL
    INC HL
    INC HL
    JR NZ,TakeByte
    PUSH HL
    EX DE,HL
    INC HL
    LD B,[HL]
    LD HL,$0100
    LD C,DOS_READ
    CALL FunctionsJump
    JR Z,HaveBytes
    CP DOSERR_EOF
    JP NZ,ReportDosError
    POP HL
    LD [HL],CHAR_END_OF_FILE
    JR GetByte
    HaveBytes:
    LD C,L
    LD B,H
    DEC H                               ; 1 for 256 bytes, or 0
    LD A,L
    OR H
    POP HL
    JR Z,TakeByte

    ; Fewer bytes than that go to the end of the buffer, so that the place can count up to 0 as always.
    PUSH HL
    LD E,L
    LD D,H
    INC D
    DEC DE
    ADD HL,BC
    LD A,C
    DEC HL
    LDDR
    DEC HL
    DEC HL
    NEG
    LD [HL],A                           ; the place
    POP HL
    TakeByte:
    LD C,A
    LD B,0
    ADD HL,BC
    GetByte:
    LD A,[HL]
    HaveByte:
    SUB CHAR_END_OF_FILE
    SUB 1                               ; carry for a control Z
    LD A,[HL]
    POP HL
    INC HL
    INC HL
    INC HL
    LD [HL],0
    RET NC
    LD [HL],A                           ; it stays there, for the next call
    RET
.endproc

;; Puts a character back into a file, for <HookReturnFileByte>.
;; In: C = the character, HL = the file's block
.proc ReturnByteHook
    EI

    ; Return to where BASIC restores its registers.
    PUSH HL
    LD A,[DiskRomSlot]
    ADD A,A
    LD HL,8
    JR NC,PutReturn
    LD L,16
    PutReturn:
    ADD HL,SP
    LD [HL],<Basic::RestoreAfterPutBack
    INC HL
    LD [HL],>Basic::RestoreAfterPutBack
    POP HL
    INC HL
    INC HL
    INC HL
    LD [HL],C
    RET
.endproc

;; Writes a byte to a file, for <HookFileOut>.
;; Errors: Bad file mode
.proc FileOutHook
    LD IX,ReturnInRam
    LD IY,8 * $100
    CALL TakeBasicStack
    LD A,[HL]
    CP FILE_OUTPUT
    JP NZ,BadFileModeError
    POP AF
    PUSH AF
    CALL WriteFileByte
    JP TakeBasicStack::PopAll
.endproc

;; Closes a file, for <HookCloseFile>.
.proc CloseFileHook
    LD IX,ReturnInRam
    LD IY,4 * $100
    CALL TakeBasicStack

    ; A file written to gets a control Z at its end, but not a program in tokens.
    POP HL                              ; HL is the file's block
    LD A,[HL]
    SUB FILE_OUTPUT
    JR NZ,Close
    PUSH HL
    LD HL,ProgramLoadFlag
    CP [HL]                             ; not 0 if the file isn't to get a control Z
    LD [HL],A
    POP HL
    JR NZ,Close
    LD [HL],FILE_RANDOM
    LD A,CHAR_END_OF_FILE
    CALL WriteFileByte
    CALL NZ,WriteBuffer

    ; Close the file, and clear its mode and its handle.
    Close:
    XOR A
    CP [HL]
    LD [HL],A
    PUSH AF
    INC HL
    LD B,[HL]
    LD DE,FILE_POSITION
    ADD HL,DE
    LD [HL],A
    LD L,A
    LD H,A
    LD [CurrentFile],HL
    LD C,DOS_CLOSE
    CALL CallOrReport
    POP AF
    POP HL
    RET
.endproc

;; Puts a byte into a file's buffer, and writes the buffer once it is full.
;; In: A = the byte, HL = the file's block
;; Out: F = Z if the buffer was written
;; Keeps: HL
.proc WriteFileByte
    PUSH HL
    LD BC,FILE_POSITION
    ADD HL,BC
    LD C,[HL]
    INC [HL]
    INC HL
    INC HL
    INC HL
    ADD HL,BC
    LD [HL],A
    POP HL
    RET NZ                              ; the buffer isn't full
.endproc

;; Writes a file's buffer.
;; In: HL = the file's block, with 1 to 255 for the bytes there or 0 for 256
;; Keeps: HL
.proc WriteBuffer
    PUSH HL
    INC HL
    LD B,[HL]
    LD DE,FILE_POSITION - 1
    ADD HL,DE
    LD A,[HL]
    INC HL
    INC HL
    INC HL
    EX DE,HL
    DEC A                               ; that many bytes less 1
    LD L,A
    LD H,0
    INC HL
    LD C,DOS_WRITE
    CALL CallOrReport
    POP HL
    RET
.endproc
