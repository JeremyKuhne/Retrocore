; retrocore: style=strict

;; The cassette pack: files on tape, one for reading and one for writing at a time, and the recorder's motor and
;; signals.
;;
;; A file is in blocks of up to <BLOCK_SIZE> bytes, and each of them is two records: a header of <HEADER_SIZE> bytes and
;; the data. A record is a leader of 2049 one bits, a zero bit, the byte <HEADER_SYNC> or <DATA_SYNC>, pieces of 256
;; bytes with a checksum of two bytes after each, and a trailer of 33 one bits. The last piece is filled with zeros.
;;
;; A bit is two pulses of the same length, twice as long for a 1 as for a 0. The routines measure and count time with
;; the R register, which the processor adds 1 to at every instruction fetch, about once a microsecond.
;;
;; A routine that fails returns carry = clear. Then zero = set says that the escape key was pressed. The errors are
;; <CHECKSUM_ERROR> and so on in A; on the 464 most routines don't tell which error it was.

.scope Cassette continued

;; Sets the cassette up: no files are open, messages are on, and the speed is 1000 bits a second. The
;; 664 and 6128 turn the motor off too.
;; Keeps: IX, IY
;; Also: CAS_INITIALISE (SOFT968)
.proc Initialize
    CALL AbandonInput
    CALL AbandonOutput
    XOR A
    CALL SetMessages
.if MODEL != 464
    CALL StopMotor
.endif
    LD HL,333
    LD A,25
    ; Falls into SetSpeed.
.endproc

.if MODEL = 464

;; Sets the speed for writing.
;; In: HL = the length of half a zero bit; A = the precompensation, both in microseconds
;; Keeps: BC, DE, IX, IY
;; Also: CAS_SET_SPEED (SOFT968)
.proc SetSpeed
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ; HL = 64 times the length, so that H is a quarter of it: units of four microseconds
    RRCA
    RRCA
    AND $3F
    LD L,A
    LD [WritePrecompensation],HL
    RET
.endproc

.else

;; Sets the speed for writing.
;; In: HL = the length of half a zero bit; A = the precompensation, both in microseconds
;; Out: carry = set
;; Keeps: BC, DE, IX, IY
;; Also: CAS_SET_SPEED (SOFT968)
.proc SetSpeed
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ; HL = 64 times the length, so that H is a quarter of it: units of four microseconds
    RRCA
    RRCA
    AND $3F
    LD L,A
    LD [WritePrecompensation],HL
    LD A,[ReadLevel+1]
    SCF
    RET
.endproc

.endif

;; Turns the messages on or off.
;; In: A = 0 for on, another number for off
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: CAS_NOISY (SOFT968)
.proc SetMessages
    LD [MessagesOff],A
    RET
.endproc

;; Opens a file for reading, and reads its first block.
;; In: HL = the name; B = its length, 0 for any file; DE = a buffer of 2K
;; Out: carry = set if the file is open; then HL = the address of its header; DE = where the data was; BC = the length
;;   of the whole file; A = its type
;; Keeps: IY
;; Also: CAS_IN_OPEN (SOFT968)
.proc OpenInput
    LD IX,InputState
    CALL OpenFile
.if MODEL != 6128
    RET NC
    PUSH HL
    CALL ReadNextBlock
.else
    PUSH HL
    CALL C,ReadNextBlock
    POP HL
    RET NC
.endif
    LD DE,[InputLocation]
    LD BC,[InputTotal]
    LD A,[InputType]
.if MODEL != 6128
    POP HL
.endif
    RET
.endproc

;; Opens a file for writing.
;; In: HL = the name; B = its length; DE = a buffer of 2K
;; Out: carry = set if the file is open, and HL = the address of its header
;; Keeps: IY
;; Also: CAS_OUT_OPEN (SOFT968)
.proc OpenOutput
    LD IX,OutputState
    ; Falls into OpenFile.
.endproc

;; Opens a file: sets its variables.
;; In: IX = the variables; HL = the name; B = its length; DE = the buffer
;; Out: carry = set if the file is open now, and HL = the address of its header; otherwise A = <NOT_OPEN_ERROR>,
;;   but on a 464 the file's state
;; Keeps: IX, IY
.proc OpenFile
    LD A,[IX]
    OR A
.if MODEL != 464
    LD A,NOT_OPEN_ERROR
.endif
    RET NZ
    PUSH IX
    EX [SP],HL
.if MODEL = 464
    LD [HL],FILE_OPENED
.else
    INC [HL]                            ; <FILE_OPENED>
.endif
    INC HL                              ; the buffer, and the position there
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    POP HL
    PUSH DE
    LD C,HEADER_SIZE
.if MODEL != 464
    XOR A
.endif
    ClearHeader:
    LD [DE],A
    INC DE
    DEC C
    JR NZ,ClearHeader
    POP DE
    PUSH DE
    LD A,B
    CP NAME_SIZE
    JR C,NameLength
    LD B,NAME_SIZE
    NameLength:
    INC B
    LD C,B
    JR TestLength
    NextCharacter:
    RST $20
    INC HL
    CALL ToUpper
    LD [DE],A
    INC DE
    TestLength:
    DJNZ NextCharacter

    ; Spaces at the end of the name are dropped.
    DropSpace:
    DEC C
    JR Z,NameDone
    DEC DE
    LD A,[DE]
    XOR ' '
    JR NZ,NameDone
    LD [DE],A
    JR DropSpace
    NameDone:
    POP HL
.if MODEL = 464
    LD [IX+File::BLOCK],1
.else
    INC [IX+File::BLOCK]                ; the first block's number is 1
.endif
    LD [IX+File::TYPE],ASCII_FILE
    DEC [IX+File::FIRST]                ; $FF: the first block
    SCF
    RET
.endproc

;; Closes the file for reading.
;; Out: carry = set; clear if none is open, and then A = <NOT_OPEN_ERROR>, but on a 464 0
;; Keeps: IX, IY
;; Also: CAS_IN_CLOSE (SOFT968)
.proc CloseInput
    LD A,[InputState]
    OR A
.if MODEL != 464
    LD A,NOT_OPEN_ERROR
.endif
    RET Z
    ; Falls into AbandonInput.
.endproc

;; Closes the file for reading, whatever its state is.
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not
;; Keeps: IX, IY
;; Also: CAS_IN_ABANDON (SOFT968)
.proc AbandonInput
    LD HL,InputState
.if MODEL = 464
    LD A,USES_INPUT
