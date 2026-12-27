; retrocore: style=strict

;; Disk BASIC's files ($66A4-$6A6C): what the hooks of `OPEN`, `CLOSE`, `SAVE`, `LOAD` and the reads and writes of files
;; do.
;;
;; BASIC's block for a file has the address of its <ControlBlock> in bytes 1 and 2, a character put back in byte 3, the
;; drive in byte 4, the place in the buffer in byte 6 and the flags in byte 7. A file read or written in order has
;; records of one byte, 256 at a time.

;; Takes a file for use, for <HookFileBlock>.
;; Out: HL = the file's block, A = its mode, zero = set if it isn't open
.proc FileBlockHook
    LD IX,ReturnInRam
    LD IY,$0200                         ; 2 bytes: the block's address
    CALL TakeBasicStack
    POP HL
    LD A,[HL]
    AND A
    RET
.endproc

;; Takes `LEN=` after the file's number in `OPEN`, for <HookOpenNumber>.
;; In: HL = the text, E = the file's number, BASIC's stack = the mode and the device
;; Out: A = the file's number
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
    .byte TOKEN_FUNCTION                ; the function's token: `LEN`
    CALL ExpectCharacter
    .byte FUNCTION_LEN | $80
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
;; In: carry = clear for a device that isn't a disk drive, E = the mode, D = the drive, FileName = the name, HL = the
;;   file's block, BASIC's stack = the file's number
;; Errors: File already open, Bad file name, Bad file number, File not found, Too many files
.proc OpenFileHook
    EI
    RET NC
    LD IX,ReturnInRam
    LD IY,$0400                         ; 4 bytes: AF and HL
    CALL TakeBasicStack
    CALL CheckFileName
    CALL IsFileOpen
    JP Z,FileAlreadyOpenError
    LD [CurrentFile],HL
    LD A,E
    CP FILE_RANDOM
    JR Z,HasSize
    LD BC,1
    LD [RecordSize],BC

    ; Find the file's control block, and note it in the file's block.
    HasSize:
    POP AF
    PUSH AF
    PUSH HL
    PUSH DE
    LD HL,FileLimit
    CP [HL]
    JP NC,BadFileNumberError
    LD BC,.sizeof(ControlBlock)
    LD E,A
    LD D,B
    LD HL,[ControlBlocks]
    CALL Multiply::AddTo
    XOR A
    LD HL,ControlBlock::EXTENT
    ADD HL,BC
    LD [HL],A
    POP DE
    POP HL
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD [HL],A
    INC HL
    LD [HL],D
    INC HL
    INC HL
    LD [HL],A
    CALL FindInDirectory
    PUSH BC
    PUSH DE
    LD A,D
    LD [BC],A
    LD E,C
    LD D,B
    INC DE
    CALL CopyFileName::CopyTo
    POP DE
    POP BC
    LD A,E
    JR NZ,Exists                        ; is it on the disk?

    ; No. That is an error unless it is written to.
    AND TOKENS_MODE | FILE_RANDOM | FILE_OUTPUT
    JP Z,FileNotFoundError
    Create:
    PUSH DE
    PUSH BC
    LD E,C
    LD D,B
    CALL CreateFile
    AND A
    JP NZ,TooManyFilesError
    POP HL
    CALL StartControlBlock
    POP DE
    LD HL,[CurrentFile]
    LD [HL],E
    Done:
    POP AF
    POP HL
    RET
    Exists:
    CP FILE_APPEND
    JR Z,Append
    CP FILE_OUTPUT
    JR Z,Create
    CP TOKENS_MODE
    JR Z,Create

    ; Open it for input or random records.
    PUSH DE
    PUSH BC
    LD E,C
    LD D,B
    CALL OpenFile
    POP HL
    CALL StartControlBlock
    POP DE
    LD HL,[CurrentFile]
    LD [HL],E
    LD A,E
    CP FILE_RANDOM
    JR Z,Done

    ; For input, look at the first byte, but not for `BLOAD`.
    PUSH HL
    LD HL,ProgramLoadFlag
    XOR A
    CP [HL]
    LD [HL],A
    POP HL
    JR NZ,Done
    LD BC,FILE_POSITION
    ADD HL,BC
    PUSH HL
    LD [HL],$FF                         ; the buffer is used up
    LD HL,[CurrentFile]
    CALL ReadFileByte
    POP HL                              ; the byte goes back
    DEC HL
    DEC HL
    DEC HL
    LD [HL],A
    CP PROGRAM_BYTE
    JR NZ,Done

    ; It is a program saved in tokens.
    INC HL
    INC HL
    INC HL
    INC HL
    LD [HL],FILE_TOKENS
    Finish:
    JR Done

    ; To append, read up to the end, and then go back to the start of the last 256 bytes.
    Append:
    PUSH BC
    LD E,C
    LD D,B
    CALL OpenFile
    POP HL
    PUSH HL
    CALL StartControlBlock
    LD HL,[CurrentFile]
    LD [HL],FILE_INPUT
    LD BC,FILE_POSITION
    ADD HL,BC
    LD [HL],$FF
    LD HL,[CurrentFile]
    ReadToEnd:
    PUSH HL
    CALL ReadFileByte
    POP HL
    JR NC,ReadToEnd
    LD [HL],FILE_OUTPUT
    POP HL
    LD BC,ControlBlock::RANDOM
    ADD HL,BC
    LD C,4
    PUSH HL
    SCF
    NextByte:
    LD A,[HL]
    SBC A,B
    LD [HL],A
    INC HL
    DEC C
    JR NZ,NextByte
    POP HL
    INC C                               ; only the low byte
    JR NC,ClearLow
    LD C,4                              ; the file is empty
    ClearLow:
    CALL StartControlBlock::ClearNext
    JR Finish
.endproc

;; Sets a control block to the file's start, with records of <RecordSize>.
;; In: HL = the control block
.proc StartControlBlock
    LD BC,ControlBlock::EXTENT
    ADD HL,BC
    LD [HL],B
    INC HL
    LD [HL],B
    INC HL
    LD BC,[RecordSize]
    LD [HL],C
    INC HL
    LD [HL],B
    LD BC,ControlBlock::RECORD-ControlBlock::RECORD_SIZE-1
    ADD HL,BC
    LD C,5                              ; the record and the random record
    ;; Clears C bytes at HL, with B = 0.
    ClearNext:
    LD [HL],B
    INC HL
    DEC C
    JR NZ,ClearNext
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
    JR NZ,GiveByte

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
    LD [TransferAddress],HL
    EX DE,HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,256
    CALL ReadRecordBlock

    ; Fewer than that: a control Z ends them.
    LD E,L
    LD D,H
    DEC H
    LD A,L
    OR H
    POP HL
    JR Z,TakeByte
    PUSH HL
    ADD HL,DE
    LD [HL],CHAR_END_OF_FILE
    POP HL
    XOR A
    TakeByte:
    LD C,A
    LD B,0
    ADD HL,BC
    LD A,[HL]

    ; The end stays put back, for the next read.
    GiveByte:
    LD B,A
    SUB CHAR_END_OF_FILE
    SUB 1
    LD A,B
    POP HL
    INC HL
    INC HL
    INC HL
    LD [HL],0
    RET NC
    LD [HL],A
    RET
.endproc

;; Puts a character back into a file, for <HookReturnFileByte>.
;; In: C = the character, HL = the file's block
.proc ReturnByteHook
    EI

    ; Return to where BASIC goes on once it put the character back.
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

;; Writes a byte to a file, and the buffer to the disk when it is full.
;; In: A = the byte, HL = the file's block
;; Out: zero = set if the buffer was full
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
    RET NZ
.endproc

;; Writes a file's buffer to the disk.
;; In: HL = the file's block
;; Keeps: HL
.proc WriteFileBuffer
    PUSH HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD BC,FILE_POSITION-2
    ADD HL,BC
    LD A,[HL]
    INC HL
    INC HL
    INC HL
    LD [TransferAddress],HL
    AND A
    LD L,A
    LD H,B
    JR NZ,Write
    INC H                               ; 0 for 256
    Write:
    CALL WriteFile0::WriteTo
    POP HL
    RET
.endproc

;; Closes a file, for <HookCloseFile>.
.proc CloseFileHook
    LD IX,ReturnInRam
    LD IY,4 * $100
    CALL TakeBasicStack

    ; A file written to gets a control Z at its end, but not a program in tokens.
    POP HL
    LD A,[HL]
    SUB FILE_OUTPUT
    JR NZ,Close
    PUSH HL
    LD HL,ProgramLoadFlag
    CP [HL]
    LD [HL],A
    POP HL
    JR NZ,Close
    LD [HL],FILE_RANDOM
    LD A,CHAR_END_OF_FILE
    CALL WriteFileByte
    CALL NZ,WriteFileBuffer
    Close:
    PUSH HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    CALL CloseFile
    POP HL
    PUSH HL
    LD DE,FILE_FLAGS
    ADD HL,DE
    LD [HL],D
    LD L,D
    LD H,D
    LD [CurrentFile],HL
    POP HL
    INC [HL]
    DEC [HL]
    LD [HL],D
    POP HL
    RET
