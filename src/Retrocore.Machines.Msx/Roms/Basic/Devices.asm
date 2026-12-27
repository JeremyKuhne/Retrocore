; retrocore: style=strict

;; The devices: their names and routines, the cassette with CSAVE and CLOAD, the printer, and new lines.

;; Finds the device that a file's name starts with, up to a colon.
;;
;; In: HL = the characters of the name, E = how many there are
;; Out: A = the device's code, <DEVICE_CASSETTE> if none is given, HL = the characters after the colon, E = how many are
;;   left
;; Errors: Bad file name for a device that isn't there, or a first character up to the colon
.proc ParseDeviceName
    CALL HookDeviceName
    LD A,[HL]
    CP ':'
    JR C,NotDevice
    PUSH HL
    LD D,E
    LD A,[HL]
    INC HL
    DEC E
    JR Z,NoDevice
    NextCharacter:
    CP ':'
    JR Z,HaveName
    LD A,[HL]
    INC HL
    DEC E
    JP P,NextCharacter
    NoDevice:
    LD E,D
    POP HL
    XOR A
    LD A,DEVICE_CASSETTE
    CALL HookNoDevice
    RET
    NotDevice:
    CALL HookPossibleDisk
    JP BadFileNameError
    HaveName:
    LD A,D
    SUB E
    DEC A                               ; the characters before the colon
    POP BC
    PUSH DE
    PUSH BC
    LD C,A
    LD B,A

    ; Look in the table: each name has the device's code after it.
    LD DE,DeviceNames
    EX [SP],HL
    PUSH HL
    CompareCharacter:
    CALL ReadUppercase
    PUSH BC
    LD B,A
    LD A,[DE]
    INC HL
    INC DE
    CP B
    POP BC
    JR NZ,NextName
    DEC C
    JR NZ,CompareCharacter
    CheckEnd:
    LD A,[DE]
    OR A
    JP P,NextName                       ; the name goes on
    POP HL
    POP HL
    POP DE
    OR A
    RET
    NextName:
    OR A
    JP M,CheckEnd

    ; Skip the rest, to past the code, which has bit 7 set.
    SkipName:
    LD A,[DE]
    ADD A,A
    INC DE
    JR NC,SkipName
    LD C,B
    POP HL
    PUSH HL
    LD A,[DE]
    OR A
    JR NZ,CompareCharacter

    ; None of them: perhaps a cartridge's.
    JP FindExpansionDevice
.endproc

;; The built-in devices' names, each with its code after it.
DeviceNames:
    .byte "CAS", DEVICE_CASSETTE
    .byte "LPT", DEVICE_PRINTER
    .byte "CRT", DEVICE_SCREEN
    .byte "GRP", DEVICE_GRAPHICS
    .byte 0

;; The table of each device's routines, from <DEVICE_CASSETTE> down.
DeviceTables:
    .word CassetteDevice, PrinterDevice, ScreenDevice, GraphicsDevice

;; Calls one of a device's routines.
;;
;; The routine gets A, BC, DE and HL as they are here.
;;
;; What the routine gives comes back unchanged.
;;
;; In: A = what to do, such as <CALL_OPEN>, HL = the file's block
;; Errors: Illegal function call or Sequential I/O only for what the device can't do
.proc CallDevice
    CALL HookDeviceCall
    PUSH HL
    PUSH DE
    PUSH AF
    LD DE,FILE_DEVICE
    ADD HL,DE
    LD A,[HL]
    CP DEVICE_GRAPHICS
    JP C,CallExpansionDevice            ; a cartridge's
    LD A,$FF
    SUB [HL]
    ADD A,A
    LD E,A
    LD HL,DeviceTables
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP AF
    LD L,A
    LD H,0
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE
    EX [SP],HL
    RET
.endproc

.if MODEL < MODEL_FSA1ST
;; The CSAVE statement: saves the program to the cassette as it is in memory.
;;
;; In: HL = the text after CSAVE
;; Errors: <ReadTapeName>'s, Illegal function call for a speed other than 1 or 2, Device I/O error
.proc CsaveStatement
    CALL ReadTapeName
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,HaveSpeed
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL ReadTapeSpeed
    HaveSpeed:
    PUSH HL
    LD A,TAPE_PROGRAM
    CALL WriteTapeHeader
    LD HL,[VariablesStart]
    LD [SaveEnd],HL
    LD HL,[ProgramStart]
    CALL WriteTapeProgram
    POP HL
    RET