.else
    LD B,USES_INPUT
.endif
    ; Falls into Abandon.
.endproc

.if MODEL = 464

;; Closes a file.
;; In: HL = its variables; A = <USES_INPUT> or <USES_OUTPUT>
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not; DE = the
;;   buffer's address
;; Keeps: BC, IX, IY
.proc Abandon
    LD [HL],0
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,TapeUser
    XOR [HL]
    SCF
    RET NZ
    LD [HL],A
    SBC A,A
    RET
.endproc

.else

;; Closes a file.
;; In: HL = its variables; B = <USES_INPUT> or <USES_OUTPUT>
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not
;; Keeps: IX, IY
.proc Abandon
    LD A,[HL]
    LD [HL],0
    PUSH BC
    CALL ClearBuffer
    POP AF                              ; A = <USES_INPUT> or <USES_OUTPUT>
    LD HL,TapeUser
    XOR [HL]
    SCF
    RET NZ
    LD [HL],A
    SBC A,A
    RET
.endproc

.endif

.if MODEL != 464

;; Fills a file's buffer with zeros, if it was used for reading characters or for the catalog.
;; In: A = the file's state; HL = its variables
;; Keeps: A, IX, IY
.proc ClearBuffer
    CP FILE_CATALOG
    RET C
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD L,E
    LD H,D
    INC DE
    LD [HL],0
    LD BC,BLOCK_SIZE-1
    JP Kernel::CopyUp
.endproc

.endif

;; Writes the last block of the file for writing, and closes it.
;; Out: carry = set if it is written, and also if the file had failed, with nothing written; otherwise zero = set if the
;;   escape key was pressed, and the file stays open
;; Keeps: IY
;; Also: CAS_OUT_CLOSE (SOFT968)
.proc CloseOutput
    LD A,[OutputState]
    CP FILE_FAILED
    JR Z,AbandonOutput
    ADD A,$FF
.if MODEL = 464
    RET NC
    LD HL,OutputLast
    LD [HL],$FF
.else
    LD A,NOT_OPEN_ERROR
    RET NC
    LD HL,OutputLast
    DEC [HL]
.endif
    INC HL
    INC HL                              ; HL = <OutputLength>
    LD A,[HL]
    INC HL
    OR [HL]
    SCF
    CALL NZ,WriteBlock                  ; there is something left to write
    RET NC
    ; Falls into AbandonOutput.
.endproc

;; Closes the file for writing, without writing what is still in the buffer.
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not
;; Keeps: IX, IY
;; Also: CAS_OUT_ABANDON (SOFT968)
.proc AbandonOutput
    LD HL,OutputState
.if MODEL = 464
    LD A,USES_OUTPUT
.else
    LD B,USES_OUTPUT
.endif
    JR Abandon
.endproc

;; Reads the next character of a file.
;; Out: carry = set if there is one, and A = the character; otherwise zero = set if the escape key was pressed, and
;;   clear at the file's end and with an error
;; Keeps: BC, DE, HL, IY
;; Also: CAS_IN_CHAR (SOFT968)
.proc ReadCharacter
    PUSH HL
    PUSH DE
    PUSH BC
    LD B,FILE_CHARACTERS
    CALL UseInput
    JR NZ,Done
    LD HL,[InputLength]
    LD A,H
    OR L
    SCF
    CALL Z,ReadNextBlock                ; the block is empty: the next one
    JR NC,Done
    LD HL,[InputLength]
    DEC HL
    LD [InputLength],HL
    LD HL,[InputPosition]
    RST $20
    INC HL
    LD [InputPosition],HL
    Done:
    JR WriteCharacter::Done
.endproc

;; Writes a character to a file.
;; In: A = the character
;; Out: carry = set if it is written; otherwise zero = set if the escape key was pressed
;; Keeps: BC, DE, HL, IY
;; Also: CAS_OUT_CHAR (SOFT968)
.proc WriteCharacter
    PUSH HL
    PUSH DE
    PUSH BC
    LD C,A
    LD HL,OutputState
    LD B,FILE_CHARACTERS
    CALL UseFile
    JR NZ,Done
    LD HL,[OutputLength]
    LD DE,BLOCK_SIZE
    SBC HL,DE
    PUSH BC
    CALL NC,WriteBlock                  ; the buffer is full
    POP BC
    JR NC,Done
    LD HL,[OutputLength]
    INC HL
    LD [OutputLength],HL
    LD HL,[OutputPosition]
    LD [HL],C
    INC HL
    LD [OutputPosition],HL
    Done:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Sees that the file for reading is used in one way only.
;; In: B = the way, <FILE_CHARACTERS> or <FILE_DIRECT>
;; Out: zero = set if it is used in this way or wasn't used yet; otherwise carry = clear
;; Keeps: BC, DE, IX, IY
.proc UseInput
    LD HL,InputState
    ; Falls into UseFile.
.endproc

;; Sees that a file is used in one way only.
;; In: HL = its variables; B = the way, <FILE_CHARACTERS> or <FILE_DIRECT>
;; Out: zero = set if it is used in this way or wasn't used yet; otherwise carry = clear
;; Keeps: BC, DE, HL, IX, IY
.proc UseFile
    LD A,[HL]
    CP B
    RET Z
    XOR FILE_OPENED
.if MODEL != 464
    LD A,NOT_OPEN_ERROR
.endif
    RET NZ
    LD [HL],B
    RET
.endproc

;; Tells if the file for reading has another character.
;; Out: carry = set if it has; otherwise zero = set if the escape key was pressed
;; Keeps: BC, DE, HL, IY
;; Also: CAS_TEST_EOF (SOFT968)
.proc TestEndOfFile
    CALL ReadCharacter
    RET NC
    ; Falls into ReturnCharacter.
.endproc

;; Puts the last character back, for <ReadCharacter> to give it again.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: CAS_RETURN (SOFT968)
.proc ReturnCharacter
    PUSH HL
    LD HL,[InputLength]
    INC HL
    LD [InputLength],HL
    LD HL,[InputPosition]
    DEC HL
    LD [InputPosition],HL
    POP HL
    RET
.endproc