.endproc

;; Saves the program in tokens, for <HookSaveTokens>.
.proc SaveTokensHook
    CALL SkipBasic
    PUSH HL
    LD IX,Basic::ToNumbers
    CALL CallBasicIx
    LD A,PROGRAM_BYTE
    CALL WriteFirstByte
    LD HL,[ProgramStart]
    LD [TransferAddress],HL
    EX DE,HL
    LD HL,[VariablesStart]
    AND A
    SBC HL,DE
    CALL WriteFile0
    LD [LoadFlags],A
    POP HL
    LD IX,Basic::CloseFile
    JP CallBasicIx
.endproc

;; Loads a program in tokens, for <HookLoadTokens>.
;; Errors: Bad file mode, Out of memory
.proc LoadTokensHook
    LD IX,Basic::EndLoad
    LD IY,2 * $100
    CALL TakeBasicStack
    POP AF
    JP Z,BadFileModeError
    LD IX,Basic::CloseAllFiles
    CALL CallBasicIx

    ; It must fit, with 147 bytes left.
    LD HL,[ControlBlocks]
    PUSH HL
    CALL StartControlBlock
    POP HL
    PUSH HL
    LD BC,ControlBlock::SIZE+3
    ADD HL,BC
    LD A,[HL]
    AND A
    JP NZ,OutOfMemoryError
    DEC HL
    OR [HL]
    JP NZ,OutOfMemoryError
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    LD HL,[ProgramStart]
    ADD HL,DE
    JP C,OutOfMemoryError
    LD BC,$0093
    ADD HL,BC
    JP C,OutOfMemoryError
    SBC HL,SP
    JP NC,OutOfMemoryError

    ; Read the byte before it again, and then all of it.
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    CALL ReadByte
    LD HL,[ProgramStart]
    LD [TransferAddress],HL
    POP HL
    DEC HL
    CALL ReadRecordBlock
    LD DE,[ProgramStart]
    ADD HL,DE
    LD [VariablesStart],HL
    LD IX,Basic::LinkProgram
    CALL CallBasicIx
    LD A,[FileName]
    AND A
    RET NZ

    ; <Basic::EndLoad> runs the program if it is to run. A `LOAD` alone goes on with a line with a `CLEAR`, which
    ; empties the variables, and ends at the prompt.
    LD [LoadFlags],A
    LD HL,ClearLine
    LD DE,StatementBlock
    LD BC,CLEAR_LINE_BYTES
    PUSH DE
    LDIR
    POP HL
    LD IX,Basic::NextStatement
    JP CallBasicIx
.endproc

;; `:CLEAR` in tokens.
ClearLine:
    .byte ':', TOKEN_CLEAR, 0, 0, 0

;; The bytes of the <ClearLine>.
CLEAR_LINE_BYTES = * - ClearLine

;; Writes a word to file 0.
;; In: HL = the word, DE = file 0's control block
.proc WriteWord
    PUSH HL
    LD A,L
    CALL WriteFirstByte::WriteByte
    POP HL
    LD A,H
    JR WriteFirstByte::WriteByte
.endproc

;; Writes a byte to file 0.
;; In: A = the byte
.proc WriteFirstByte
    LD DE,[ControlBlocks]
    WriteByte:
    LD BC,WriteRecordBlock
    JR ReadByte::Transfer
.endproc

;; Reads a byte from file 0.
;; In: DE = its control block
;; Out: A = the byte
;; Keeps: DE
.proc ReadByte
    LD BC,ReadRecordBlock

    ; The byte goes through the stack: A is the second byte from its top.
    Transfer:
    PUSH AF
    LD HL,1
    ADD HL,SP
    LD [TransferAddress],HL
    PUSH DE
    CALL TransferOne
    POP DE
    POP AF
    RET
.endproc

;; Transfers one record.
;; In: BC = <ReadRecordBlock> or <WriteRecordBlock>, DE = the control block
.proc TransferOne
    LD HL,1
    PUSH BC
    RET
.endproc