.endproc

;; Saves memory to the cassette for BSAVE: its start, its end and its entry, and the bytes.
;;
;; <BsaveStatement> jumps here with the start on the stack, and the text pointer under it.
;;
;; In: SaveEnd = the end, SaveEntry = the entry
;; Out: HL = the text pointer
.proc SaveMemoryToTape
    LD A,TAPE_BINARY
    CALL WriteTapeHeader
    XOR A
    CALL StartCassetteWrite
    POP HL
    PUSH HL
    CALL WriteTapeWord
    LD HL,[SaveEnd]
    PUSH HL
    CALL WriteTapeWord
    LD HL,[SaveEntry]
    CALL WriteTapeWord
    POP DE
    POP HL
    NextByte:
    LD A,[HL]
    CALL WriteTapeByte
    RST $20                             ; CompareHlDe
    JR NC,Finish
    INC HL
    JR NextByte
    Finish:
    CALL Bios::StopTapeWrite
    POP HL
    RET
.endproc

;; Writes HL to the cassette, its low byte first.
;; Errors: Device I/O error
.proc WriteTapeWord
    LD A,L
    CALL WriteTapeByte
    LD A,H
    JP WriteTapeByte
.endproc

;; Reads HL from the cassette, its low byte first.
;; Errors: Device I/O error
.proc ReadTapeWord
    CALL ReadTapeByte
    LD L,A
    CALL ReadTapeByte
    LD H,A
    RET
.endproc

;; Loads memory from the cassette for BLOAD.
;;
;; <BloadStatement> jumps here with the offset on the stack, and the text pointer under it, for <FinishBload>.
;;
;; Errors: Device I/O error
.proc LoadMemoryFromTape
    LD C,TAPE_BINARY
    CALL FindTapeFile
    CALL StartCassetteRead
    POP BC                              ; BC = the offset
    CALL ReadTapeWord
    ADD HL,BC
    EX DE,HL                            ; DE = the start
    CALL ReadTapeWord
    ADD HL,BC
    PUSH HL                             ; stack the end
    CALL ReadTapeWord
    LD [SaveEntry],HL
    EX DE,HL                            ; HL = the start
    POP DE
    NextByte:
    CALL ReadTapeByte
    LD [HL],A
    RST $20                             ; CompareHlDe
    JR Z,Finish
    INC HL
    JR NextByte
    Finish:
    CALL Bios::StopTapeRead
    JP FinishBload
.endproc

;; The CLOAD statement: loads a program from the cassette, or for `CLOAD?` compares it with the one in memory.
;;
;; In: HL = the text after CLOAD, A = its character
;; Errors: Device I/O error, Verify error, <ReadTapeName>'s
.proc CloadStatement
    SUB TOKEN_PRINT                     ; `?`, the token of PRINT
    JR Z,Verify
    XOR A
    .byte $01                           ; LD BC,nn: skips the next two bytes
    Verify:
    CPL                                 ; A = $FF to compare
    INC HL
    CP 1                                ; carry = set to load
    PUSH AF
    CALL ReadOptionalTapeName
    LD C,TAPE_PROGRAM
    CALL FindTapeFile
    POP AF
    LD [Accumulator+2],A
    CALL C,EraseProgram
    LD A,[Accumulator+2]
    CP 1
    LD [TapeVerify],A
    PUSH AF
    CALL PointersToNumbers
    POP AF
    LD HL,[ProgramStart]
    CALL ReadTapeProgram
    JR NZ,Different
    LD [VariablesStart],HL
    Finish:
    LD HL,ReadyMessage
    .if MODEL < MODEL_NMS8250
    CALL PrintText
    .else
    CALL ShowPrompt
    .endif
    LD HL,[ProgramStart]
    PUSH HL
    JP CommandLoop::LineStored
    Different:
    INC HL                              ; past the end of the program, it is the same
    EX DE,HL
    LD HL,[VariablesStart]
    RST $20                             ; CompareHlDe
    JP C,Finish
    LD E,ERROR_VERIFY
    JP ReportError
.endproc

