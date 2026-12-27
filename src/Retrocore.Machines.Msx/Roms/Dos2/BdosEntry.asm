; retrocore: style=strict

;; The entry of the functions of MSX-DOS for Disk BASIC and for programs that call them through the ROM.
;;
;; The kernel works with its own segments in memory, so it can't reach what the caller has in page 0 to 2, nor the ROM's
;; slot. So this entry copies texts and other parameters to buffers at the top of memory, calls the kernel with these,
;; and copies the results back.

;; Puts the first segments back into pages 0 to 2.
;; Keeps: BC, DE, HL
.proc RestoreSegments
    LD A,[FirstSegments]
    CALL PutPage0
    LD A,[FirstSegments+1]
    CALL PutPage1
    LD A,[FirstSegments+2]
    CALL PutPage2
    RET
.endproc

;; Ends a program, for the kernel, by <EndRoutine>: goes to the routine at <BreakEntry>.
;; In: A = the error
.proc EndProgramRoutine
    EXX
    LD B,A                              ; the routine finds the error in B' too
    EXX
    LD SP,[CallerStack]
    LD HL,[BreakEntry]
    JP CallThroughRam::JumpThroughRam
.endproc

;; Takes a disk error to the routine at <DiskErrorEntry>, for the kernel, by <DiskErrorRoutine>.
;;
;; The routine is one as for MSX-DOS1. It gets the drive from 0 in A, and the error's code for MSX-DOS1 in C, and
;; answers 0 to ignore the error, 1 to try again and 2 to stop.
;; In: A' = the error's code for MSX-DOS1, B = the drive, C = the error's flags
;; Out: A = 1 to stop, 2 to try again, 3 to ignore the error
.proc CallDiskErrorRoutine
    EX AF,AF'
    LD L,C                              ; L keeps the flags
    LD C,A
    LD A,B
    DEC A
    LD B,L                              ; the routine gets them in B
    LD HL,[DiskErrorEntry]
    CALL CallThroughRam
    LD A,3
    SUB C
    EI
    RET
.endproc

;; Calls the routine whose address is at HL, with RAM in page 1, and then puts the ROM back.
.proc CallThroughRam
    PUSH HL
    LD HL,SelectDiskRom
    EX [SP],HL
    ;; Goes there without coming back.
    JumpThroughRam:
    PUSH HL
    LD HL,JumpThrough
    EX [SP],HL
    JP SelectRam
.endproc

;; Counts the ticks of the kernel, with every interrupt of the timer.
;; Keeps: DE
.proc CountTicks
    DI
    LD A,1
    LD [BreakCheckCount],A
    LD HL,TenthCount
    INC [HL]
    LD A,[TenthTicks]
    CP [HL]
    JR NZ,ChangeRandom
    LD [HL],0

    ; <PrintTicks> goes down to 1, and stays 0 if it was. <StateTicks> goes up to 7.
    LD A,[PrintTicks]
    CP 2
    ADC A,$FF                           ; less 1, and 1 more below 2
    LD [PrintTicks],A
    LD A,[StateTicks]
    CP 7
    ADC A,0
    LD [StateTicks],A

    ; Shift a bit into <RandomSource> that depends on two of its others.
    ChangeRandom:
    LD HL,[RandomSource]
    LD A,[RandomSource+2]
    LD C,A
    RRCA
    RRCA
    RRCA
    XOR C
    RLA
    RLA
    ADC HL,HL
    LD A,C
    ADC A,A
    LD [RandomSource+2],A
    LD [RandomSource],HL
    RET
.endproc

;; Does a function of MSX-DOS, for <FunctionsJump>, which has changed IX.
;; The results are the function's.
;; In: C = the function, with its parameters
.proc FunctionsEntry
    LD IX,[FunctionIx]
.endproc

;; Does a function of MSX-DOS, with the stack at <FunctionStack> unless that is in use already.
;; In: C = the function, with its parameters
;; Out: as the function, F = Z if A is 0
.proc BdosEntry
    EX AF,AF'
    EXX
    LD HL,EndProgramRoutine
    LD [EndRoutine],HL
    LD HL,CallDiskErrorRoutine
    LD [DiskErrorRoutine],HL
    LD HL,[FunctionStack]
    OR A                                ; is the stack above, or below, those bytes?
    SBC HL,SP
    JR C,ChangeStack
    LD BC,FUNCTION_STACK
    SBC HL,BC
    JR C,SameStack
    ChangeStack:
    LD [CallerStack],SP
    LD SP,[FunctionStack]
    CALL Dispatch
    LD SP,[CallerStack]
    OR A
    RET
    SameStack:
    CALL Dispatch
    OR A
    RET
