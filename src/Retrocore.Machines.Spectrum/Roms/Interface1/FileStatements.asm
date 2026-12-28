; retrocore: style=strict

;; The statements SAVE *, LOAD *, VERIFY * and MERGE *, over the network and the serial port. For files on a cartridge
;; they use `MicrodriveFiles.asm`.
;;
;; Through a channel a file is its header, the 9 bytes from <FileType> to <AutoStartLine>, and then its bytes.

;; The statement SAVE *.
.proc SaveStatement
    SET SAVING,[IY+InterfaceFlags-ErrorNumber]
    CALL GetFileOperands
    LD A,[Device]
    CP 'B'
    JR Z,SendHeader
    CP 'N'
    JR NZ,Microdrive
    CALL TestStation
    CALL MakeTemporaryNetworkChannel
    JR SendHeader
    Microdrive:
    CALL TestMicrodriveFile             ; device `t` is an error here
    JP RunSave
    SendHeader:
    LD B,FILE_HEADER_SIZE
    LD HL,FileType
    NextHeaderByte:
    CALL SendByte
    INC HL
    DJNZ NextHeaderByte
    LD HL,[FileStart]
    BIT USES_NETWORK,[IY+InterfaceFlags-ErrorNumber]
    JR Z,SendBytes                      ; the serial port's channel isn't made for this
    LD A,[FileType]
    CP TapeType::BYTES
    JR NC,SendBytes
    LD DE,NETWORK_CHANNEL_SIZE          ; the channel has moved the program, or its array, up
    ADD HL,DE
    SendBytes:
    LD BC,[FileLength]
    NextByte:
    LD A,C
    OR B
    JR Z,SendDone
    .if VERSION = VERSION_1
    CALL SendByte
    .else
    PUSH IX
    CALL SendByte
    POP IX
    .endif
    DEC BC
    INC HL
    JR NextByte
.endproc

;; Ends the statement, after <SendByte> has sent all of a file.
.proc SendDone
    JP CompareHeaders::Done
.endproc

;; Sends a byte of a file.
;; In: HL = the byte's address
;; Keeps: BC, HL
.proc SendByte
    PUSH HL
    PUSH BC
    BIT USES_NETWORK,[IY+InterfaceFlags-ErrorNumber]
    LD A,[HL]
    JR NZ,Network
    CALL SendSerialByte
    JR Done
    Network:
    CALL WriteNetwork
    Done:
    POP BC
    POP HL
    RET
.endproc

;; The statement LOAD *.
.proc LoadStatement
    SET LOADING,[IY+InterfaceFlags-ErrorNumber]
    CALL GetFileOperands
    JP GetFile
.endproc

;; The statement VERIFY *.
.proc VerifyStatement
    SET VERIFYING,[IY+InterfaceFlags-ErrorNumber]
    CALL GetFileOperands
    JP GetFile
.endproc

;; The statement MERGE *.
.proc MergeStatement
    SET MERGING,[IY+InterfaceFlags-ErrorNumber]
    CALL GetFileOperands
.endproc

;; Gets a file for LOAD, VERIFY or MERGE: compares its header with the one that the statement wants, and then gets its
;; bytes.
.proc GetFile
    LD HL,FileType
    LD DE,WantedType
    LD BC,FILE_HEADER_SIZE-2
    LDIR
    LD A,[Device]
    CP 'N'
    JR Z,Network
    CP 'B'
    JR Z,ReceiveHeader
    CALL TestMicrodriveFile
    CALL OpenSavedFile                  ; the header, and the file's first record
    JR CompareHeaders
    Network:
    CALL TestStation
    CALL MakeTemporaryNetworkChannel
    ReceiveHeader:
    LD HL,FileType
    LD B,FILE_HEADER_SIZE
    NextHeaderByte:
    PUSH HL
    PUSH BC
    BIT USES_NETWORK,[IY+InterfaceFlags-ErrorNumber]
    JR Z,FromSerial
    FromNetwork:
    CALL ReceiveNetworkByte
    JR NC,FromNetwork                   ; nothing yet
    JR Store
    FromSerial:
    CALL ReceiveSerialByte
    JR NC,FromSerial                    ; nothing yet
    Store:
    POP BC
    POP HL
    LD [HL],A
    INC HL
    DJNZ NextHeaderByte
.endproc