;; Reads the name of a file on the cassette, spaces if none is given.
;;
;; In: HL = the text after the statement's token
;; Out: FileName = the 6 characters, HL = the text after the name
.proc ReadOptionalTapeName
    DEC HL
    RST $10                             ; GetNextCharacter
    JR NZ,ReadTapeName
    PUSH HL
    LD HL,FileName
    LD B,6                              ; 6 spaces
    JR ReadTapeName::PadName
.endproc

;; Reads the name of a file on the cassette: 6 characters, padded with spaces.
;;
;; In: HL = the text of the expression
;; Out: FileName = the 6 characters, HL = the text after it
;; Errors: Type mismatch, Illegal function call for an empty string
.proc ReadTapeName
    CALL EvaluateExpression
    PUSH HL
    CALL GetFirstCharacter
    DEC HL
    DEC HL
    LD B,[HL]                           ; B = the length
    LD C,6
    LD HL,FileName
    CopyCharacter:
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    DEC C
    JR Z,Finish
    DJNZ CopyCharacter
    LD B,C
    PadName:
    LD [HL],' '
    INC HL
    DJNZ PadName
    Finish:
    POP HL
    RET
.endproc

;; Finds a file on the cassette, showing the names of those it passes, in direct mode. The tape is left after the name.
;;
;; In: C = the byte that starts the kind of file, such as <TAPE_PROGRAM>, FileName = the name, or spaces for any
;; Errors: Device I/O error
.proc FindTapeFile
    CALL StartCassetteRead
    LD B,10
    CheckHeader:
    CALL ReadTapeByte
    CP C
    JR NZ,FindTapeFile
    DJNZ CheckHeader
    LD HL,FileName2
    PUSH HL
    LD B,6
    ReadName:
    CALL ReadTapeByte
    LD [HL],A
    INC HL
    DJNZ ReadName
    POP HL
    LD DE,FileName
    LD B,6
    CheckSpace:
    LD A,[DE]
    INC DE
    CP ' '
    JR NZ,Compare
    DJNZ CheckSpace
    JR Found
    Compare:
    LD DE,FileName
    LD B,6
    CompareCharacter:
    LD A,[DE]
    CP [HL]
    JR NZ,Skip
    INC HL
    INC DE
    DJNZ CompareCharacter
    Found:
    LD HL,FoundMessage
    JP PrintTapeName
    Skip:
    PUSH BC
    LD HL,SkipMessage
    CALL PrintTapeName
    POP BC
    JR FindTapeFile
.endproc

;; What <FindTapeFile> shows for the file.
FoundMessage:
    .byte "Found:", 0

;; What <FindTapeFile> shows for a file it passes.
SkipMessage:
    .byte "Skip :", 0

;; Shows a message and the name of the file on the cassette, in direct mode.
;;
;; In: HL = the message, FileName2 = the name
.proc PrintTapeName
    LD DE,[CurrentLine]
    INC DE
    LD A,D
    OR E
    RET NZ                              ; a program is running
    CALL PrintText
    LD HL,FileName2
    LD B,6
    NextCharacter:
    LD A,[HL]
    INC HL
    RST $18                             ; PrintCharacter
    DJNZ NextCharacter
    JP PrintNewLine
.endproc

;; Starts a file on the cassette: ten bytes that say what it is, and its name.
;;
;; In: A = the byte, such as <TAPE_PROGRAM>, FileName = the name
;; Errors: Device I/O error
.proc WriteTapeHeader
    CALL StartCassetteWrite
    LD B,10
    NextByte:
    CALL WriteTapeByte
    DJNZ NextByte
    LD B,6
    LD HL,FileName
    NextCharacter:
    LD A,[HL]
    INC HL
    CALL WriteTapeByte
    DJNZ NextCharacter
    JP Bios::StopTapeWrite
.endproc

;; Writes the program to the cassette, and 7 zeros after it.
;;
;; In: HL = its start, SaveEnd = its end
;; Errors: Device I/O error
.proc WriteTapeProgram
    PUSH HL
    CALL PointersToNumbers
    XOR A
    CALL StartCassetteWrite
    POP DE
    LD HL,[SaveEnd]
    NextByte:
    LD A,[DE]
    INC DE
    CALL WriteTapeByte
    RST $20                             ; CompareHlDe
    JR NZ,NextByte
    LD L,7
    NextZero:
    CALL WriteTapeByte
    DEC L
    JR NZ,NextZero
    JP Bios::StopTapeWrite