.endproc

;; Goes to a function's routine in <FunctionTable>.
;; In: C = the function, A' and F' = the caller's A and F
.proc Dispatch
    EXX
    PUSH HL
    LD A,C
    CP DOS_REDIR + 1
    JR C,Known
    LD A,$1C                            ; an unknown function, which the kernel answers
    Known:
    LD HL,FunctionTable
    ADD A,A
    ADD A,L
    LD L,A
    JR NC,HaveEntry
    INC H
    HaveEntry:
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX [SP],HL
    EX AF,AF'
    RET
.endproc

;; How each function gets its parameters and gives its results.
FunctionTable:
    .word CallWithBuffers::Call         ; <DOS_TERM0>
    .word OldResult                     ; <DOS_CONIN>
    .word OldResult                     ; <DOS_CONOUT>
    .word OldResult                     ; <DOS_AUXIN>
    .word OldResult                     ; <DOS_AUXOUT>
    .word OldResult                     ; <DOS_LSTOUT>
    .word OldResult                     ; <DOS_DIRIO>
    .word OldResult                     ; <DOS_DIRIN>
    .word OldResult                     ; <DOS_INNOE>
    .word OutputText                    ; <DOS_STROUT>
    .word InputLine                     ; <DOS_BUFIN>
    .word OldResult                     ; <DOS_CONST>
    .word OldResult                     ; <DOS_CPMVER>
    .word OldResult                     ; <DOS_DSKRST>
    .word OldResult                     ; <DOS_SELDSK>
    .word SequentialBlock               ; <DOS_FOPEN>
    .word SequentialBlock               ; <DOS_FCLOSE>
    .word SequentialBlock               ; <DOS_SFIRST>
    .word OldResult                     ; <DOS_SNEXT>
    .word SequentialBlock               ; <DOS_FDEL>
    .word SequentialBlock               ; <DOS_RDSEQ>
    .word SequentialBlock               ; <DOS_WRSEQ>
    .word SequentialBlock               ; <DOS_FMAKE>
    .word SequentialBlock               ; <DOS_FREN>
    .word OldResult                     ; <DOS_LOGIN>
    .word OldResult                     ; <DOS_CURDRV>
    .word OldResult                     ; <DOS_SETDTA>
    .word GetAllocation                 ; <DOS_ALLOC>
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word RandomBlock                   ; <DOS_RDRND>
    .word RandomBlock                   ; <DOS_WRRND>
    .word RandomBlock                   ; <DOS_FSIZE>
    .word RandomBlock                   ; <DOS_SETRND>
    .word CallWithBuffers::Call         ; none
    .word RecordsBlock                  ; <DOS_WRBLK>
    .word RecordsBlock                  ; <DOS_RDBLK>
    .word RandomBlock                   ; <DOS_WRZER>
    .word CallWithBuffers::Call         ; none
    .word ReturnC                       ; <DOS_GDATE>
    .word ReturnC                       ; <DOS_SDATE>
    .word ReturnC                       ; <DOS_GTIME>
    .word ReturnC                       ; <DOS_STIME>
    .word OldResult                     ; <DOS_VERIFY>
    .word CallWithBuffers::Call         ; <DOS_RDABS>
    .word CallWithBuffers::Call         ; <DOS_WRABS>
    .word GetDiskParameters             ; <DOS_DPARM>
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word CallWithBuffers::Call         ; none
    .word FindFile                      ; <DOS_FFIRST>
    .word FindFile::FindNextFile        ; <DOS_FNEXT>
    .word FindFile                      ; <DOS_FNEW>
    .word TwoNames::OneName             ; <DOS_OPEN>
    .word TwoNames::OneName             ; <DOS_CREATE>
    .word CallWithBuffers::Call         ; <DOS_CLOSE>
    .word CallWithBuffers::Call         ; <DOS_ENSURE>
    .word CallWithBuffers::Call         ; <DOS_DUP>
    .word CallWithBuffers::Call         ; <DOS_READ>
    .word CallWithBuffers::Call         ; <DOS_WRITE>
    .word CallWithBuffers::Call         ; <DOS_SEEK>
    .word CallWithBuffers::Call         ; <DOS_IOCTL>
    .word TwoNames::OneName             ; <DOS_HTEST>
    .word TwoNames::OneName             ; <DOS_DELETE>
    .word TwoNames                      ; <DOS_RENAME>
    .word TwoNames                      ; <DOS_MOVE>
    .word TwoNames::OneName             ; <DOS_ATTR>
    .word TwoNames::OneName             ; <DOS_FTIME>
    .word CallWithBuffers::Call         ; <DOS_HDELETE>
    .word NameAtHl                      ; <DOS_HRENAME>
    .word NameAtHl                      ; <DOS_HMOVE>
    .word CallWithBuffers::Call         ; <DOS_HATTR>
    .word CallWithBuffers::Call         ; <DOS_HFTIME>
    .word CallWithBuffers::Call         ; <DOS_GETDTA>
    .word CallWithBuffers::Call         ; <DOS_GETVFY>
    .word GetPath                       ; <DOS_GETCD>
    .word WithPath                      ; <DOS_CHDIR>
    .word ParsePath                     ; <DOS_PARSE>
    .word ParseName                     ; <DOS_PFILE>
    .word CallWithBuffers::Call         ; <DOS_CHKCHR>
    .word GetPath                       ; <DOS_WPATH>
    .word CallWithBuffers::Call         ; <DOS_FLUSH>
    .word CallWithBuffers::Call         ; <DOS_FORK>
    .word CallWithBuffers::Call         ; <DOS_JOIN>
    .word CallWithBuffers::Call         ; <DOS_TERM>
    .word CallWithBuffers::Call         ; <DOS_DEFAB>
    .word CallWithBuffers::Call         ; <DOS_DEFER>
    .word CallWithBuffers::Call         ; <DOS_ERROR>
    .word ExplainError                  ; <DOS_EXPLAIN>
    .word CallWithBuffers::Call         ; <DOS_FORMAT>
    .word CallWithBuffers::Call         ; <DOS_RAMD>
    .word CallWithBuffers::Call         ; <DOS_BUFFER>
    .word CallWithBuffers::Call         ; <DOS_ASSIGN>
    .word CallWithBuffers::Call         ; <DOS_GENV>
    .word CallWithBuffers::Call         ; <DOS_SENV>
    .word CallWithBuffers::Call         ; <DOS_FENV>
    .word CallWithBuffers::Call         ; <DOS_DSKCHK>
    .word CallWithBuffers::Call         ; <DOS_DOSVER>
    .word CallWithBuffers::Call         ; <DOS_REDIR>