;; Reads a whole file into the memory.
;; In: HL = where it goes
;; Out: carry = set if it is there, and HL = the program's entry; otherwise zero = set if the escape key was pressed
;; Keeps: IY
;; Also: CAS_IN_DIRECT (SOFT968)
.proc ReadFile
    EX DE,HL
    LD B,FILE_DIRECT
    CALL UseInput
    RET NZ
    LD [InputLocation],DE
    CALL CopyBuffer                     ; the first block is in the buffer
    NextBlock:
    LD HL,[InputLocation]
    LD DE,[InputLength]
    ADD HL,DE
    LD [InputLocation],HL
    CALL ReadNextBlock
    JR C,NextBlock
    RET Z                               ; the escape key; at the file's end zero is clear
    LD HL,[EntryRead]
    SCF
    RET
.endproc

;; Copies the block in the buffer to <InputLocation>, in the direction that is right if the two overlap.
;; Keeps: IX, IY
.proc CopyBuffer
    LD HL,[InputBuffer]
.if MODEL = 464
    LD DE,[InputLocation]
.endif
    LD BC,[InputLength]
    LD A,E
    SUB L
    LD A,D
    SBC A,H
    JP C,Kernel::CopyUp
    ADD HL,BC
    DEC HL
    EX DE,HL
    ADD HL,BC
    DEC HL
    EX DE,HL
    JP Kernel::CopyDown
.endproc

;; Writes a whole file from the memory. The last block is written by <CloseOutput>.
;; In: HL = the address; DE = the length; BC = the program's entry; A = the file's type
;; Out: carry = set if all but the last block are written; otherwise zero = set if the escape key was pressed
;; Keeps: IY
;; Also: CAS_OUT_DIRECT (SOFT968)
.proc WriteFile
    PUSH HL
    PUSH BC
    LD C,A
    LD HL,OutputState
    LD B,FILE_DIRECT
    CALL UseFile
.if MODEL != 464
    JR NZ,Failed
.endif
    LD A,C
    POP BC
    POP HL
.if MODEL = 464
    RET NZ
.endif
    LD [OutputType],A
    LD [OutputTotal],DE
    LD [OutputEntry],BC
    NextBlock:
    LD [OutputBuffer],HL                ; the block is written from where it is
    LD [OutputLength],DE
    LD HL,-(BLOCK_SIZE+1) & $FFFF
    ADD HL,DE
    CCF
    RET C                               ; it is the last one
    LD HL,BLOCK_SIZE
    LD [OutputLength],HL
    EX DE,HL
    SBC HL,DE                           ; carry is clear
    PUSH HL
    LD HL,[OutputBuffer]
    ADD HL,DE
    PUSH HL
    CALL WriteBlock
.if MODEL != 464
    Failed:
.endif
    POP HL
    POP DE
    RET NC
    JR NextBlock
.endproc

;; Shows the names of all files on the tape, until the escape key is pressed.
;; In: DE = a buffer of 2K
;; Out: carry = clear if a file is open for reading
;; Keeps: IY
;; Also: CAS_CATALOG (SOFT968)
.proc ShowCatalog
    LD HL,InputState
    LD A,[HL]
    OR A
.if MODEL != 464
    LD A,NOT_OPEN_ERROR
.endif
    RET NZ
    LD [HL],FILE_CATALOG
    LD [InputBuffer],DE
.if MODEL != 464
    XOR A                               ; messages are on
.endif
    CALL SetMessages
    NextBlock:
    CALL ReadBlock
    JR C,NextBlock
    JP AbandonInput
.endproc

;; Reads the next block of the file, if there is one.
;; Out: carry = set if it is read; otherwise zero = set if the escape key was pressed, and clear with an error or after
;;   the last block
;; Keeps: IY
.proc ReadNextBlock
    LD A,[InputLast]
    OR A
.if MODEL != 464
    LD A,END_OF_FILE_ERROR
.endif
    RET NZ
    ; Falls into ReadBlock.
.endproc

;; Reads the next block of the file.
;; Out: carry = set if it is read; otherwise zero = set if the escape key was pressed
;; Keeps: IY
.proc ReadBlock
    LD BC,(PRESS_PLAY_MESSAGE|$80)<<8|USES_INPUT
    CALL StartTape
    JR NC,Failed
    NextHeader:
    LD HL,HeaderRead
    LD DE,HEADER_SIZE
    LD A,HEADER_SYNC
    CALL Read
    JR NC,Failed
.if MODEL = 464
    CALL IsWantedBlock
    JR NZ,Different
    LD B,EMPTY_MESSAGE|$80
    JR C,Show
.else
    LD B,EMPTY_MESSAGE|$80
    CALL IsCatalog
    JR Z,Show
    CALL IsWantedBlock
    JR NZ,Different
.endif
    LD B,LOADING_MESSAGE|$80
    Show:
    CALL ShowReadFile
    LD DE,[LengthRead]
    LD HL,[InputLocation]
    LD A,[InputState]
    CP FILE_DIRECT
    JR Z,ReadData
    LD HL,-(BLOCK_SIZE+1) & $FFFF
    ADD HL,DE
    LD A,TOO_LONG_ERROR
    JR C,Failed                         ; the block is longer than the buffer
    LD HL,[InputBuffer]
    LD [InputPosition],HL
    ReadData:
    LD A,DATA_SYNC
    CALL Read
    JR NC,Failed
    LD HL,InputBlock
    INC [HL]
    LD A,[LastRead]
    INC HL                              ; HL = <InputLast>
    LD [HL],A
    XOR A
    LD [InputFirst],A
    LD HL,[LengthRead]
    LD [InputLength],HL
    CALL IsCatalog
    LD A,OK_MESSAGE|$80
    CALL Z,ShowLine                     ; the catalog says that the block is good
    SCF
    JR EndTape
    Failed:
    OR A
    LD HL,InputState
    JR Z,FailFile                       ; the escape key
    LD B,READ_ERROR_MESSAGE|$80
    CALL ShowError
    JR NextHeader
    Different:
    PUSH AF
    LD B,FOUND_MESSAGE|$80
    CALL ShowReadFile
    POP AF
    JR NC,NextHeader
    LD B,REWIND_MESSAGE|$80             ; it is a later block of this file
    CALL ShowMessageLine
    JR NextHeader
.endproc

.if MODEL = 464

;; Tells if the block whose header was read is the next one of the file.
;; Out: zero = set if it is, and carry = set for the catalog; otherwise carry = set if it is a later block of the file
;; Keeps: IX, IY
.proc IsWantedBlock
    CALL IsCatalog
    SCF
    RET Z
    LD A,[InputFirst]
    OR A
    JR Z,WantLater
    LD A,[FirstRead]
    CPL
    OR A
    RET NZ                              ; it isn't a file's first block
    LD A,[InputName]
    OR A
    CALL NZ,CompareNames                ; without a name any file will do
    RET NZ
    LD HL,HeaderRead
    LD DE,InputName
    LD BC,HEADER_SIZE
    LDIR
    XOR A
    RET
    WantLater:
    CALL CompareNames
    RET NZ
    ; the number of the block that is wanted, and at HL that of the one that was read
    EX DE,HL
    LD A,[DE]
    CP [HL]
    RET
.endproc

.else

;; Tells if the block whose header was read is the next one of the file.
;; Out: zero = set if it is; carry = set if it is a later block of the file
;; Keeps: IX, IY
.proc IsWantedBlock
    LD A,[InputFirst]
    OR A
    JR Z,WantLater
    LD A,[FirstRead]
    CPL
    OR A
    RET NZ                              ; it isn't a file's first block
    LD A,[InputName]
    OR A
    CALL NZ,CompareNames                ; without a name any file will do
    RET NZ
    LD HL,HeaderRead
    LD DE,InputName
    LD BC,HEADER_SIZE
    LDIR
    XOR A
    RET
    WantLater:
    CALL CompareNames
    RET NZ
    ; the number of the block that is wanted, and at HL that of the one that was read
    EX DE,HL
    LD A,[DE]
    CP [HL]
    RET
.endproc

.endif

;; Compares the name that was read with the file's. Small and capital letters are the same.
;; Out: zero = set if they are the same; carry = clear; then HL = <InputBlock> and DE = <BlockRead>
;; Keeps: IX, IY
.proc CompareNames
    LD HL,InputName
    LD DE,HeaderRead
    LD B,NAME_SIZE
    Next:
    LD A,[DE]
    CALL ToUpper
    LD C,A
    LD A,[HL]
    CALL ToUpper
    XOR C
    RET NZ
    INC HL
    INC DE
    DJNZ Next
    RET
.endproc

.if MODEL = 464

;; Ends reading or writing for the escape key, and spoils the file.
;; In: HL = its variables; carry = clear
;; Out: carry = clear; zero = set
;; Keeps: BC, DE, HL, IX, IY
.proc FailFile
    LD [HL],FILE_FAILED
    ; Falls into EndTape.
.endproc

.else

;; Ends reading or writing for the escape key, and spoils the file.
;; In: HL = its variables
;; Out: carry = clear; zero = set
;; Keeps: IX, IY
.proc FailFile
    LD A,[HL]
    LD [HL],FILE_FAILED
    CALL ClearBuffer
    OR A
    ; Falls into EndTape.
.endproc

.endif

;; Stops the motor, at the end of reading or writing.
;; In: carry = set if all went well
;; Out: carry = the same; zero = set if it is clear
;; Keeps: BC, DE, HL, IX, IY
.proc EndTape
    SBC A,A
    PUSH AF
    CALL StopMotor
    POP AF
    RET
.endproc

;; Writes a block of the file.
;; Out: carry = set if it is written; otherwise zero = set if the escape key was pressed
;; Keeps: IY
.proc WriteBlock
    LD BC,(PRESS_REC_MESSAGE|$80)<<8|USES_OUTPUT
    CALL StartTape
    JR NC,Failed
    LD B,SAVING_MESSAGE|$80
    LD DE,OutputName
    CALL ShowFile
    LD HL,OutputFirst
    CALL PauseIfSet                     ; a pause before the first block
    JR NC,Failed
    Retry:
    LD HL,[OutputBuffer]
    LD [OutputPosition],HL
    LD [OutputLocation],HL
    PUSH HL
    LD HL,OutputName
    LD DE,HEADER_SIZE
    LD A,HEADER_SYNC
    CALL Write
    POP HL
    JR NC,Failed
    LD DE,[OutputLength]
    LD A,DATA_SYNC
    CALL Write
    LD HL,OutputLast
    CALL C,PauseIfSet                   ; a pause after the last block
    JR NC,Failed
    LD HL,0
    LD [OutputLength],HL
    LD HL,OutputBlock
    INC [HL]
    XOR A
    LD [OutputFirst],A
    SCF
    JR EndTape
    Failed:
    OR A
    LD HL,OutputState
    JR Z,FailFile                       ; the escape key
    LD B,WRITE_ERROR_MESSAGE|$80
    CALL ShowError
    JR Retry
.endproc

;; Asks for the recorder's keys, unless the same file used it last, and starts the motor.
;; In: B = the message; C = <USES_INPUT> or <USES_OUTPUT>
;; Out: carry = clear if the escape key was pressed; zero = set then
;; Keeps: BC, DE, IX, IY
.proc StartTape
    LD HL,TapeUser
    LD A,C
    CP [HL]
.if MODEL = 464
    LD [HL],0
.else
    LD [HL],C
.endif
    SCF
    PUSH HL
    PUSH BC
    CALL NZ,AskForRecorder
    POP BC
    POP HL
    SBC A,A                             ; A = $FF for carry = set, or 0
    RET NC
.if MODEL = 464
    LD [HL],C
    JP StartMotor
.else
    CALL StartMotor
    SBC A,A
    RET
.endif
.endproc

;; Waits for three seconds, if a byte is not 0.
;; In: HL = its address
;; Out: carry = clear if the escape key was pressed
;; Keeps: DE, HL, IX, IY
.proc PauseIfSet
    LD A,[HL]
    OR A
    SCF
    RET Z
    LD BC,300                           ; hundredths of a second
    JP WaitOrEscape
.endproc

;; Shows a message and the header that was read.
;; In: B = the message
;; Keeps: IX, IY
.proc ShowReadFile
    LD DE,HeaderRead
    ; Falls into ShowFile.
.endproc