.endproc

;; Reads a program from the cassette, or compares it with memory. Ten zeros end it.
;;
;; In: HL = the program's start, carry = set to load, clear to compare
;; Out: zero = clear if a byte differs, HL = the address of that byte, or one byte past the program's end
;; Errors: Device I/O error, Out of memory
.proc ReadTapeProgram
    CALL StartCassetteRead
    SBC A,A                             ; D = 0 to load, $FF to compare
    CPL
    LD D,A
    CountZeros:
    LD B,10
    NextByte:
    CALL ReadTapeByte
    LD E,A
    CALL CheckMemoryRoom
    LD A,E
    SUB [HL]                            ; compare, and forget that when loading
    AND D
    JP NZ,Bios::StopTapeRead
    LD [HL],E
    LD A,[HL]
    OR A
    INC HL
    JR NZ,CountZeros
    DJNZ NextByte
    LD BC,-6 & $FFFF                    ; back over 6 of the 10 zeros
    ADD HL,BC
    XOR A
    JP Bios::StopTapeRead
.endproc
.else
.include "PcmRecord.asm"
.endif

;; What `GRP:` does for each call of <CallDevice>.
GraphicsDevice:
    .word OpenForOutput
    .word CloseNothing
    .word SequentialOnlyError
    .word WriteToGraphics
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall

;; Draws a character on the graphics screen, for `GRP:`.
;;
;; In: C = the character
;; Errors: Illegal function call on a text screen
.proc WriteToGraphics
    LD A,[ScreenMode]
    CP 2
    JP C,IllegalFunctionCall
    LD A,C
    JP Bios::GraphicCharacterOut
.endproc

;; What `CRT:` does for each call of <CallDevice>.
ScreenDevice:
    .word OpenForOutput
    .word CloseNothing
    .word SequentialOnlyError
    .word WriteToScreen
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall

;; Opens `GRP:`, `CRT:` or `LPT:`.
;;
;; In: HL = the file's block, E = the mode
;; Out: CurrentFile = the block
;; Entry: SetMode = for the cassette, which checks the mode itself
;; Errors: Bad file name for input or append
.proc OpenForOutput
    CALL RejectAppend
    CP FILE_INPUT
    JP Z,BadFileNameError
    SetMode:
    LD [CurrentFile],HL
    LD [HL],E
.endproc

;; Closes `GRP:`, `CRT:` or `LPT:`, which takes nothing.
.proc CloseNothing
    RET
.endproc

;; Shows a character, for `CRT:`.
;; In: C = the character
.proc WriteToScreen
    LD A,C
    JP Bios::CharacterOut
.endproc

.if MODEL < MODEL_FSA1ST
;; What `CAS:` does for each call of <CallDevice>.
CassetteDevice:
    .word OpenCassette
    .word CloseCassette
    .word SequentialOnlyError
    .word WriteToCassette
    .word ReadFromCassette
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word TestCassetteEnd
    .word IllegalFunctionCall
    .word PutBackToCassette

;; Opens `CAS:`: writes a file's header, or finds the file.
;;
;; In: HL = the file's block, E = the mode, FileName = the name
;; Out: CurrentFile = the block
;; Errors: Bad file name for random access or append, Device I/O error
.proc OpenCassette
    PUSH HL
    PUSH DE
    LD BC,FILE_POSITION
    ADD HL,BC
    XOR A
    LD [HL],A
    LD [CassetteReturned],A
    CALL RejectAppend
    CP FILE_RANDOM
    JP Z,BadFileNameError
    CP FILE_INPUT
    JR Z,ForInput
    LD A,TAPE_TEXT
    CALL WriteTapeHeader
    Finish:
    POP DE
    POP HL
    JR OpenForOutput::SetMode
    ForInput:
    LD C,TAPE_TEXT
    CALL FindTapeFile
    CALL Bios::StopTapeRead
    JR Finish
.endproc

;; Closes `CAS:`: writes the end of the file and pads the last block.
;;
;; In: HL = the file's block
;; Errors: Device I/O error
.proc CloseCassette
    LD A,[HL]
    CP FILE_INPUT
    JR Z,Finish
    LD A,CHAR_END_OF_FILE
    PUSH HL
    CALL PutInBuffer
    CALL Z,WriteCassetteBlock
    POP HL
    CALL ResetBuffer
    JR Z,Finish                         ; the end just filled a block
    PUSH HL
    ADD HL,BC
    PadBlock:
    LD [HL],CHAR_END_OF_FILE
    INC HL
    INC C
    JR NZ,PadBlock
    POP HL
    CALL WriteCassetteBlock
    Finish:
    XOR A
    LD [CassetteReturned],A
    RET
.endproc

;; Writes a character to `CAS:`, a block of 256 at a time.
;;
;; In: C = the character, HL = the file's block
;; Errors: Device I/O error
.proc WriteToCassette
    LD A,C
    CALL PutInBuffer
    RET NZ
.endproc

;; Writes a block of 256 characters to the cassette.
;;
;; In: HL = the characters
;; Errors: Device I/O error
.proc WriteCassetteBlock
    XOR A
    CALL StartCassetteWrite
    LD B,0
    NextByte:
    LD A,[HL]
    CALL WriteTapeByte
    INC HL
    DJNZ NextByte
    JP Bios::StopTapeWrite
.endproc

;; Reads a character from `CAS:`, a block of 256 at a time.
;;
;; In: HL = the file's block
;; Out: A = the character, carry = set at the end of the file
;; Errors: Device I/O error
.proc ReadFromCassette
    EX DE,HL
    LD HL,CassetteReturned
    CALL TakePutBack
    EX DE,HL
    CALL AdvanceBuffer
    JR NZ,GetCharacter
    PUSH HL
    CALL StartCassetteRead
    POP HL
    LD B,0
    NextByte:
    CALL ReadTapeByte
    LD [HL],A
    INC HL
    DJNZ NextByte
    CALL Bios::StopTapeRead
    DEC H                               ; HL = the buffer again
    XOR A
    LD B,A
    GetCharacter:
    LD C,A
    ADD HL,BC
    LD A,[HL]
    CP CHAR_END_OF_FILE
    SCF
    CCF                                 ; not the end: carry clear
    RET NZ
    LD [CassetteReturned],A             ; the end stays, for the next time
    SCF
    RET
.endproc

;; Tells whether `CAS:` is at the end of the file, for EOF.
;;
;; In: HL = the file's block
;; Out: Accumulator = -1 at the end, else 0
;; Errors: Device I/O error
.proc TestCassetteEnd
    CALL ReadFromCassette
    LD HL,CassetteReturned
    LD [HL],A                           ; put the character back
    SUB CHAR_END_OF_FILE
    SUB 1
    SBC A,A
    JP ByteToInteger
.endproc

;; Takes a character back, to be read next from `CAS:`.
;; In: C = the character
.proc PutBackToCassette
    LD HL,CassetteReturned
    LD [HL],C
    RET
.endproc

;; Empties a file's buffer.
;;
;; In: HL = the file's block
;; Out: HL = the buffer, A, C = the characters that were in it, B = 0, zero = set if none
.proc ResetBuffer
    LD BC,FILE_POSITION
    ADD HL,BC
    LD A,[HL]
    LD C,A
    LD [HL],0
    JR AdvanceBuffer::GetBuffer
.endproc

;; Puts a character in a file's buffer.
;;
;; In: A = the character, HL = the file's block
;; Out: HL = the buffer, BC = the place it went to, zero = set if the buffer is now full
.proc PutInBuffer
    LD E,A
    LD BC,FILE_POSITION
    ADD HL,BC
    LD A,[HL]
    INC [HL]
    INC HL
    INC HL
    INC HL
    PUSH HL
    LD C,A
    ADD HL,BC
    LD [HL],E
    POP HL
    RET
.endproc

;; Steps to the next character of a file's buffer.
;;
;; In: HL = the file's block
;; Out: HL = the buffer, A = the place of the character, B = 0, zero = set if it is the first
;; Entry: GetBuffer = for <ResetBuffer>, with HL at the place
.proc AdvanceBuffer
    LD BC,FILE_POSITION
    ADD HL,BC
    LD A,[HL]
    INC [HL]
    GetBuffer:
    INC HL
    INC HL
    INC HL
    AND A
    RET
.endproc
.else
;; What `CAS:` does for each call of <CallDevice> on a machine without a cassette.
CassetteDevice:
    .word BadFileNameError
    .word IllegalFunctionCall
    .word SequentialOnlyError
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall

.include "PcmPlay.asm"
.endif

;; What `LPT:` does for each call of <CallDevice>.
PrinterDevice:
    .word OpenForOutput
    .word CloseNothing
    .word SequentialOnlyError
    .word WriteToPrinter
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall
    .word IllegalFunctionCall

;; Prints a character, for `LPT:`.
;; In: C = the character
.proc WriteToPrinter
    LD A,C
    JP Bios::PrintFormatted
.endproc

;; Takes the character put back, if there is one, and returns to the caller's caller with it.
;;
;; In: HL = where it is kept
;; Out: A = 0 if there is none; otherwise the character, carry = set at the end of the file
;; Keeps: BC, DE, HL
.proc TakePutBack
    LD A,[HL]
    LD [HL],0
    AND A
    RET Z
    INC SP                              ; drop the return address
    INC SP
    CP CHAR_END_OF_FILE
    SCF
    CCF                                 ; not the end: carry clear
    RET NZ
    LD [HL],A                           ; the end stays
    SCF
    RET
.endproc

;; Checks that a file isn't opened for append.
;;
;; In: E = the mode
;; Out: A = the mode
;; Errors: Bad file name
;; Keeps: BC, DE, HL
.proc RejectAppend
    LD A,E
    CP FILE_APPEND
    JP Z,BadFileNameError
    RET
.endproc

;; Reads a byte from the cassette.
;; Out: A = the byte
;; Keeps: BC, DE, HL
;; Errors: Device I/O error
.proc ReadTapeByte
    PUSH HL
    PUSH DE
    PUSH BC
    CALL Bios::ReadTape
    JR NC,PopRegisters::ButAf
    JR TapeError
.endproc

;; Writes a byte to the cassette.
;; In: A = the byte
;; Keeps: AF, BC, DE, HL
;; Errors: Device I/O error
.proc WriteTapeByte
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL Bios::WriteTape
    JR NC,PopRegisters
    JR TapeError
.endproc

;; Starts the cassette and finds the header of a block.
;; Keeps: AF, BC, DE, HL
;; Errors: Device I/O error
.proc StartCassetteRead
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL Bios::StartTapeRead
    JR NC,PopRegisters
.endproc

;; Stops the cassette and reports Device I/O error.
.proc TapeError
    CALL Bios::StopTapeRead
    JP DeviceError
.endproc

;; Starts the cassette and writes the header of a block.
;;
;; A failure isn't noticed.
;;
;; In: A = 0 for a short header, else a long one
;; Keeps: AF, BC, DE, HL
.proc StartCassetteWrite
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL Bios::StartTapeWrite
.endproc

;; Pops AF, BC, DE and HL and returns.
;; Entry: ButAf = pops only BC, DE and HL
.proc PopRegisters
    POP AF
    ButAf:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Sends output back to the screen, and ends a line begun on the printer.
;;
;; Out: A = 0, PrinterOutput = 0
;; Keeps: BC, DE, HL
;; Also: FINLPT (GWBAS)
.proc FinishPrinter
    XOR A
    LD [PrinterOutput],A                ; output back to the screen
    LD A,[PrinterColumn]
    OR A
    RET Z                               ; the printer is at the start of a line
.endproc

;; Starts a new line on the printer.
;;
;; Out: A = 0
;; Keeps: BC, DE, HL
;; Errors: Device I/O error
.proc PrinterNewLine
    LD A,CHAR_RETURN
    CALL PrintByte
    LD A,CHAR_LINE_FEED
    CALL PrintByte
    XOR A
    LD [PrinterColumn],A
    RET
.endproc

;; Sends a byte to the printer.
;; In: A = the byte
;; Errors: Device I/O error, if stopped by CTRL+STOP
.proc PrintByte
    CALL Bios::PrinterOut
    RET NC
    JP DeviceError
.endproc

;; Starts a new line unless the screen is at the start of one.
.proc StartNewLine
    LD A,[ScreenColumn]
    OR A
    RET Z
.endproc

;; Starts a new line in the output.
;; Out: A = 0
.proc PrintNewLine
    CALL HookNewLine
    LD A,CHAR_RETURN
    RST $18                             ; PrintCharacter
    LD A,CHAR_LINE_FEED
    RST $18                             ; PrintCharacter
.endproc

;; Resets the output's column after a new line.
;;
;; Out: A = 0, zero = set
;; Also: CRFIN (GWBAS)
.proc ResetColumn
    CALL Bios::IsFileOutput             ; a file?
    JR Z,NotFile
    XOR A                               ; a file keeps no column here
    RET
    NotFile:
    LD A,[PrinterOutput]
    OR A
    JR Z,ToScreen
    XOR A                               ; the printer: column 0
    LD [PrinterColumn],A
    RET
    ToScreen:
    LD [ScreenColumn],A
    RET
.endproc

;; The INKEY$ function: gives the key waiting as a string of one character, or an empty string.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the string, HL = the text after the token
.proc InkeyFunction
    RST $10                             ; GetNextCharacter
    PUSH HL
    CALL Bios::KeyWaiting
    JR Z,NoKey
    CALL Bios::CharacterIn
    PUSH AF
    CALL ReserveOneCharacter            ; make a one-character string
    POP AF
    LD E,A
    CALL StoreOneCharacter              ; it doesn't come back
    NoKey:
    LD HL,EmptyText                     ; an empty string's descriptor
    LD [Accumulator+2],HL
    LD A,3                              ; a string
    LD [ValueType],A
    POP HL
    RET
.endproc

;; Shows a character of a listing, with a return after a line feed.
;;
;; In: A = the character
;; Out: A = the character
.proc PrintListCharacter
    RST $18                             ; PrintCharacter
    CP CHAR_LINE_FEED
    RET NZ
    LD A,CHAR_RETURN
    RST $18                             ; PrintCharacter
    CALL ResetColumn
    LD A,CHAR_LINE_FEED
    RET
.endproc

;; Reads a line of a program's text from file 0 into <LineBuffer>, for <CommandLoop>.
;;
;; At the end of the file it closes it, and runs the program or goes back to the prompt.
;;
;; Out: HL = the line, less one
;; Errors: the device's
.proc ReadLineFromFile
    CALL HookReadFileLine
    LD B,$FF
    LD HL,LineBuffer
    NextCharacter:
    CALL ReadFromFile                   ; A = the next character, carry at the end
    JR C,AtEnd
    LD [HL],A                           ; store it
    CP CHAR_RETURN                      ; a carriage return ends the line
    JR Z,Finish
    CP CHAR_TAB                         ; tabs are kept
    JR Z,Keep
    CP CHAR_LINE_FEED
    JR Z,NextCharacter                  ; leave line feeds out
    Keep:
    INC HL
    DJNZ NextCharacter
    Finish:
    XOR A
    LD [HL],A                           ; the line's zero
    LD HL,LineBufferComma               ; the line, less one
    RET
    AtEnd:
    INC B
    JR NZ,Finish                        ; a last line without its carriage return
    LD A,[LoadFlags]
    AND $80                             ; keep the files open after `,R`
    LD [LoadFlags],A
    CALL CloseProgramFile               ; close file 0
    LD A,[FileName]                     ; run it?
    AND A
    JP Z,ShowReady
    CALL ResetProgramState              ; run it
    JP NextStatement
.endproc

;; Reports Device I/O error.
.proc DeviceError
    LD E,ERROR_DEVICE_IO
    JP ReportError
.endproc

.if MODEL < MODEL_FSA1ST
;; The MOTOR statement: turns the cassette's motor on or off, or the other way if neither is asked.
;;
;; In: HL = the text after MOTOR, A = its character, zero = set at the end of the statement
.proc MotorStatement
    LD E,$FF                            ; the other way
    JR Z,SetMotor
    SUB TOKEN_OFF
    LD E,A                              ; OFF: 0
    JR Z,SkipToken
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_ON
    LD E,1
    .byte $3E                           ; LD A,n: skips the next byte
    SkipToken:
    RST $10                             ; GetNextCharacter
    SetMotor:
    LD A,E
    JP Bios::SetMotor
.endproc
.else
;; The MOTOR statement, which a machine without a cassette doesn't have.
;;
;; Errors: Syntax error
.proc MotorStatement
    JP SyntaxError
.endproc

;; Unused.
UnusedMotor:
    .res 16, $00
.endif