;; Calls a function that gives HL as A and B too, as the functions of CP/M do.
.proc OldResult
    CALL CallWithBuffers::Call
    LD A,L
    LD B,H
    RET
.endproc

;; Shows a text up to a dollar sign, for <DOS_STROUT>.
;; In: DE = the text
;; Out: A = 0, B = 0, HL = 0
.proc OutputText
    LD A,[DE]
    INC DE
    CP '$'
    JR Z,InputLine::GiveZero
    PUSH DE
    LD E,A
    LD C,DOS_CONOUT
    CALL CallWithBuffers::Call
    POP DE
    JR OutputText
.endproc

;; Reads a line, for <DOS_BUFIN>.
;; In: DE = a buffer, whose first byte has its size
;; Out: A = 0, B = 0, HL = 0; the buffer's second byte has the line's length, and the line is after it
.proc InputLine
    PUSH DE
    LD A,[DE]
    LD DE,[StringBuffer]
    LD [DE],A
    CALL CallWithBuffers::Call
    POP DE
    LD A,[DE]
    INC DE
    LD HL,[StringBuffer]
    INC HL
    LD C,A
    LD B,0
    INC BC                              ; one more, for the length
    LDIR
    GiveZero:
    XOR A
    LD B,A
    LD L,A
    LD H,A
    RET
.endproc

;; Gives a disk's sizes, for <DOS_ALLOC>.
;; Out: A = the sectors of a cluster, BC = a sector's size, HL = the free clusters, DE = all clusters
.proc GetAllocation
    CALL CallWithBuffers::Call
    LD A,C
    LD BC,SECTOR_SIZE
    RET
.endproc