;; Goes on with a file's bytes, if the header in <FileType> is one that the statement can take.
;; In: WantedType = the header that the statement wants
;; Errors: Wrong file type, MERGE error, CODE error, Verification has failed, Out of memory
.proc CompareHeaders
    LD A,[WantedType]
    LD B,A
    LD A,[FileType]
    CP B
    JR NZ,WrongType                     ; another kind
    CP TapeType::BYTES
    JR Z,IntoPlace
    JR C,ProgramOrArray
    WrongType:
    RST $20
    .byte Interface1Error::WRONG_FILE_TYPE
    ProgramOrArray:
    BIT MERGING,[IY+InterfaceFlags-ErrorNumber]
    JR NZ,Merge
    BIT VERIFYING,[IY+InterfaceFlags-ErrorNumber]
    JP Z,Load
    ;; Takes a file that goes to where one of its size is: LOAD's bytes of memory, or anything that is compared.
    IntoPlace:
    BIT MERGING,[IY+InterfaceFlags-ErrorNumber]
    JR Z,TestLength
    RST $20
    .byte Interface1Error::MERGE_ERROR
    TestLength:
    LD HL,[WantedLength]
    LD DE,[FileLength]
    LD A,H
    OR L
    JR Z,GetPlace                       ; any length is right
    SBC HL,DE
    JR NC,GetPlace                      ; the file is no longer than that
    BIT LOADING,[IY+InterfaceFlags-ErrorNumber]
    JR Z,VerifyError
    RST $20
    .byte Interface1Error::CODE_ERROR
    VerifyError:
    RST $20
    .byte Interface1Error::VERIFICATION

    ; Where to put it: at the statement's address, or the file's own.
    GetPlace:
    LD HL,[WantedStart]
    LD A,[IX+Channel::LETTER]
    CP 'M' | TEMPORARY
    JR NZ,NotMicrodrive
    LD HL,[MovedStart]                  ; a new channel may have moved it
    JR TestPlace
    NotMicrodrive:
    BIT USES_NETWORK,[IY+InterfaceFlags-ErrorNumber]
    JR Z,TestPlace
    LD A,[FileType]
    CP TapeType::BYTES
    JR Z,TestPlace
    LD BC,NETWORK_CHANNEL_SIZE
    ADD HL,BC
    TestPlace:
    LD A,H
    OR L
    JR NZ,TestProgram
    LD HL,[FileStart]
    TestProgram:
    LD A,[FileType]
    AND A
    JR NZ,Receive
    LD HL,[ProgramStart]
    Receive:
    CALL ReceiveBlock
    JR Done
    Merge:
    LD A,[AutoStartLine+1]
    AND $C0                             ; a line's number is below $4000
    JR NZ,IntoWorkspace                 ; it has none to start with
    CALL CloseTemporaryChannels         ; a program that starts itself can't be merged
    RST $20
    .byte Interface1Error::MERGE_ERROR
    IntoWorkspace:
    LD BC,[FileLength]
    PUSH BC
    INC BC
    CallMain MainRom::Restart30
    LD [HL],VARIABLES_END
    EX DE,HL
    POP DE
    PUSH HL
    CALL ReceiveBlock
    POP HL                              ; HL = the program in the workspace
    CallMain MainRom::MergeProgramMerge
    Done:
    LD A,[IX+Channel::LETTER]
    CP 'M' | TEMPORARY
    JR NZ,TestNetwork
    CALL CloseFile
    JR Finish
    TestNetwork:
    BIT USES_NETWORK,[IY+InterfaceFlags-ErrorNumber]
    JR Z,Finish
    CALL FlushNetwork                   ; tells the other computer that the file has ended
    CALL CloseTemporaryChannels
    Finish:
    JP FinishStatement
    ;; Loads a program or an array, for which the memory has to be made to fit.
    Load:
    LD DE,[FileLength]
    LD HL,[WantedStart]                 ; the array's or the program's address, or 0
    PUSH HL
    LD A,H
    OR L
    JR NZ,HasOld                        ; there is an old one
    INC DE
    INC DE
    INC DE
    EX DE,HL
    JR TestMemory
    HasOld:
    LD HL,[WantedLength]
    EX DE,HL
    SCF
    SBC HL,DE                           ; HL = how much longer the new one is, less 1
    JR C,HasRoom                        ; the new one isn't longer
    TestMemory:
    LD DE,5
    ADD HL,DE
    LD B,H
    LD C,L
    CallMain MainRom::TestRoom
    HasRoom:
    POP HL
    LD A,[FileType]
    AND A
    JR Z,Program                        ; it's a program

    ; An array: the old one of this name goes.
    LD A,H
    OR L
    JR Z,MakeArray                      ; there is none
    LD A,[IX+Channel::LETTER]
    CP 'M' | TEMPORARY
    JR NZ,IsNetwork
    LD HL,[MovedStart]
    JR RemoveOld
    IsNetwork:
    BIT USES_NETWORK,[IY+InterfaceFlags-ErrorNumber]
    JR Z,RemoveOld
    LD DE,NETWORK_CHANNEL_SIZE
    ADD HL,DE
    RemoveOld:
    DEC HL
    LD B,[HL]
    DEC HL
    LD C,[HL]                           ; BC = its length
    DEC HL
    INC BC
    INC BC                              ; with its letter and length
    INC BC
    CallMain MainRom::Reclaim

    ; The new one goes before the variables' end mark.
    MakeArray:
    LD HL,[EditLine]
    DEC HL
    LD BC,[FileLength]
    PUSH BC
    INC BC
    INC BC
    INC BC
    LD A,[WantedStart+2]
    PUSH AF
    CallMain MainRom::MakeRoom
    INC HL
    POP AF                              ; the letter
    LD [HL],A
    POP DE
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    ReceiveBytes:
    CALL ReceiveBlock
    JP Done

    ; A program: the old one and all variables go.
    Program:
    RES JUST_CREATED,[IY+InterfaceFlags-ErrorNumber]
    LD DE,[ProgramStart]
    LD HL,[EditLine]
    DEC HL
    CallMain MainRom::ReclaimUpTo       ; leaves their end mark
    LD BC,[FileLength]
    LD HL,[ProgramStart]
    CallMain MainRom::MakeRoom
    INC HL
    LD BC,[ProgramLength]
    ADD HL,BC
    LD [VariablesStart],HL              ; HL = the variables
    LD A,[AutoStartLine+1]
    LD H,A
    AND $C0                             ; a line's number is below $4000
    JR NZ,Place                         ; it has none to start with
    SET JUST_CREATED,[IY+InterfaceFlags-ErrorNumber] ; so that BREAK starts the computer again
    LD A,[AutoStartLine]
    LD L,A
    LD [NewLineNumber],HL
    LD [IY+NewStatement-ErrorNumber],0  ; starts there, at the line's first statement
    Place:
    LD HL,[ProgramStart]
    LD DE,[FileLength]
    DEC HL
    LD [DataPointer],HL
    INC HL
    JR ReceiveBytes