;; Shows a message and a file's name, block number and, in the catalog, type. With the messages off it does nothing.
;; In: B = the message; DE = the header
;; Keeps: IX, IY
.proc ShowFile
    LD A,[MessagesOff]
    OR A
    RET NZ
    LD [LineIsOver],A
    CALL GoToLineStart
    CALL ShowMessageB
    LD A,[DE]
    OR A
    JR NZ,HasName
    LD A,UNNAMED_MESSAGE|$80
    CALL ShowMessage
    LD BC,NAME_SIZE
    JR ShowBlock
    HasName:
    CALL IsCatalog
    LD BC,NAME_SIZE<<8                  ; the catalog shows all 16 characters
    JR Z,ShowName
    LD L,E
    LD H,D
    NextLength:
    LD A,[HL]
    OR A
    JR Z,GotLength
    INC C
    INC HL
    DJNZ NextLength
    GotLength:
    LD A,B                              ; B = the characters that the name has, and C = the rest of the 16
    LD B,C
    LD C,A
    ShowName:
    CALL MakeSpace
    NextCharacter:
    LD A,[DE]
    CALL ToUpper
    OR A
    JR NZ,Show
    LD A,' '
    Show:
    PUSH BC
    PUSH DE
    CALL Text::WriteCharacter           ; a control code is shown as a character
    POP DE
    POP BC
    INC DE
    DJNZ NextCharacter
    CALL PrintSpace
    ShowBlock:
    EX DE,HL                            ; DE = the address of the block's number
    ADD HL,BC
    EX DE,HL
    LD A,BLOCK_MESSAGE|$80
    CALL ShowMessage
    LD B,2
    CALL MakeSpace
    LD A,[DE]
    CALL PrintNumber
    CALL PrintSpace
    INC DE
    CALL IsCatalog
    JR NZ,TestLast
    INC DE
    LD A,[DE]                           ; the type: 0 is $, for BASIC
    AND $0F
    ADD A,'$'
    CALL Print
    JR PrintSpace
    TestLast:
    LD A,[DE]
    LD HL,LineIsOver
    OR [HL]
    RET Z                               ; not the last block, and the message fits on the line
    JR StartLine
.endproc

;; Shows a message and starts a new line.
;; In: A = the message
;; Keeps: C, DE, IX, IY
.proc ShowLine
    CALL ShowMessage
    JR StartLine
.endproc

;; Shows a message on a line of its own.
;; In: B = the message
;; Keeps: C, DE, IX, IY
.proc ShowMessageLine
    LD A,$FF
    ; Falls into ShowError.
.endproc

;; Shows an error's message, with its letter.
;; In: B = the message; A = the error, 1 to 4 for a to d, or $FF for no letter
;; Keeps: C, DE, IX, IY
.proc ShowError
    PUSH AF
    CALL ShowOnNewLine
    POP AF
    ADD A,'a'-1
    CALL NC,Print
    JR StartLine
.endproc

;; Shows a message at the start of a line.
;; In: B = the message
;; Keeps: C, DE, IX, IY
.proc ShowOnNewLine
    CALL Text::GetCursor
    DEC H                               ; not if it is in column 1
    CALL NZ,StartLine
    ; Falls into ShowMessageB.
.endproc

;; Shows a message.
;; In: B = the message
;; Keeps: C, DE, IX, IY
.proc ShowMessageB
    LD A,B
    ; Falls into ShowMessage.
.endproc

;; Shows a message, with a space after each word. A word that doesn't fit goes to the next line.
;; In: A = the message, of which bit 7 doesn't count
;; Out: HL = HL plus 1
;; Keeps: C, DE, IX, IY
.proc ShowMessage
    PUSH HL
    AND $7F
    LD B,A
    LD HL,Messages
    JR Z,ShowWord
    Next:
    LD A,[HL]
    INC HL
    OR A
    JR NZ,Next
    DJNZ Next                           ; each 0 ends a message
    ShowWord:
    LD A,[HL]
    OR A
    JR Z,Done
    CALL ShowPart
    JR ShowWord
    Done:
    POP HL
    INC HL
    RET
.endproc

;; Shows a word of a message, or another message in its place.
;; In: HL = the address; A = the byte there; sign = set for a message
;; Out: HL = the address after it
;; Keeps: C, DE, IX, IY
.proc ShowPart
    JP M,ShowMessage
    PUSH HL
    LD B,0
    CountLetters:
    INC B
    LD A,[HL]
    INC HL
    RLCA                                ; the word's last letter has bit 7 = 1
    JR NC,CountLetters
    CALL MakeSpace
    POP HL
    NextLetter:
    LD A,[HL]
    INC HL
    AND $7F
    CALL Print
    DJNZ NextLetter
    ; Falls into PrintSpace.
.endproc

;; Prints a space.
;; Keeps: F, BC, DE, HL, IX, IY
.proc PrintSpace
    LD A,' '
    JR Print
.endproc

;; Shows a message and waits for a key, unless the messages are off.
;; In: B = the message
;; Out: carry = clear if it was the escape key, with zero = set
;; Keeps: C, DE, IX, IY
.proc AskForRecorder
    LD A,[MessagesOff]
    OR A
    SCF
    RET NZ
    CALL ShowOnNewLine
.if MODEL = 464
    Flush:
    CALL Keyboard::ReadCharacter
    JR C,Flush
.else
    CALL Keyboard::Flush
.endif
    CALL Text::TurnCursorOn
    CALL Keyboard::WaitKey
    CALL Text::TurnCursorOff
.if MODEL = 464
    CP Ascii::ESC                       ; which isn't what the escape key gives here: any key will do
.else
    CP ESCAPE_TOKEN
.endif
    RET Z
    SCF
    ; Falls into StartLine.
.endproc

;; Starts a new line.
;; Keeps: F, BC, DE, HL, IX, IY
.proc StartLine
    CALL GoToLineStart
    LD A,Ascii::LF
    ; Falls into Print.
.endproc

;; Prints a character.
;; In: A = the character
;; Keeps: A, F, BC, DE, HL, IX, IY
.proc Print
    JP Text::Output
.endproc

;; Moves the cursor to the first column.
;; Keeps: A, F, BC, DE, HL, IX, IY
.proc GoToLineStart
    PUSH AF
    PUSH HL
    LD A,1
    CALL Text::SetColumn
    POP HL
    POP AF
    RET
.endproc

;; Starts a new line if a word doesn't fit in the rest of this one.
;; In: B = its length
;; Keeps: BC, DE, IX, IY
.proc MakeSpace
    PUSH DE
    CALL Text::GetWindow
    LD E,H
    CALL Text::GetCursor                ; H = the column, from 1
    LD A,H
    DEC A
    ADD A,E
    ADD A,B
    DEC A
    CP D                                ; D = the window's right column
    POP DE
    RET C
    LD A,$FF
    LD [LineIsOver],A
    JR StartLine
.endproc

;; Prints a number.
;; In: A = the number
;; Keeps: C, DE, HL, IX, IY
.proc PrintNumber
    LD B,$FF
    Divide:
    INC B
    SUB 10
    JR NC,Divide
    ADD A,'0'+10
    PUSH AF
    LD A,B
    OR A
    CALL NZ,PrintNumber                 ; the digits before this one
    POP AF
    JR Print
.endproc

;; Makes a small letter a capital.
;; In: A = the character
;; Out: A = the capital, or the character
;; Keeps: BC, DE, HL, IX, IY
.proc ToUpper
    CP 'a'
    RET C
    CP 'z'+1
    RET NC
    ADD A,<('A'-'a')
    RET
.endproc

;; Tells if the catalog is being shown.
;; Out: zero = set if so
;; Keeps: BC, DE, HL, IX, IY
.proc IsCatalog
    LD A,[InputState]
    CP FILE_CATALOG
    RET
.endproc

;; The messages, each ended by a 0. A word's last letter has bit 7 = 1, and a byte from $80 on stands for another
;; message.
Messages:
    .byte "Pres", 's'|$80, 0            ; 0
    .byte "PLA", 'Y'|$80, "the", 'n'|$80, "an", 'y'|$80, "key", ':'|$80, 0 ; 1
    .byte "erro", 'r'|$80, 0            ; 2
    .byte $80, $81, 0                   ; 3
    .byte $80, "RE", 'C'|$80, "an", 'd'|$80, $81, 0 ; 4
    .byte "Rea", 'd'|$80, $82, 0        ; 5
    .byte "Writ", 'e'|$80, $82, 0       ; 6
    .byte "Rewin", 'd'|$80, "tap", 'e'|$80, 0 ; 7
    .byte "Found ", ' '|$80, 0          ; 8
    .byte "Loadin", 'g'|$80, 0          ; 9
    .byte "Savin", 'g'|$80, 0           ; 10
    .byte 0                             ; 11
    .byte "O", 'k'|$80, 0               ; 12
    .byte "bloc", 'k'|$80, 0            ; 13
    .byte "Unname", 'd'|$80, "file   ", ' '|$80, 0 ; 14

;; Reads a record.
;; In: HL = where it goes; DE = its length; A = its <HEADER_SYNC> or <DATA_SYNC>
;; Out: carry = set if it is read; otherwise A = <LATE_ERROR> or <CHECKSUM_ERROR>, or 0 with zero = set for the escape
;;   key
;; Keeps: IY
;; Also: CAS_READ (SOFT968)
.proc Read
    CALL StartRecord
    PUSH AF
    LD HL,ReadPiece
    JR ReadWith
.endproc

;; Writes a record.
;; In: HL = where it is; DE = its length; A = its <HEADER_SYNC> or <DATA_SYNC>
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>, or 0 with zero = set for the escape key
;; Keeps: IY
;; Also: CAS_WRITE (SOFT968)
.proc Write
    CALL StartRecord
    PUSH AF
    CALL WriteLeader
    LD HL,WritePiece
    CALL C,DoPieces
    CALL C,WriteTrailer
    JR EndRecord
.endproc

;; Compares a record with the memory.
;; In: HL = where it should be; DE = its length; A = its <HEADER_SYNC> or <DATA_SYNC>
;; Out: carry = set if it is the same; otherwise A = <LATE_ERROR>, <CHECKSUM_ERROR> or <DIFFERENT_ERROR>, or 0 with zero
;;   = set for the escape key
;; Keeps: IY
;; Also: CAS_CHECK (SOFT968)
.proc Check
    CALL StartRecord
    PUSH AF
    LD HL,CheckPiece
    ; Falls into ReadWith.
.endproc

;; Reads a record's leader and then its pieces by a routine.
.proc ReadWith
    PUSH HL
    CALL ReadLeader
    POP HL
    CALL C,DoPieces
    ; Falls into EndRecord.
.endproc

;; Ends a record: the sound chip and the interrupts are back, and the motor as it was before.
.proc EndRecord
    POP DE
    PUSH AF
    LD BC,>Port::PPI_CONTROL<<8|Ppi::PORT_A_OUT
    OUT [C],C
    LD BC,>Port::PPI_C<<8|Ppi::MOTOR
    OUT [C],C
    EI
    LD A,D
    CALL SetMotor
    POP AF
    RET
.endproc

;; Gets ready for a record: the motor runs, the interrupts are off, and port A of the 8255 has the row of the escape
;; key, so that a look at it takes no time.
;; In: A = the byte after the leader; HL = the memory's address; DE = the length
;; Out: A = the motor's state before, for <SetMotor>; IX = the memory's address; D = the number of whole pieces before
;;   the last; E = the length of the last piece, or 0 for 256
;; Keeps: IY
.proc StartRecord
    LD [SyncByte],A
    DEC DE
    INC E
    PUSH HL
    PUSH DE
    CALL Sound::Initialize
    POP DE
    POP IX
    CALL StartMotor
    DI
    LD BC,>Port::PPI_A<<8|PSG_PORT_A
    OUT [C],C
    LD BC,>Port::PPI_C<<8|Ppi::PSG_SELECT|Ppi::MOTOR
    OUT [C],C
    LD C,Ppi::MOTOR
    OUT [C],C
    LD BC,>Port::PPI_CONTROL<<8|Ppi::PORT_A_IN
    OUT [C],C
    LD BC,>Port::PPI_C<<8|Ppi::PSG_READ|Ppi::MOTOR|ESCAPE_ROW
    OUT [C],C
    RET
.endproc

;; Reads or writes all pieces of a record.
;; In: HL = the routine for a piece; D, E = the pieces, as after <StartRecord>; IX = the memory's address
;; Out: carry = set if all went well; otherwise A = the error, or 0 with zero = set for the escape key
.proc DoPieces
    LD A,D
    OR A
    JR Z,Last
    Next:
    PUSH HL
    PUSH DE
    LD E,0
    CALL Last
    POP DE
    POP HL
    RET NC
    DEC D
    JR NZ,Next
    Last:
    LD BC,$FFFF
    LD [Checksum],BC
    LD D,1                              ; one piece of 256 bytes, of which E are in the memory
    JP [HL]
.endproc

;; Reads a piece of a record.
;; In: IX = where it goes; D = 1; E = its length, or 0 for 256
;; Out: carry = set if it is read; otherwise A = the error, or 0 with zero = set for the escape key
;; Keeps: IY
.proc ReadPiece
    CALL ReadByte
    RET NC
    LD [IX],A
    INC IX
    DEC D
    DEC E
    JR NZ,ReadPiece
    JR ReadPieceEnd
.endproc

;; Compares a piece of a record with the memory.
;; In: IX = where it should be; D = 1; E = its length, or 0 for 256
;; Out: carry = set if it is the same; otherwise A = the error, or 0 with zero = set for the escape key
;; Keeps: IY
.proc CheckPiece
    CALL ReadByte
    RET NC
    LD B,A
    CALL Kernel::LoadFromRamIx
    XOR B
    LD A,DIFFERENT_ERROR
    RET NZ
    INC IX
    DEC D
    DEC E
    JR NZ,CheckPiece
    ; Falls into ReadPieceEnd.
.endproc

;; Reads the zeros after the last piece, and the checksum.
;; In: D = 1 less the number of bytes that were read, so that D = 1 for 256
;; Out: carry = set if it is right; otherwise A = the error, or 0 with zero = set for the escape key
;; Keeps: IX, IY
.proc ReadPieceEnd
    DEC D
    JR Z,ReadChecksum
    CALL ReadByte
    RET NC
    JR ReadPieceEnd
    ReadChecksum:
    CALL GetChecksum
    CALL ReadByte
    RET NC
    XOR D
    JR NZ,Wrong
    CALL ReadByte
    RET NC
    XOR E
    SCF
    RET Z
    Wrong:
    LD A,CHECKSUM_ERROR
    OR A
    RET
.endproc

;; Writes a piece of a record.
;; In: IX = where it is; D = 1; E = its length, or 0 for 256
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>
;; Keeps: IY
.proc WritePiece
    CALL Kernel::LoadFromRamIx
    CALL WriteByte
    RET NC
    INC IX
    DEC D
    DEC E
    JR NZ,WritePiece
    Fill:
    DEC D
    JR Z,WriteChecksum                  ; the piece has 256 bytes
    XOR A
    CALL WriteByte
    RET NC
    JR Fill
    WriteChecksum:
    CALL GetChecksum
    CALL WriteByte
    RET NC
    LD A,E
    JP WriteByte
.endproc

;; Waits for a leader with the right byte after it.
;; Out: carry = set if it is there; otherwise the escape key was pressed, and A = 0 with zero = set
;; Keeps: DE, IX, IY
.proc ReadLeader
    PUSH DE
    CALL TryLeader
    POP DE
    RET C
    OR A
    RET Z
    JR ReadLeader
.endproc

;; Waits for 256 pulses, takes their average length, and waits for the zero bit and the byte after it.
;; Out: carry = set if it is the right byte; otherwise A = 0 for the escape key
;; Keeps: IX, IY
.proc TryLeader
    LD L,%01010101                      ; bit 7 = the level that is there: each pulse turns the bits, so that it changes
    CALL MeasureLeaderPulse
    RET NC
    LD DE,0
    LD H,D
    Next:
    CALL MeasureLeaderPulse
    RET NC
    EX DE,HL
    LD B,0
    ADD HL,BC                           ; D gets the average, as 256 of them are added
    EX DE,HL
    DEC H
    JR NZ,Next

    ; The average moves with each pulse. Two pulses that are together shorter than one and a quarter of it are a zero
    ; bit.
    TestPulse:
    LD H,C                              ; the pulse before
    LD A,C
    SUB D
    LD C,A
    SBC A,A
    LD B,A
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    CALL MeasureLeaderPulse
    RET NC
    LD A,D
    SRL A
    SRL A
    ADC A,D
    SUB H
    JR C,TestPulse
    SUB C
    JR C,TestPulse
    LD A,D
    RRA
    ADC A,D
    LD H,A                              ; a bit longer than 1.5 pulses of the leader is a one, which has two
    LD [ReadLevel],HL
    CALL ReadByte
    RET NC
    LD HL,SyncByte
    XOR [HL]
    RET NZ
    SCF
    RET
.endproc

;; Writes the leader and the byte after it.
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>, or 0 with zero = set for the escape key
;; Keeps: DE, IX, IY
.proc WriteLeader
    CALL WaitHundredth
    LD HL,LEADER_BITS
    CALL WriteOnes
    RET NC
    OR A                                ; a zero bit
    CALL WriteBit
    RET NC
    LD A,[SyncByte]
    JP WriteByte
.endproc

;; Writes the one bits after the last piece.
;; Out: carry = set if they are written, even if one was late; otherwise A = 0 and zero = set, for the escape key
;; Keeps: DE, IX, IY
.proc WriteTrailer
    LD HL,TRAILER_BITS
    ; Falls into WriteOnes.
.endproc

;; Writes one bits.
;; In: HL = their number
;; Out: carry = set if they are written, even if one was late; otherwise A = 0 and zero = set, for the escape key
;; Keeps: DE, IX, IY
.proc WriteOnes
    LD B,>Port::PPI_A
    IN A,[C]
    AND 1<<ESCAPE_BIT
    RET Z
    PUSH HL
    SCF
    CALL WriteBit
    POP HL
    DEC HL
    LD A,H
    OR L
    JR NZ,WriteOnes
    SCF
    RET
.endproc

;; Adds a bit to the checksum, with the polynomial $1021.
;; In: A = the bit, in bit 7
;; Keeps: BC, DE, IX, IY
.proc AddToChecksum
    LD HL,[Checksum]
    XOR H
    JP P,Shift
    LD A,H
    XOR $08
    LD H,A
    LD A,L
    XOR $10
    LD L,A
    SCF
    Shift:
    ADC HL,HL
    LD [Checksum],HL
    RET
.endproc

;; Gets the checksum as it is on the tape, with its bits turned.
;; Out: D = the first byte; E = the second byte
;; Keeps: BC, IX, IY
.proc GetChecksum
    LD HL,[Checksum]
    LD A,L
    CPL
    LD E,A
    LD A,H
    CPL
    LD D,A
    RET
.endproc

;; Reads a byte.
;; Out: carry = set if it is read, and A = the byte; otherwise A = <LATE_ERROR>
;; Keeps: DE, IX, IY
.proc ReadByte
    PUSH DE
    LD E,8
    NextBit:
    LD HL,[ReadLevel]                   ; H = the length that parts zeros from ones, and L has the level
    CALL MeasurePulse
    CALL C,WaitForChange                ; the second pulse of the bit is added to the first one's length
    JR NC,Done
    LD A,H
    SUB C                               ; a one bit's is longer
    SBC A,A
    RL D
    CALL AddToChecksum
    DEC E
    JR NZ,NextBit
    LD A,D
    SCF
    Done:
    POP DE
    RET