;; Calls a function for a file control block of 33 bytes.
;; In: DE = the block
;; Out: A = the result, L = the same, B = H
.proc SequentialBlock
    LD A,33
    .byte $21                           ; `LD HL,nn`: it takes the next instruction with it
.endproc

;; Calls a function for a file control block of 36 bytes, with the number of a record.
;; In: DE = the block
;; Out: A = the result, L = the same, B = H
.proc RandomBlock
    LD A,36
    PUSH DE
    EXX
    POP HL
    LD C,A
    LD B,0
.endproc

;; Copies a file control block to <StringBuffer>, calls the function, and copies it back.
;; In: C = the function, and in the other registers HL = the block and BC = its bytes
;; Out: A = the result, L = the same, B = H
.proc CallWithBlock
    PUSH HL
    PUSH BC
    LD DE,[StringBuffer]
    PUSH DE
    LDIR
    EXX
    POP DE
    PUSH DE
    CALL CallWithBuffers::Call
    EXX
    POP HL
    POP BC
    POP DE
    LDIR
    EXX
    LD A,L
    LD B,H
    RET
.endproc

;; Calls a function that reads or writes records of any size, by a file control block of 36 bytes, or of 37 for records
;; of less than 64 bytes.
;; In: DE = the block, HL = the number of records
;; Out: HL = the number that was done, A = the result
.proc RecordsBlock
    PUSH DE
    EXX
    POP HL
    PUSH HL
    LD BC,15                            ; the record's size, its high byte
    ADD HL,BC
    LD C,36
    LD A,[HL]
    OR A
    JR NZ,HaveSize
    DEC HL
    LD A,[HL]
    CP 64
    JR NC,HaveSize
    INC C
    HaveSize:
    POP HL
    CALL CallWithBlock
    EX DE,HL
    RET
.endproc

;; Calls a function that gives C as A too.
.proc ReturnC
    CALL CallWithBuffers::Call
    LD A,C
    RET
.endproc

;; Gives a disk's parameters, for <DOS_DPARM>, 32 bytes.
;; In: DE = where they go
.proc GetDiskParameters
    PUSH DE
    LD DE,[StringBuffer]
    CALL CallWithBuffers::Call
    EX DE,HL
    POP DE
    PUSH DE
    LD BC,32
    LDIR
    POP DE
    RET
.endproc

;; Looks for a file or makes one, for <DOS_FFIRST> and <DOS_FNEW>.
;; The results are the function's.
;; In: DE = the path or a <FileInfo>, HL = the name with the latter, IX = the <FileInfo> for the result
.proc FindFile
    CALL TakePathOrFile
    CALL C,TakeName
    RET NZ                              ; the path or the name is too long
    ;; Goes on with a search, for <DOS_FNEXT>.
    FindNextFile:
    PUSH IX
    POP HL
    PUSH HL
    LD DE,[FileInfoBuffer]
    PUSH BC
    LD BC,.sizeof(FileInfo)
    LDIR
    POP BC
    CALL CallWithBuffers
    POP DE
    LD HL,[FileInfoBuffer]
    LD BC,.sizeof(FileInfo)
    LDIR
    RET
.endproc

;; Calls a function for a file and a name or a path, for <DOS_RENAME> and <DOS_MOVE>.
;; In: DE = the path of the file or its <FileInfo>, HL = the other name
.proc TwoNames
    CALL TakeName                       ; its error isn't looked at
    LD HL,[SecondBuffer]
    ;; Calls a function for a path or a <FileInfo> at DE alone.
    OneName:
    EX AF,AF'
    PUSH DE
    CALL TakePathOrFile
    PUSH AF
    EX AF,AF'                           ; the function gets its A
    CALL CallWithBuffers::WithText
    EX AF,AF'
    EXX
    POP AF
    POP DE
    JR NC,Finish
    LD HL,[StringBuffer]                ; the <FileInfo> goes back
    LD BC,.sizeof(FileInfo)
    LDIR
    Finish:
    EX AF,AF'
    EXX
    RET
.endproc

;; Calls a function with a handle, and with a name or a path at HL.
.proc NameAtHl
    EX AF,AF'
    CALL TakeName
    EX AF,AF'
.endproc

;; Calls the kernel with the addresses of the buffers in IX, HL and DE.
.proc CallWithBuffers
    LD IX,[FileInfoBuffer]
    LD HL,[SecondBuffer]
    ;; Changes DE alone.
    WithText:
    LD DE,[StringBuffer]
    ;; Changes none.
    Call:
    JP CallKernel
