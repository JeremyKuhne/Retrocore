; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEMDOS'S PROGRAMS
;;
;; What loads, starts and ends programs. Tos.Programs.asm has the later versions'. Tos.asm describes the system as a
;; whole.

;; The GEMDOS call `Ptermres`: ends the program, whose memory stays its own but for what is beyond the size given.
;; In: a7 = the stack, with the return address, the size, a long, and what the program returns, a word
.proc TerminateAndStay
    .enum Frame
        BYTES = 8
        RESULT = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    move.l [Frame::BYTES,a6],[a7]
    move.l [CurrentProgram],-[a7]
    clr.w -[a7]
    bsr.w ShrinkBlock
    addq.l #6,a7
    movea.l #Memory + MemoryPool::USED,a4
    movea.l [a4],a5
    bra TestBlock
    NextBlock:
    move.l [$C,a5],d0
    cmp.l [CurrentProgram],d0
    bne StepBlock
    move.l [a5],[a4]
    move.l a5,[a7]
    bsr FreeRecord
    bra HasNext
    StepBlock:
    movea.l a5,a4
    HasNext:
    movea.l [a4],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    move.w [Frame::RESULT,a6],[a7]
    bsr Terminate
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Pterm`: ends the program, after a call of its own routine for that, and goes back to the one that
;; started it.
;; In: a7 = the stack, with the return address and what the program returns, a word
.proc Terminate
    .enum Frame
        RESULT = 8
    .endenum
    link a6,#0

    ; The routine at <etv_term>. Its address is read with the BIOS call `Setexc`.
    movem.l d7/a5,-[a7]
    move.l #-1,[a7]
    move.w #$102,-[a7]
    move.w #5,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    move.l d0,[a7]
    jsr [CallRoutine]
    .if TOS_VERSION >= $102

    ; The clock may have been set, and the parent goes on.
    jsr [TakeClockTime]
    .endif
    movea.l [CurrentProgram],a5
    move.l [BasePage::PARENT,a5],[CurrentProgram]
    move.l a5,[a7]
    bsr ReleaseProgram
    movea.l [CurrentProgram],a0
    clr.l d0
    move.w [Frame::RESULT,a6],d0
    move.l d0,[BasePage::SAVED_D0,a0]
    jsr [ResumeProgram]
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Pterm0`: ends the program, which returns 0.
.proc TerminateWithout
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    clr.w [a7]
    bsr Terminate
    unlk a6
    rts
.endproc

;; Closes a program's files, gives up its current directories and frees its memory.
;; In: a7 = the stack, with the return address and the base page
.proc ReleaseProgram
    .enum Frame
        BASE_PAGE = 8
    .endenum
    ; D6: the index. D7: the number.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::BASE_PAGE,a6],a5

    ; Its standard handles.
    clr.w d6
    bra TestStandard
    NextStandard:
    move.b [BasePage::HANDLES,a5,d6.w],d0
    ext.w d0
    move.w d0,d7
    ble StepStandard
    move.w d7,[a7]
    jsr [CloseHandle]
    StepStandard:
    addq.w #1,d6
    TestStandard:
    cmp.w #STANDARD_HANDLES,d6
    blt NextStandard

    ; Its other handles.
    clr.w d6
    bra TestHandle
    NextHandle:
    move.w d6,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    cmpa.l [Handle::OWNER,a0],a5
    bne StepHandle
    move.w d6,[a7]
    addq.w #FIRST_HANDLE,[a7]
    jsr [CloseHandle]
    StepHandle:
    addq.w #1,d6
    TestHandle:
    cmp.w #HANDLE_COUNT,d6
    blt NextHandle

    ; Its directories.
    clr.w d6
    bra TestDirectory
    NextDirectory:
    move.b [BasePage::DIRECTORIES,a5,d6.w],d0
    ext.w d0
    move.w d0,d7
    beq StepDirectory
    movea.w d7,a0
    adda.l #DirectoryUses,a0
    subq.b #1,[a0]
    StepDirectory:
    addq.w #1,d6
    TestDirectory:
    cmp.w #DRIVE_COUNT,d6
    blt NextDirectory

    ; Its memory. A3 has the place of the link to the block.
    movea.l #Memory + MemoryPool::USED,a3
    movea.l [a3],a4
    bra TestBlock
    NextBlock:
    cmpa.l [MemoryBlock::OWNER,a4],a5
    bne StepBlock
    move.l [a4],[a3]
    move.l #Memory,[a7]
    move.l a4,-[a7]
    bsr.w FreeBlock
    addq.l #4,a7
    bra HasNext
    StepBlock:
    movea.l a4,a3
    HasNext:
    movea.l [a3],a4
    TestBlock:
    move.l a4,d0
    bne NextBlock
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; Ends a text at its first space, and keeps the character that was there. Nothing calls it.
;; In: a7 = the stack, with the return address, the text, and the address for the character
;; Out: d0 = the text's length up to there
;; Uses: a0-a1
.proc CutAtSpace
    .enum Frame
        TEXT = 8
        CHARACTER = $C
    .endenum
    link a6,#0
    movem.l d6-d7,-[a7]
    ; D7: the count.
    clr.w d7
    bra TestCharacter
    NextCharacter:
    addq.w #1,d7
    addq.l #1,[Frame::TEXT,a6]
    TestCharacter:
    movea.l [Frame::TEXT,a6],a0
    tst.b [a0]
    beq IsEnd
    movea.l [Frame::TEXT,a6],a0
    cmpi.b #' ',[a0]
    bne NextCharacter
    IsEnd:
    movea.l [Frame::CHARACTER,a6],a0
    movea.l [Frame::TEXT,a6],a1
    move.b [a1],[a0]
    movea.l [Frame::TEXT,a6],a0
    clr.b [a0]
    move.w d7,d0
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Pexec`: loads a program, runs it, or makes a base page for one, as the mode says. The program that
;; is started runs from the end of this call on, and the caller goes on when that ends.
;; Out: d0 = with modes 0 and 4 what the program returns, and with 3 and 5 the base page's address; or an error
.proc Execute
    .enum Frame
        LOCALS = -$30
        STACK2 = -$2C
        STACK = -$28
        ENVIRONMENT_BLOCK = -$24
        PROGRAM_BLOCK = -$20
        SIZE = -$1C
        ANSWER = -$18
        DEVICE = -$10
        INDEX = -$E
        TEXT = -$C
        TO = -8
        BASE_PAGE = -4
        MODE = 8
        NAME = $A
        COMMAND = $E
        ENVIRONMENT = $12
    .endenum
    link a6,#Frame::LOCALS
    tst.w [Frame::MODE,a6]
    beq IsMode
    cmpi.w #PEXEC_LOAD,[Frame::MODE,a6]
    blt IsNoMode
    cmpi.w #PEXEC_BASE_PAGE,[Frame::MODE,a6]
    ble IsMode
    IsNoMode:
    moveq #ERROR_NOT_A_CALL,d0
    bra.w Return
    IsMode:
    tst.w [Frame::MODE,a6]
    beq FindProgram
    cmpi.w #PEXEC_LOAD,[Frame::MODE,a6]
    bne HasProgram

    ; The file must be there.
    FindProgram:
    clr.l [a7]
    clr.w -[a7]
    move.l [Frame::NAME,a6],-[a7]
    jsr [FindFile]
    addq.l #6,a7
    tst.w d0
    beq HasProgram
    moveq #ERROR_NO_FILE,d0
    bra.w Return

    ; If a disk's error comes while the program is loaded, <RunGemdosCall>'s place is the way out. A fault: the memory
    ; is freed before it only for a changed disk, not for other errors.
    HasProgram:
    move.l #StartReturnPoint,[a7]
    move.l #CallReturnPoint,-[a7]
    move.w #ReturnPoint::SIZE,-[a7]
    jsr [MoveBytes]
    addq.l #6,a7
    move.l #CallReturnPoint,[a7]
    jsr [SetReturnPoint]
    move.l d0,[Frame::ANSWER,a6]
    beq Start
    cmpi.l #ERROR_DISK_CHANGED,[Frame::ANSWER,a6]
    beq IsDiskChanged
    move.l [Frame::ANSWER,a6],[a7]
    move.l #StartReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7
    IsDiskChanged:
    cmpi.w #PEXEC_RUN,[Frame::MODE,a6]
    beq PassErrorOn
    move.l #Memory,[a7]
    move.l [Frame::PROGRAM_BLOCK,a6],-[a7]
    bsr.w FreeBlock
    addq.l #4,a7
    move.l #Memory,[a7]
    move.l [Frame::ENVIRONMENT_BLOCK,a6],-[a7]
    bsr.w FreeBlock
    addq.l #4,a7
    PassErrorOn:
    move.l [Frame::ANSWER,a6],[a7]
    move.l #StartReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7
    Start:
    cmpi.w #PEXEC_RUN,[Frame::MODE,a6]
    beq.w TestLoad

    ; The environment: the caller's, unless there is another. It ends with an empty text.
    tst.l [Frame::ENVIRONMENT,a6]
    bne HasEnvironment
    movea.l [CurrentProgram],a0
    move.l [BasePage::ENVIRONMENT,a0],[Frame::ENVIRONMENT,a6]
    HasEnvironment:
    move.l [Frame::ENVIRONMENT,a6],[Frame::TEXT,a6]
    clr.w [Frame::INDEX,a6]
    NextCharacter:
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    addq.l #1,[Frame::TEXT,a6]
    tst.b d0
    bne CountCharacter
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    addq.l #1,[Frame::TEXT,a6]
    tst.b d0
    beq IsCounted
    addq.w #1,[Frame::INDEX,a6]
    CountCharacter:
    addq.w #1,[Frame::INDEX,a6]
    bra NextCharacter
    IsCounted:
    addq.w #2,[Frame::INDEX,a6]
    btst #0,[Frame::INDEX + 1,a6]
    beq IsEven
    addq.w #1,[Frame::INDEX,a6]
    IsEven:
    move.l #Memory,[a7]
    movea.w [Frame::INDEX,a6],a0
    move.l a0,-[a7]
    bsr.w TakeBlock
    addq.l #4,a7
    move.l d0,[Frame::ENVIRONMENT_BLOCK,a6]
    bne HasBlock
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    HasBlock:
    movea.l [Frame::ENVIRONMENT_BLOCK,a6],a0
    move.l [MemoryBlock::START,a0],[Frame::TEXT,a6]
    bra TestCopied
    CopyCharacter:
    movea.l [Frame::TEXT,a6],a0
    movea.l [Frame::ENVIRONMENT,a6],a1
    move.b [a1],[a0]
    addq.l #1,[Frame::ENVIRONMENT,a6]
    addq.l #1,[Frame::TEXT,a6]
    TestCopied:
    move.w [Frame::INDEX,a6],d0
    subq.w #1,[Frame::INDEX,a6]
    tst.w d0
    bne CopyCharacter

    ; The largest free block is for the program, if there is room for a base page.
    move.l #Memory,[a7]
    move.l #-1,-[a7]
    bsr.w TakeBlock
    addq.l #4,a7
    move.l d0,[Frame::SIZE,a6]
    cmp.l #SMALLEST_PROGRAM_MEMORY,d0
    bge IsEnough
    move.l #Memory,[a7]
    move.l [Frame::ENVIRONMENT_BLOCK,a6],-[a7]
    bsr.w FreeBlock
    addq.l #4,a7
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    IsEnough:
    move.l #Memory,[a7]
    move.l [Frame::SIZE,a6],-[a7]
    bsr.w TakeBlock
    addq.l #4,a7
    move.l d0,[Frame::PROGRAM_BLOCK,a6]
    movea.l [Frame::PROGRAM_BLOCK,a6],a0
    move.l [MemoryBlock::START,a0],[Frame::BASE_PAGE,a6]
    tst.w [Frame::MODE,a6]
    beq UseBasePage
    cmpi.w #PEXEC_RUN,[Frame::MODE,a6]
    bne IsCallers
    UseBasePage:
    move.l [Frame::BASE_PAGE,a6],d0
    bra HasOwner
    IsCallers:
    move.l [CurrentProgram],d0
    HasOwner:
    movea.l [Frame::ENVIRONMENT_BLOCK,a6],a1
    move.l d0,[MemoryBlock::OWNER,a1]
    movea.l [Frame::PROGRAM_BLOCK,a6],a1
    move.l d0,[MemoryBlock::OWNER,a1]
    movea.l [Frame::PROGRAM_BLOCK,a6],a0
    move.l [MemoryBlock::BYTES,a0],[Frame::SIZE,a6]
    movea.l [Frame::BASE_PAGE,a6],a0
    move.l [Frame::BASE_PAGE,a6],[a0]
    move.l [Frame::BASE_PAGE,a6],d0
    add.l [Frame::SIZE,a6],d0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l d0,[BasePage::END,a1]
    clr.w [Frame::INDEX,a6]
    move.l [Frame::BASE_PAGE,a6],d0
    addq.l #BasePage::CODE,d0
    move.l d0,[Frame::TO,a6]
    bra TestCleared
    ClearByte:
    movea.l [Frame::TO,a6],a0
    clr.b [a0]
    addq.l #1,[Frame::TO,a6]
    addq.w #1,[Frame::INDEX,a6]
    TestCleared:
    cmpi.w #BasePage::SIZE,[Frame::INDEX,a6]
    blt ClearByte
    move.l [Frame::BASE_PAGE,a6],d0
    add.l #BasePage::COMMAND_LINE,d0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l d0,[BasePage::MATCH,a1]
    movea.l [Frame::BASE_PAGE,a6],a0
    movea.l [Frame::ENVIRONMENT_BLOCK,a6],a1
    move.l [MemoryBlock::START,a1],[BasePage::ENVIRONMENT,a0]
    clr.w [Frame::INDEX,a6]
    bra TestHandle
    NextHandle:
    movea.w [Frame::INDEX,a6],a0
    movea.l [CurrentProgram],a1
    move.b [BasePage::HANDLES,a0,a1.l],d0
    ext.w d0
    move.w d0,[Frame::DEVICE,a6]
    ble IsDevice
    move.l [Frame::BASE_PAGE,a6],[a7]
    movea.w [Frame::INDEX,a6],a0
    movea.l [CurrentProgram],a1
    move.b [BasePage::HANDLES,a0,a1.l],d0
    ext.w d0
    move.w d0,-[a7]
    move.w [Frame::INDEX,a6],-[a7]
    jsr [SetStandardHandle]
    addq.l #4,a7
    bra StepHandle
    IsDevice:
    move.w [Frame::DEVICE,a6],d0
    movea.l [Frame::BASE_PAGE,a6],a1
    movea.w [Frame::INDEX,a6],a2
    adda.l a2,a1
    move.b d0,[BasePage::HANDLES,a1]
    StepHandle:
    addq.w #1,[Frame::INDEX,a6]
    TestHandle:
    cmpi.w #STANDARD_HANDLES,[Frame::INDEX,a6]
    blt NextHandle
    clr.w [Frame::INDEX,a6]
    bra TestDirectory
    NextDirectory:
    move.l [Frame::BASE_PAGE,a6],[a7]
    movea.w [Frame::INDEX,a6],a0
    movea.l [CurrentProgram],a1
    move.b [BasePage::DIRECTORIES,a0,a1.l],d0
    ext.w d0
    move.w d0,-[a7]
    move.w [Frame::INDEX,a6],-[a7]
    jsr [InheritDirectory]
    addq.l #4,a7
    addq.w #1,[Frame::INDEX,a6]
    TestDirectory:
    cmpi.w #DRIVE_COUNT,[Frame::INDEX,a6]
    blt NextDirectory
    movea.l [Frame::BASE_PAGE,a6],a0
    movea.l [CurrentProgram],a1
    move.b [BasePage::DRIVE,a1],[BasePage::DRIVE,a0]

    ; The command line.
    move.l [Frame::BASE_PAGE,a6],d0
    add.l #BasePage::COMMAND_LINE,d0
    move.l d0,[Frame::TO,a6]
    clr.w [Frame::INDEX,a6]
    bra TestByte
    NextByte:
    movea.l [Frame::TO,a6],a0
    movea.l [Frame::COMMAND,a6],a1
    move.b [a1],[a0]
    addq.l #1,[Frame::COMMAND,a6]
    addq.l #1,[Frame::TO,a6]
    addq.w #1,[Frame::INDEX,a6]
    TestByte:
    cmpi.w #COMMAND_LINE_BYTES,[Frame::INDEX,a6]
    bge CommandDone
    movea.l [Frame::COMMAND,a6],a0
    tst.b [a0]
    bne NextByte
    CommandDone:
    movea.l [Frame::TO,a6],a0
    clr.b [a0]
    addq.l #1,[Frame::TO,a6]
    move.l [Frame::BASE_PAGE,a6],[Frame::COMMAND,a6]

    ; The program.
    TestLoad:
    tst.w [Frame::MODE,a6]
    beq Load
    cmpi.w #PEXEC_LOAD,[Frame::MODE,a6]
    bne TestRun
    Load:
    move.l [Frame::COMMAND,a6],[a7]
    move.l [Frame::NAME,a6],-[a7]
    bsr.w LoadProgram
    addq.l #4,a7
    ext.l d0
    move.l d0,[Frame::ANSWER,a6]
    beq TestRun
    move.l [Frame::COMMAND,a6],[a7]
    bsr.w ReleaseProgram
    move.l [Frame::ANSWER,a6],d0
    bra.w Return

    ; The program is started: its registers are put on its stack, as <GemdosTrap> has them, and the end of this call
    ; takes them.
    TestRun:
    tst.w [Frame::MODE,a6]
    beq Run
    cmpi.w #PEXEC_RUN,[Frame::MODE,a6]
    bne.w GetBasePage
    Run:
    move.l [Frame::COMMAND,a6],[Frame::BASE_PAGE,a6]
    movea.l [Frame::BASE_PAGE,a6],a0
    move.l [CurrentProgram],[BasePage::PARENT,a0]

    ; At the stack's end, the base page is an argument, and the return address is 0.
    movea.l [Frame::BASE_PAGE,a6],a0
    move.l [BasePage::END,a0],[Frame::STACK,a6]
    subq.l #4,[Frame::STACK,a6]
    movea.l [Frame::STACK,a6],a0
    move.l [Frame::BASE_PAGE,a6],[a0]
    subq.l #4,[Frame::STACK,a6]
    movea.l [Frame::STACK,a6],a0
    move.l #0,[a0]
    clr.w [Frame::INDEX,a6]
    bra TestRegister
    NextRegister:
    subq.l #4,[Frame::STACK,a6]
    movea.l [Frame::STACK,a6],a0
    move.l #0,[a0]
    addq.w #1,[Frame::INDEX,a6]
    TestRegister:
    cmpi.w #$A,[Frame::INDEX,a6]
    blt NextRegister
    subq.l #4,[Frame::STACK,a6]
    movea.l [Frame::STACK,a6],a0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l [BasePage::CODE,a1],[a0]
    move.l [Frame::STACK,a6],[Frame::STACK2,a6]
    subq.l #2,[Frame::STACK2,a6]
    movea.l [Frame::STACK2,a6],a0
    clr.w [a0]
    move.l [Frame::STACK2,a6],[Frame::STACK,a6]
    subq.l #4,[Frame::STACK,a6]
    movea.l [Frame::STACK,a6],a0
    move.l #FirstStackEnd,[a0]
    movea.l [Frame::BASE_PAGE,a6],a0
    move.l [Frame::STACK,a6],d0
    move.l d0,[BasePage::SAVED_STACK,a0]
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l d0,[BasePage::SAVED_A6,a1]

    ; A5 starts with the address of the data, and A4 with that of the cleared memory.
    movea.l [Frame::BASE_PAGE,a6],a0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l [BasePage::DATA,a1],[BasePage::SAVED_A5,a0]
    movea.l [Frame::BASE_PAGE,a6],a0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l [BasePage::CLEARED,a1],[BasePage::SAVED_A4,a0]

    ; The program is the one that runs.
    move.l [Frame::BASE_PAGE,a6],[CurrentProgram]
    cmpi.w #PEXEC_BASE_PAGE,[Frame::MODE,a6]
    beq GetBasePage
    jsr [ResumeProgram]
    GetBasePage:
    move.l [Frame::COMMAND,a6],d0
    Return:
    unlk a6
    rts
.endproc

;; Puts a long below an address, as on a stack. Nothing calls it, and the lower address isn't given back.
;; In: a7 = the stack, with the return address, the address, and the long
;; Uses: a0
.proc PushLong
    .enum Frame
        ADDRESS = 8
        VALUE = $C
    .endenum
    link a6,#-4
    subq.l #4,[Frame::ADDRESS,a6]
    movea.l [Frame::ADDRESS,a6],a0
    move.l [Frame::VALUE,a6],[a0]
    unlk a6
    rts
.endproc

;; Loads a program's file after a base page, and changes the addresses in it to where it is.
;; Out: d0 = 0, or an error
.proc LoadProgram
    .enum Frame
        LOCALS = -$42
        CODE_BYTES = -$42
        DATA_BYTES = -$3E
        CLEARED_BYTES = -$3A
        SYMBOL_BYTES = -$36
        MEMORY_BYTES = -$32
        FREE_BYTES = -$2E
        READ_BYTES = -$2A
        FIRST_ADDRESS = -$26
        START = -$22
        ANSWER = -$1E
        CODE_AND_DATA = -$1A
        PART_START = -$16
        CODE = -$12
        PART = -$E
        HAS_NO_LIST = -$A
        MAGIC = -8
        HANDLE = -6
        END = -4
        NAME = 8
        BASE_PAGE = $C
    .endenum
    ; D5: the part's index, and then the bytes left of a piece of the list. D6: the address. D7: the step.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a5,-[a7]
    move.l [Frame::NAME,a6],[a7]
    jsr [Open]
    ext.l d0
    move.l d0,[Frame::ANSWER,a6]
    move.w d0,[Frame::HANDLE,a6]
    bge IsOpen
    move.l [Frame::ANSWER,a6],d0
    bra.w Return
    IsOpen:
    move.l a6,[a7]
    subq.l #-Frame::MAGIC,[a7]
    move.l #2,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    cmpi.w #PROGRAM_MAGIC,[Frame::MAGIC,a6]
    beq IsProgram
    moveq #ERROR_BAD_PROGRAM,d0
    bra.w Return

    ; The header: the sizes of the code, the data, the memory to clear and the symbols, a long that isn't used, the
    ; program's flags, and whether there is no list of addresses.
    IsProgram:
    move.l a6,[a7]
    addi.l #Frame::CODE_BYTES,[a7]
    move.l #$10,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::ANSWER,[a7]
    move.l #4,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::ANSWER,[a7]
    move.l #4,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::HAS_NO_LIST,[a7]
    move.l #2,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    move.l [Frame::DATA_BYTES,a6],d0
    add.l [Frame::CODE_BYTES,a6],d0
    move.l d0,[Frame::CODE_AND_DATA,a6]
    move.l [Frame::BASE_PAGE,a6],d0
    addq.l #BasePage::CODE,d0
    move.l d0,[Frame::PART,a6]
    movea.l [Frame::BASE_PAGE,a6],a0
    move.l [BasePage::END,a0],d0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l [a1],d1
    sub.l d1,d0
    add.l #-BasePage::SIZE,d0
    move.l d0,[Frame::MEMORY_BYTES,a6]
    addi.l #BasePage::SIZE,[Frame::BASE_PAGE,a6]
    move.l [Frame::BASE_PAGE,a6],d0
    move.l d0,[Frame::PART_START,a6]
    move.l d0,[Frame::CODE,a6]
    move.l [Frame::CODE,a6],[Frame::START,a6]
    move.l [Frame::CODE,a6],d0
    add.l [Frame::CODE_AND_DATA,a6],d0
    move.l d0,[Frame::END,a6]
    move.l [Frame::MEMORY_BYTES,a6],d0
    sub.l [Frame::CODE_AND_DATA,a6],d0
    move.l d0,[Frame::FREE_BYTES,a6]
    move.l [Frame::CLEARED_BYTES,a6],d0
    cmp.l [Frame::FREE_BYTES,a6],d0
    ble HasRoom
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return

    ; The addresses and sizes of the three parts, in the base page.
    HasRoom:
    clr.l d5
    bra TestPart
    NextPart:
    movea.l [Frame::PART,a6],a0
    move.l [Frame::PART_START,a6],[a0]
    addq.l #4,[Frame::PART,a6]
    movea.l [Frame::PART,a6],a0
    movea.l a6,a1
    movea.l d5,a2
    adda.l a2,a2
    adda.l a2,a2
    adda.l a2,a1
    move.l [Frame::CODE_BYTES,a1],[a0]
    addq.l #4,[Frame::PART,a6]
    movea.l a6,a0
    movea.l d5,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    move.l [Frame::CODE_BYTES,a0],d0
    add.l d0,[Frame::PART_START,a6]
    addq.l #1,d5
    TestPart:
    cmp.l #3,d5
    blt NextPart
    move.l [Frame::CODE,a6],[a7]
    move.l [Frame::CODE_AND_DATA,a6],-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    tst.w [Frame::HAS_NO_LIST,a6]
    beq DoSeek
    moveq #0,d0
    bra.w Return

    ; The list of addresses comes after the symbols. It starts with the place of the first one, a long.
    DoSeek:
    clr.w [a7]
    move.w [Frame::HANDLE,a6],-[a7]
    move.l [Frame::SYMBOL_BYTES,a6],d0
    add.l [Frame::CODE_AND_DATA,a6],d0
    move.l d0,-[a7]
    addi.l #PROGRAM_HEADER_BYTES,[a7]
    jsr [Seek]
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::FIRST_ADDRESS,[a7]
    move.l #4,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    tst.l [Frame::FIRST_ADDRESS,a6]
    beq.w Clear
    move.l [Frame::START,a6],d6
    add.l [Frame::FIRST_ADDRESS,a6],d6
    cmp.l [Frame::START,a6],d6
    blt IsBad
    cmp.l [Frame::END,a6],d6
    bcs IsInside
    IsBad:
    moveq #ERROR_BAD_PROGRAM,d0
    bra.w Return
    IsInside:
    move.l [Frame::START,a6],d0
    movea.l d6,a1
    add.l d0,[a1]

    ; The rest of the list is read piece by piece to the free memory: a byte for each step to the next address, and a 0
    ; at its end.
    NextPiece:
    cmp.l [Frame::START,a6],d6
    blt IsBad2
    cmp.l [Frame::END,a6],d6
    bcs IsInside2
    IsBad2:
    moveq #ERROR_BAD_PROGRAM,d0
    bra.w Return
    IsInside2:
    move.l [Frame::END,a6],[a7]
    move.l [Frame::FREE_BYTES,a6],-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    ext.l d0
    move.l d0,[Frame::READ_BYTES,a6]
    move.l [Frame::READ_BYTES,a6],d5
    movea.l [Frame::END,a6],a5
    bra TestStep
    NextStep:
    move.b [a5]+,d7
    ext.w d7
    beq Clear
    and.w #$FF,d7
    cmp.w #NEXT_RELOCATION_FAR,d7
    bne ChangeAddress
    add.l #RELOCATION_STEP,d6
    bra CountStep
    ChangeAddress:
    move.w d7,d0
    ext.l d0
    add.l d0,d6
    move.l [Frame::START,a6],d0
    movea.l d6,a1
    add.l d0,[a1]
    CountStep:
    subq.l #1,d5
    TestStep:
    tst.l d5
    bne NextStep
    move.l [Frame::READ_BYTES,a6],d0
    cmp.l [Frame::FREE_BYTES,a6],d0
    beq NextPiece

    ; Clears all the memory after the code and the data.
    Clear:
    .if TOS_VERSION < $102
    move.l [Frame::END,a6],d6
    moveq #3,d5
    bra TestCleared
    ClearLong:
    movea.l d6,a0
    move.l #0,[a0]
    addq.l #4,d5
    addq.l #4,d6
    TestCleared:
    cmp.l [Frame::FREE_BYTES,a6],d5
    blt ClearLong
    .else
    move.l [Frame::END,a6],d0
    add.l [Frame::FREE_BYTES,a6],d0
    move.l d0,[a7]
    move.l [Frame::END,a6],-[a7]
    jsr [ClearMemory]
    addq.l #4,a7
    .endif
    move.w [Frame::HANDLE,a6],[a7]
    jsr [CloseHandle]
    moveq #0,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a5
    unlk a6
    rts
.endproc