.endproc

;; Measures a pulse, and looks for the escape key.
;; In: L = the level, in bit 7
;; Out: carry = set if it is there; C = its length; L = the next level; otherwise A = <LATE_ERROR>, or 0 for the escape
;;   key
;; Keeps: DE, H, IX, IY
.proc MeasureLeaderPulse
    LD B,>Port::PPI_A
    IN A,[C]
    AND 1<<ESCAPE_BIT
    RET Z
    ; Falls into MeasurePulse.
.endproc

;; Measures the time from the last change of the signal to the next one.
;; In: L = the level, in bit 7
;; Out: carry = set if the change comes in time; C = the time; L = the next level; otherwise A = <LATE_ERROR>
;; Keeps: DE, H, IX, IY
.proc MeasurePulse
    LD A,R                              ; the time that has gone since the last change, in fetches
    ADD A,3
    RRCA
    RRCA
    AND $1F
    LD C,A
    ; Falls into WaitForChange.
.endproc

;; Goes on measuring, until the signal changes.
;; In: C = the time so far; L = the level, in bit 7
;; Out: carry = set if the change comes in time; C = the time; L = the next level; otherwise A = <LATE_ERROR>
;; Keeps: DE, H, IX, IY
.proc WaitForChange
    LD B,>Port::PPI_B
    Next:
    LD A,C
    ADD A,2
    LD C,A
    JR C,Late
    IN A,[C]
    XOR L
    AND TAPE_INPUT
    JR NZ,Next
    XOR A
    LD R,A
    RRC L
    SCF
    RET
    Late:
    XOR A
    LD R,A
    INC A
    RET
.endproc

;; Writes a byte.
;; In: A = the byte
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>
;; Keeps: DE, IX, IY
.proc WriteByte
    PUSH DE
    LD E,8
    LD D,A
    NextBit:
    RLC D
    CALL WriteBit
    JR NC,Done
    DEC E
    JR NZ,NextBit
    Done:
    POP DE
    RET
.endproc

;; Writes the bit that the call before was given, and keeps this one's length for the next call.
;;
;; In this way the length can depend on the bit that follows: before a one a bit is written shorter, and a one's own is
;; longer than twice a zero's, by <WritePrecompensation>.
;; In: carry = the bit
;; Out: carry = set if it is written in time, and A is not 0
;; Keeps: DE, IX, IY
.proc WriteBit
    LD BC,[WriteLength]                 ; C = the length of the bit's halves, and B = the precompensation
    LD HL,[WriteZeroLength]             ; L = the length for a zero
    SBC A,A
    LD H,A                              ; the bit, for the checksum
    JR Z,Store
    LD A,L
    ADD A,A
    ADD A,B
    LD L,A
    LD A,C
    SUB B
    LD C,A
    Store:
    LD A,L
    LD [WriteLength],A
    LD L,Ppi::TAPE_LOW
    CALL WriteLevel
    JR C,SecondHalf
    SUB C
    JR NC,Done                          ; far too late

    ; It was a little late: the second half is shorter by that.
    CPL
    INC A
    LD C,A
    SecondHalf:
    LD A,H
    CALL AddToChecksum
    LD L,Ppi::TAPE_HIGH
    CALL WriteLevel
    Done:
    LD A,LATE_ERROR
    RET
.endproc

;; Waits until a time has gone since the last change of the signal, and changes it.
;; In: C = the time; L = what to write to the 8255's control port
;; Out: carry = set if it is in time; otherwise A = by how much it is too late, with carry = clear
;; Keeps: C, DE, HL, IX, IY
.proc WriteLevel
    LD A,R
    SRL A
    SUB C
    JR NC,Write
    Wait:
    INC A
    JR NZ,Wait
    Write:
    LD B,>Port::PPI_CONTROL
    OUT [C],L
    PUSH AF
    XOR A
    LD R,A
    POP AF
    RET
.endproc

;; Starts the recorder's motor, and waits for it to get to its speed.
;; Out: carry = set, or clear if the escape key was pressed; A = the state before, for <SetMotor>
;; Keeps: BC, DE, HL, IX, IY
;; Also: CAS_START_MOTOR (SOFT968)
.proc StartMotor
    LD A,Ppi::MOTOR
    JR SetMotor
.endproc

;; Stops the recorder's motor.
;; Out: carry = set; A = the state before, for <SetMotor>
;; Keeps: BC, DE, HL, IX, IY
;; Also: CAS_STOP_MOTOR (SOFT968)
.proc StopMotor
    LD A,<~Ppi::MOTOR
    ; Falls into SetMotor.
.endproc

;; Starts the recorder's motor, with a wait of two seconds if it was off, or stops it.
;; In: A = the state, with <Ppi::MOTOR> for on
;; Out: carry = set, or clear if the escape key was pressed; A = the state before
;; Keeps: BC, DE, HL, IX, IY
;; Also: CAS_RESTORE_MOTOR (SOFT968)
.proc SetMotor
    PUSH BC
    LD B,>Port::PPI_C
    IN C,[C]
    INC B
    AND Ppi::MOTOR
    LD A,Ppi::CLEAR_BIT_4
    JR Z,Set
    INC A
    Set:
    OUT [C],A
    SCF
    JR Z,Done
    LD A,C
    AND Ppi::MOTOR
    PUSH BC
    LD BC,200                           ; hundredths of a second
    SCF
    CALL Z,WaitOrEscape
    POP BC
    Done:
    LD A,C
    POP BC
    RET
.endproc

;; Waits, unless the escape key is pressed.
;; In: BC = the time in hundredths of a second
;; Out: carry = clear if the escape key was pressed, with A = 0 and zero = set
;; Keeps: DE, HL, IX, IY
.proc WaitOrEscape
    PUSH BC
    PUSH HL
    CALL WaitHundredth
    LD A,ESCAPE_KEY
    CALL Keyboard::TestKey
    POP HL
    POP BC
    JR NZ,Escape
    DEC BC
    LD A,B
    OR C
    JR NZ,WaitOrEscape
    SCF
    RET
    Escape:
    XOR A
    RET
.endproc

;; Waits for a hundredth of a second.
;; Keeps: DE, HL, IX, IY
.proc WaitHundredth
    LD BC,1666                          ; times six microseconds
    Next:
    DEC BC
    LD A,B
    OR C
    JR NZ,Next
    RET
.endproc

.if MODEL = 464

    .res 6, $C7                         ; not used

.endif

.endscope