.endproc

;; Works out the parts of a path, for <DOS_PARSE>.
;; In: DE = the text
;; Out: DE = its end, HL = its last item, B = the function's flags, C = the drive
.proc ParsePath
    PUSH DE
    CALL TakeBlock
    POP DE
.endproc

;; Gets a path, for <DOS_GETCD> and <DOS_WPATH>, or calls the function for one that is in the buffer.
;; In: DE = where the path goes
;; Out: DE = the caller's text, HL = its last item
.proc GetPath
    EX DE,HL
    PUSH HL
    LD DE,[StringBuffer]

    ; How far is the caller's text from the buffer?
    OR A
    SBC HL,DE
    PUSH HL
    PUSH DE
    CALL CallWithBuffers::Call
    EXX
    POP HL
    POP BC
    POP DE
    PUSH BC
    LD BC,64
    LDIR
    EXX
    EX [SP],HL                          ; move the addresses to the caller's text
    EX DE,HL
    ADD HL,DE
    EX [SP],HL
    ADD HL,DE
    POP DE
    RET
.endproc

;; Turns a name into 11 characters, for <DOS_PFILE>.
;; In: DE = the text, HL = where the characters go
;; Out: DE = past the name, B = the function's flags
;; Keeps: HL
.proc ParseName
    PUSH HL
    PUSH HL
    LD L,E
    LD H,D
    CALL TakeBlock
    LD DE,[StringBuffer]
    OR A
    SBC HL,DE
    EX [SP],HL
    PUSH HL
    CALL CallWithBuffers
    EXX
    POP DE
    LD BC,11
    LD HL,[SecondBuffer]
    LDIR
    EXX
    POP HL
    ADD HL,DE
    EX DE,HL
    POP HL
    RET
.endproc

;; Calls a function for a path of at most 64 bytes, for <DOS_CHDIR>.
;; In: DE = the path
.proc WithPath
    CALL TakeBlock
    JP CallWithBuffers::WithText
.endproc

;; Gives an error's text, for <DOS_EXPLAIN>.
;; In: DE = where the text goes, B = the error
.proc ExplainError
    PUSH DE
    LD DE,[ErrorTextBuffer]
    CALL CallWithBuffers::Call
    EX DE,HL
    POP DE
    PUSH DE
    PUSH BC
    LD BC,64
    LDIR
    POP BC
    POP DE
    RET
.endproc

;; Copies a path or a <FileInfo> to <StringBuffer>.
;; In: DE = its address
;; Out: F = carry and Z for a <FileInfo>, or NZ for a path that is too long, with A = the error
;; Keeps: BC, HL
.proc TakePathOrFile
    LD A,[DE]
    INC A
    JR NZ,TakePath
.endproc

;; Copies 64 bytes to <StringBuffer>.
;; In: DE = their address
;; Out: F = carry
;; Keeps: BC, HL
.proc TakeBlock
    PUSH HL
    PUSH BC
    EX DE,HL
    LD DE,[StringBuffer]
    LD BC,.sizeof(FileInfo)
    LDIR
    POP BC
    POP HL
    SCF
    RET
.endproc

;; Copies a text to <StringBuffer>: a part of <TakePathOrFile>.
.proc TakePath
    PUSH HL
    PUSH BC
    EX DE,HL
    LD DE,[StringBuffer]
    LD B,TEXT_BYTES
    CALL CopyParameterText
    POP BC
    POP HL
    RET
.endproc

;; Copies a text to <SecondBuffer>.
;; In: HL = the text
;; Out: F = Z, or NZ if it is too long, with A = the error
;; Keeps: BC, DE
.proc TakeName
    PUSH DE
    PUSH BC
    LD DE,[SecondBuffer]
    LD B,TEXT_BYTES
    CALL CopyParameterText
    POP BC
    POP DE
    RET
.endproc

;; Copies a text with the 0 at its end.
;; In: HL = the text, DE = the place, B = the most bytes
;; Out: F = Z, or NZ if it is longer, with A = the error
.proc CopyParameterText
    LD A,[HL]
    INC HL
    LD [DE],A
    INC DE
    OR A
    RET Z
    DJNZ CopyParameterText
    LD A,DOSERR_PLONG
    RET
.endproc