.endproc

;; Gets a file's bytes and puts them in memory, or compares them.
;; In: HL = the address; DE = the count
;; Errors: Verification has failed
.proc ReceiveBlock
    LD A,D
    OR E
    RET Z
    LD A,[IX+Channel::LETTER]
    CP 'M' | TEMPORARY
    JR NZ,NextByte
    CALL LoadFile
    RET
    NextByte:
    PUSH HL
    PUSH DE
    BIT USES_NETWORK,[IY+InterfaceFlags-ErrorNumber]
    JR Z,FromSerial
    FromNetwork:
    CALL ReceiveNetworkByte
    JR NC,FromNetwork
    JR HasByte
    FromSerial:
    CALL ReceiveSerialByte
    JR NC,FromSerial
    HasByte:
    POP DE
    DEC DE
    POP HL
    BIT VERIFYING,[IY+InterfaceFlags-ErrorNumber]
    JR NZ,Compare
    LD [HL],A
    JR Same
    Compare:
    CP [HL]
    JR Z,Same
    RST $20
    .byte Interface1Error::VERIFICATION
    Same:
    INC HL
    LD A,E
    OR D
    JR NZ,NextByte
    RET
.endproc

;; Loads the program `run` of drive 1, for the first RUN after the computer's start. It runs if it was saved with LINE.
.proc LoadRun
    LD BC,1
    LD [Drive],BC
    LD BC,RunNameEnd-RunName
    LD [NameLength],BC
    LD BC,RunName
    LD [NameStart],BC
    SET LOADING,[IY+InterfaceFlags-ErrorNumber]
    CALL ProgramHeader::Make
    LD HL,FileType
    LD DE,WantedType
    LD BC,FILE_HEADER_SIZE
    LDIR
    SET NO_JUMP,[IY+NewStatement-ErrorNumber]
    CALL OpenSavedFile
    JP CompareHeaders
.endproc

;; The name of the program that the first RUN loads.
RunName:
    .byte "run"
;; The end of <RunName>.
RunNameEnd:
