; retrocore: style=strict
;; TOS: GEMDOS'S PROGRAMS
;;
;; The calls that start and end programs. A program's memory starts with its <BasePage>. Tos.asm describes the system as
;; a whole.

;; The GEMDOS call `Ptermres`: ends the program, whose memory stays its own but for what is beyond the size given.
;; In: a7 = the stack, with the return address, the size, a long, and what the program returns, a word
.proc TerminateAndStay
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        BYTES = 8
        RESULT = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::BYTES,a6],[a7]
    move.l [CurrentProgram],-[a7]
    clr.w -[a7]
    jsr [ShrinkBlock]
    addq.l #6,a7
    move.l [CurrentProgram],[a7]
    jsr [KeepBlocks]
    move.w [Frame::RESULT,a6],[a7]
    bsr Terminate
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
    move.l #ASK_TERMINATE_VECTOR,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    move.l d0,[a7]
    jsr [CallRoutine]

    ; The clock may have been set, and the parent goes on.
    jsr [TakeClockTime]
    movea.l [CurrentProgram],a5
    move.l [BasePage::PARENT,a5],[CurrentProgram]
    move.l a5,[a7]
    bsr ReleaseProgram
    movea.l [CurrentProgram],a0
    clr.l d0
    move.w [Frame::RESULT,a6],d0
    move.l d0,[BasePage::SAVED_D0,a0]
    .if TOS_VERSION >= $106
    jsr [ResumeWithSavedD0]
    .else
    jsr [ResumeProgram]
    .endif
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
    .if TOS_VERSION >= $200
    movem.l d5-d7,-[a7]
    .else
    movem.l d5-d7/a4-a5,-[a7]
    .endif

    ; Its standard handles.
    clr.w d6
    bra TestStandard
    NextStandard:
    movea.l [Frame::BASE_PAGE,a6],a0
    move.b [BasePage::HANDLES,a0,d6.w],d0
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
    movea.l d0,a0
    movea.l #Handles,a1
    move.l [4,a0,a1.l],d0
    cmp.l [Frame::BASE_PAGE,a6],d0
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
    movea.l [Frame::BASE_PAGE,a6],a0
    move.b [BasePage::DIRECTORIES,a0,d6.w],d0
    ext.w d0
    move.w d0,d7
    beq StepDirectory
    movea.l #DirectoryUses,a0
    tst.b [0,a0,d7.w]
    beq StepDirectory
    movea.w d7,a0
    adda.l #DirectoryUses,a0
    subq.b #1,[a0]
    StepDirectory:
    addq.w #1,d6
    TestDirectory:
    cmp.w #DRIVE_COUNT,d6
    blt NextDirectory

    ; Its memory.
    .if TOS_VERSION >= $200
    move.l [Frame::BASE_PAGE,a6],[a7]
    jsr [FreeProgramBlocks]
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    .else
    movea.l #Memory + MemoryPool::USED,a4
    movea.l [a4],a5
    bra TestBlock
    NextBlock:
    move.l [MemoryBlock::OWNER,a5],d0
    cmp.l [Frame::BASE_PAGE,a6],d0
    bne StepBlock
    move.l [a5],[a4]
    move.l #Memory,[a7]
    move.l a5,-[a7]
    jsr [FreeBlock]
    addq.l #4,a7
    bra ReadBlock
    StepBlock:
    movea.l a5,a4
    ReadBlock:
    movea.l [a4],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    .endif
    unlk a6
    rts
.endproc

;; The GEMDOS call `Pexec`: loads a program, runs it, or makes a base page for one, as the mode says. The program that
;; is started runs from the end of this call on, and the caller goes on when that ends.
;; Out: d0 = with modes 0, 4 and 6 what the program returns, and with 3 and 5 the base page's address; or an error
.proc Execute
    .enum Frame
        .if TOS_VERSION >= $200
        LOCALS = -$5E
        NEEDED = -$5A
        LARGEST = -$56
        FAST_LARGEST = -$52
        MEMORY_KIND = -$4E
        HEADER = -$4C
        CODE_BYTES = HEADER + ProgramHeader::CODE_BYTES
        DATA_BYTES = HEADER + ProgramHeader::DATA_BYTES
        CLEARED_BYTES = HEADER + ProgramHeader::CLEARED_BYTES
        FLAGS = HEADER + ProgramHeader::FLAGS
        FILE = -$30
        FILE_ANSWER = -$2E
        STACK2 = -$26
        STACK = -$22
        SIZE = -$1E
        ANSWER = -$1A
        ODD_BYTE = -$16
        INDEX = -$14
        DEVICE = -$12
        ENVIRONMENT_KIND = -$12
        ENVIRONMENT_BLOCK = -$10
        .else
        .if TOS_VERSION >= $162
        LOCALS = -$64
        UNUSED = -$64
        POOL = -$54
        HEADER = -$50
        FLAGS = HEADER + ProgramHeader::FLAGS
        FILE = -$34
        FILE_ANSWER = -$32
        .else
        LOCALS = -$2E
        UNUSED = -$2E
        .endif
        STACK2 = -$2A
        STACK = -$26
        ENVIRONMENT_BLOCK = -$22
        PROGRAM_BLOCK = -$1E
        SIZE = -$1A
        ANSWER = -$16
        ODD_BYTE = -$12
        INDEX = -$10
        DEVICE = -$E
        .endif
        TEXT = -$C
        TO = -8
        .if TOS_VERSION >= $200
        PROGRAM_BLOCK = -4
        .endif
        BASE_PAGE = -4
        MODE = 8
        NAME = $A
        COMMAND = $E
        ENVIRONMENT = $12
    .endenum
    link a6,#Frame::LOCALS

    ; An error on the way is meant to free what there is of the program. Two faults: a disk's error, or too little
    ; memory, frees the blocks but leaves them in the list of the used ones as well, as <ShrinkBlock> does, until TOS
    ; 2.05 has <Free> do it; and with mode 3, what a file that can't be loaded has got stays with the caller, as
    ; <ReleaseProgram> frees only what the new program owns. From TOS 1.62 on, a file that isn't a program is refused
    ; before anything is taken for it.
    clr.w d0
    ext.l d0
    move.l d0,[Frame::ENVIRONMENT_BLOCK,a6]
    move.l d0,[Frame::PROGRAM_BLOCK,a6]
    .if TOS_VERSION >= $162
    clr.w [Frame::FILE,a6]
    .endif
    tst.w [Frame::MODE,a6]
    beq IsMode
    cmpi.w #PEXEC_LOAD,[Frame::MODE,a6]
    blt IsNoMode
    .if TOS_VERSION >= $200
    cmpi.w #PEXEC_BASE_PAGE_FLAGS,[Frame::MODE,a6]
    .else
    cmpi.w #PEXEC_RUN_AND_FREE,[Frame::MODE,a6]
    .endif
    ble IsMode
    IsNoMode:
    moveq #ERROR_NOT_A_CALL,d0
    bra.w Return
    IsMode:
    .if TOS_VERSION < $162
    tst.w [Frame::MODE,a6]
    beq FindProgram
    cmpi.w #PEXEC_LOAD,[Frame::MODE,a6]
    bne HasProgram

    ; The file must be there.
    FindProgram:
    clr.l [a7]
    move.w #FILE_ATTRIBUTES,-[a7]
    move.l [Frame::NAME,a6],-[a7]
    jsr [FindFile]
    addq.l #6,a7
    tst.l d0
    beq HasProgram
    moveq #ERROR_NO_FILE,d0
    bra.w Return
    .endif

    ; If a disk's error comes while the program is loaded, <RunGemdosCall>'s place is the way out, after the memory is
    ; freed.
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
    .if TOS_VERSION >= $162
    tst.w [Frame::FILE,a6]
    beq HasNoFile
    move.w [Frame::FILE,a6],[a7]
    jsr [CloseHandle]
    HasNoFile:
    .endif
    tst.l [Frame::PROGRAM_BLOCK,a6]
    beq HasNoProgram
    .if TOS_VERSION >= $200
    move.l [Frame::PROGRAM_BLOCK,a6],[a7]
    jsr [Free]
    .else
    .if TOS_VERSION >= $162
    move.l [Frame::POOL,a6],[a7]
    .else
    move.l #Memory,[a7]
    .endif
    move.l [Frame::PROGRAM_BLOCK,a6],-[a7]
    jsr [FreeBlock]
    addq.l #4,a7
    .endif
    HasNoProgram:
    tst.l [Frame::ENVIRONMENT_BLOCK,a6]
    beq HasNoEnvironment
    .if TOS_VERSION >= $200
    move.l [Frame::ENVIRONMENT_BLOCK,a6],[a7]
    jsr [Free]
    .else
    move.l #Memory,[a7]
    move.l [Frame::ENVIRONMENT_BLOCK,a6],-[a7]
    jsr [FreeBlock]
    addq.l #4,a7
    .endif
    HasNoEnvironment:
    move.l [Frame::ANSWER,a6],[a7]
    move.l #StartReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7
    Start:
    .if TOS_VERSION >= $162
    ; The file is opened first, and its header read.
    tst.w [Frame::MODE,a6]
    beq OpenProgram
    cmpi.w #PEXEC_LOAD,[Frame::MODE,a6]
    bne HasNoHeader
    OpenProgram:
    clr.w [a7]
    move.l [Frame::NAME,a6],-[a7]
    jsr [Open]
    addq.l #4,a7
    move.l d0,[Frame::FILE_ANSWER,a6]
    move.w d0,[Frame::FILE,a6]
    bge IsOpen
    move.l [Frame::FILE_ANSWER,a6],d0
    bra.w Return
    IsOpen:
    pea [Frame::HEADER,a6]
    move.l #ProgramHeader::SIZE,-[a7]
    move.w [Frame::FILE,a6],-[a7]
    jsr [Read]
    adda.w #$A,a7
    move.l d0,[Frame::FILE_ANSWER,a6]
    cmpi.l #ProgramHeader::SIZE,[Frame::FILE_ANSWER,a6]
    bne IsBad
    cmpi.w #PROGRAM_MAGIC,[Frame::HEADER,a6]
    beq IsProgram
    IsBad:
    move.w [Frame::FILE,a6],[a7]
    jsr [CloseHandle]
    tst.l [Frame::FILE_ANSWER,a6]
    bge IsNoProgram
    move.l [Frame::FILE_ANSWER,a6],d0
    bra.w Return
    bra IsProgram
    IsNoProgram:
    moveq #ERROR_BAD_PROGRAM,d0
    bra.w Return
    IsProgram:
    bra HasHeader
    HasNoHeader:
    .if TOS_VERSION >= $200
    ; With mode 7, the program's name is its flags.
    cmpi.w #PEXEC_BASE_PAGE_FLAGS,[Frame::MODE,a6]
    bne HasNoFlags
    move.l [Frame::NAME,a6],[Frame::FLAGS,a6]
    bra HasFlags
    HasNoFlags:
    clr.l [Frame::FLAGS,a6]
    HasFlags:
    clr.l d0
    move.l d0,[Frame::CLEARED_BYTES,a6]
    move.l d0,[Frame::DATA_BYTES,a6]
    move.l d0,[Frame::CODE_BYTES,a6]
    .else
    clr.l [Frame::FLAGS,a6]
    .endif
    HasHeader:
    .endif
    cmpi.w #PEXEC_RUN,[Frame::MODE,a6]
    beq.w TestLoad
    cmpi.w #PEXEC_RUN_AND_FREE,[Frame::MODE,a6]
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
    clr.w [Frame::ODD_BYTE,a6]
    move.w [Frame::INDEX,a6],d0
    add.w [Frame::ODD_BYTE,a6],d0
    and.w #1,d0
    beq IsEven
    addq.w #1,[Frame::ODD_BYTE,a6]
    IsEven:
    .if TOS_VERSION >= $200

    ; A program for the TT's fast memory has its environment there too, if there is some.
    btst #LOADS_IN_FAST_BIT,[Frame::FLAGS + 3,a6]
    beq IsForScreen
    move.w #MEMORY_FAST_FIRST,[Frame::ENVIRONMENT_KIND,a6]
    bra HasEnvironmentKind
    IsForScreen:
    clr.w [Frame::ENVIRONMENT_KIND,a6]
    HasEnvironmentKind:
    move.w [Frame::ENVIRONMENT_KIND,a6],[a7]
    .else
    move.l #Memory,[a7]
    .endif
    move.w [Frame::INDEX,a6],d0
    add.w [Frame::ODD_BYTE,a6],d0
    addq.w #2,d0
    ext.l d0
    move.l d0,-[a7]
    .if TOS_VERSION >= $200
    jsr [AllocateKind]
    addq.l #4,a7
    move.l d0,[Frame::ENVIRONMENT_BLOCK,a6]
    move.l d0,[Frame::TEXT,a6]
    .else
    jsr [TakeBlock]
    addq.l #4,a7
    move.l d0,[Frame::ENVIRONMENT_BLOCK,a6]
    .endif
    bne HasBlock
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    HasBlock:
    .if TOS_VERSION < $200
    movea.l [Frame::ENVIRONMENT_BLOCK,a6],a0
    move.l [MemoryBlock::START,a0],[Frame::TEXT,a6]
    .endif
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

    .if TOS_VERSION >= $200
    ; The largest free block is for the program. One for the fast memory has it there, if the largest block there is
    ; larger than the largest of the other memory, or has what the program needs: its parts, and as many times 128
    ; Kbytes as the flags' highest four bits say, and one more.
    btst #LOADS_IN_FAST_BIT,[Frame::FLAGS + 3,a6]
    beq.w AskLargest
    move.l [Frame::FLAGS,a6],d0
    and.l #$F0000000,d0
    moveq #28,d1
    asr.l d1,d0
    and.l #$F,d0
    move.l d0,[Frame::NEEDED,a6]
    move.l [Frame::NEEDED,a6],d0
    addq.l #1,d0
    moveq #17,d1
    asl.l d1,d0
    move.l d0,[Frame::NEEDED,a6]
    move.l [Frame::CODE_BYTES,a6],d0
    add.l [Frame::DATA_BYTES,a6],d0
    add.l [Frame::CLEARED_BYTES,a6],d0
    add.l d0,[Frame::NEEDED,a6]
    move.w #MEMORY_FAST,[a7]
    move.l #-1,-[a7]
    jsr [AllocateKind]
    addq.l #4,a7
    move.l d0,[Frame::FAST_LARGEST,a6]
    clr.w [a7]
    move.l #-1,-[a7]
    jsr [AllocateKind]
    addq.l #4,a7
    move.l d0,[Frame::LARGEST,a6]
    move.l [Frame::FAST_LARGEST,a6],d0
    cmp.l [Frame::LARGEST,a6],d0
    bgt TakeFast
    move.l [Frame::FAST_LARGEST,a6],d0
    cmp.l [Frame::NEEDED,a6],d0
    ble TakeOther
    TakeFast:
    move.l [Frame::FAST_LARGEST,a6],[Frame::SIZE,a6]
    move.w #MEMORY_FAST,[Frame::MEMORY_KIND,a6]
    bra IsChosen
    TakeOther:
    move.l [Frame::LARGEST,a6],[Frame::SIZE,a6]
    clr.w [Frame::MEMORY_KIND,a6]
    IsChosen:
    bra TestSize
    AskLargest:
    clr.w [Frame::MEMORY_KIND,a6]
    clr.w [a7]
    move.l #-1,-[a7]
    jsr [AllocateKind]
    addq.l #4,a7
    move.l d0,[Frame::SIZE,a6]

    ; There must be room for the program's parts, its base page and a stack.
    TestSize:
    move.l [Frame::CODE_BYTES,a6],d0
    add.l [Frame::DATA_BYTES,a6],d0
    add.l [Frame::CLEARED_BYTES,a6],d0
    add.l #BasePage::SIZE + SMALLEST_STACK,d0
    cmp.l [Frame::SIZE,a6],d0
    ble IsEnough
    move.l [Frame::ENVIRONMENT_BLOCK,a6],[a7]
    jsr [Free]
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    IsEnough:
    move.w [Frame::MEMORY_KIND,a6],[a7]
    move.l [Frame::SIZE,a6],-[a7]
    jsr [AllocateKind]
    addq.l #4,a7
    move.l d0,[Frame::BASE_PAGE,a6]

    ; With mode 0 the program has its own memory, and else the caller has it.
    tst.w [Frame::MODE,a6]
    bne IsCallers
    move.l [Frame::BASE_PAGE,a6],[a7]
    move.l [Frame::ENVIRONMENT_BLOCK,a6],-[a7]
    jsr [SetOwner]
    addq.l #4,a7
    move.l [Frame::BASE_PAGE,a6],[a7]
    move.l [Frame::PROGRAM_BLOCK,a6],-[a7]
    jsr [SetOwner]
    addq.l #4,a7
    IsCallers:
    .else
    ; The largest free block is for the program, if there is room for a base page.
    .if TOS_VERSION >= $162
    move.l #Memory,[Frame::POOL,a6]
    move.l [Frame::POOL,a6],[a7]
    .else
    move.l #Memory,[a7]
    .endif
    move.l #-1,-[a7]
    jsr [TakeBlock]
    addq.l #4,a7
    move.l d0,[Frame::SIZE,a6]
    .if TOS_VERSION >= $162
    cmpi.l #SMALLEST_PROGRAM_MEMORY,[Frame::SIZE,a6]
    .else
    cmp.l #SMALLEST_PROGRAM_MEMORY,d0
    .endif
    bge IsEnough
    move.l #Memory,[a7]
    move.l [Frame::ENVIRONMENT_BLOCK,a6],-[a7]
    jsr [FreeBlock]
    addq.l #4,a7
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    IsEnough:
    .if TOS_VERSION >= $162
    move.l [Frame::POOL,a6],[a7]
    .else
    move.l #Memory,[a7]
    .endif
    move.l [Frame::SIZE,a6],-[a7]
    jsr [TakeBlock]
    addq.l #4,a7
    move.l d0,[Frame::PROGRAM_BLOCK,a6]

    ; With mode 0 the program has its own memory, and else the caller has it.
    movea.l [Frame::PROGRAM_BLOCK,a6],a0
    move.l [MemoryBlock::START,a0],[Frame::BASE_PAGE,a6]
    tst.w [Frame::MODE,a6]
    bne IsCallers
    move.l [Frame::BASE_PAGE,a6],d0
    bra HasOwner
    IsCallers:
    move.l [CurrentProgram],d0
    HasOwner:
    movea.l [Frame::ENVIRONMENT_BLOCK,a6],a1
    move.l d0,[MemoryBlock::OWNER,a1]
    movea.l [Frame::PROGRAM_BLOCK,a6],a1
    move.l d0,[MemoryBlock::OWNER,a1]
    .endif

    ; The base page.
    .if TOS_VERSION < $200
    movea.l [Frame::PROGRAM_BLOCK,a6],a0
    move.l [MemoryBlock::BYTES,a0],[Frame::SIZE,a6]
    .endif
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
    .if TOS_VERSION >= $162
    movea.l [Frame::BASE_PAGE,a6],a0
    move.l [Frame::FLAGS,a6],[BasePage::FLAGS,a0]
    .endif
    movea.l [Frame::BASE_PAGE,a6],a0
    .if TOS_VERSION >= $200
    move.l [Frame::ENVIRONMENT_BLOCK,a6],[BasePage::ENVIRONMENT,a0]
    .else
    movea.l [Frame::ENVIRONMENT_BLOCK,a6],a1
    move.l [MemoryBlock::START,a1],[BasePage::ENVIRONMENT,a0]
    .endif

    ; The standard handles are the caller's.
    clr.w [Frame::INDEX,a6]
    bra TestHandle
    NextHandle:
    movea.w [Frame::INDEX,a6],a0
    movea.l [CurrentProgram],a1
    move.b [$30,a0,a1.l],d0
    ext.w d0
    move.w d0,[Frame::DEVICE,a6]
    ble IsDevice
    move.l [Frame::BASE_PAGE,a6],[a7]
    movea.w [Frame::INDEX,a6],a0
    movea.l [CurrentProgram],a1
    move.b [$30,a0,a1.l],d0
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

    ; So are its current directories and its drive.
    clr.w [Frame::INDEX,a6]
    bra TestDirectory
    NextDirectory:
    move.l [Frame::BASE_PAGE,a6],[a7]
    movea.w [Frame::INDEX,a6],a0
    movea.l [CurrentProgram],a1
    move.b [$40,a0,a1.l],d0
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
    .if TOS_VERSION = $162
    movea.l [Frame::BASE_PAGE,a6],a0
    movea.l [CurrentProgram],a1
    move.b [BasePage::BEFORE_DRIVE,a1],[BasePage::BEFORE_DRIVE,a0]
    .endif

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
    .if TOS_VERSION >= $162
    move.w [Frame::FILE,a6],-[a7]
    pea [Frame::HEADER,a6]
    bsr.w LoadProgram
    addq.l #6,a7
    .else
    move.l [Frame::NAME,a6],-[a7]
    bsr.w LoadProgram
    addq.l #4,a7
    .endif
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
    beq Run
    cmpi.w #PEXEC_RUN_AND_FREE,[Frame::MODE,a6]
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

    ; The registers D1 to D7 and A0 to A2 are 0.
    clr.w [Frame::INDEX,a6]
    bra TestRegister
    NextRegister:
    subq.l #4,[Frame::STACK,a6]
    movea.l [Frame::STACK,a6],a0
    move.l #0,[a0]
    addq.w #1,[Frame::INDEX,a6]
    TestRegister:
    cmpi.w #STACKED_REGISTERS,[Frame::INDEX,a6]
    blt NextRegister

    ; The program's start, and a status register for user mode.
    subq.l #4,[Frame::STACK,a6]
    movea.l [Frame::STACK,a6],a0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l [BasePage::CODE,a1],[a0]
    move.l [Frame::STACK,a6],[Frame::STACK2,a6]
    subq.l #2,[Frame::STACK2,a6]
    movea.l [Frame::STACK2,a6],a0
    clr.w [a0]

    ; Then the supervisor's stack.
    move.l [Frame::STACK2,a6],[Frame::STACK,a6]
    subq.l #4,[Frame::STACK,a6]
    movea.l [Frame::STACK,a6],a0
    move.l #FirstStackEnd,[a0]
    movea.l [Frame::BASE_PAGE,a6],a0
    move.l [Frame::STACK,a6],d0
    move.l d0,[BasePage::SAVED_STACK,a0]
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l d0,[BasePage::SAVED_A6,a1]

    ; The registers from A3 on.
    movea.l [Frame::BASE_PAGE,a6],a0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l [BasePage::DATA,a1],[BasePage::SAVED_A5,a0]
    movea.l [Frame::BASE_PAGE,a6],a0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l [BasePage::CLEARED,a1],[BasePage::SAVED_A4,a0]

    ; The program is the one that runs.
    move.l [Frame::BASE_PAGE,a6],[CurrentProgram]
    cmpi.w #PEXEC_RUN_AND_FREE,[Frame::MODE,a6]
    bne Go
    move.l [CurrentProgram],[a7]
    move.l [CurrentProgram],-[a7]
    jsr [SetOwner]
    addq.l #4,a7
    move.l [CurrentProgram],[a7]
    movea.l [CurrentProgram],a0
    move.l [BasePage::ENVIRONMENT,a0],-[a7]
    jsr [SetOwner]
    addq.l #4,a7
    Go:
    .if TOS_VERSION >= $106
    jsr [ResumeWithSavedD0]
    .else
    jsr [ResumeProgram]
    .endif
    GetBasePage:
    move.l [Frame::COMMAND,a6],d0
    Return:
    unlk a6
    rts
.endproc

.if TOS_VERSION >= $162
;; Loads the rest of a program's file after a base page, changes the addresses in it to where it is, and closes the
;; file.
;; Out: d0 = 0, or an error
.proc LoadProgram
    .enum Frame
        LOCALS = -$28
        MEMORY_BYTES = -$28
        FREE_BYTES = -$24
        READ_BYTES = -$20
        FIRST_ADDRESS = -$1C
        START = -$18
        UNUSED = -$14
        CODE_AND_DATA = -$10
        PART_START = -$C
        CODE = -8
        PART = -4
        HEADER = 8
        FILE = $C
        BASE_PAGE = $E
    .endenum
    ; D5: the bytes left of a piece of the list. D6: the address. D7: the step.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::BASE_PAGE,a6],a5

    ; The code comes after the base page.
    movea.l [Frame::HEADER,a6],a0
    move.l [ProgramHeader::CODE_BYTES,a0],d0
    movea.l [Frame::HEADER,a6],a1
    move.l [ProgramHeader::DATA_BYTES,a1],d1
    add.l d1,d0
    move.l d0,[Frame::CODE_AND_DATA,a6]
    lea [BasePage::CODE,a5],a0
    move.l a0,[Frame::PART,a6]
    move.l [BasePage::END,a5],d0
    sub.l [a5],d0
    add.l #-BasePage::SIZE,d0
    move.l d0,[Frame::MEMORY_BYTES,a6]
    adda.l #BasePage::SIZE,a5
    move.l a5,d0
    move.l d0,[Frame::PART_START,a6]
    move.l d0,[Frame::CODE,a6]
    move.l [Frame::CODE,a6],[Frame::START,a6]
    movea.l [Frame::CODE,a6],a3
    adda.l [Frame::CODE_AND_DATA,a6],a3
    move.l [Frame::MEMORY_BYTES,a6],d0
    sub.l [Frame::CODE_AND_DATA,a6],d0
    move.l d0,[Frame::FREE_BYTES,a6]
    movea.l [Frame::HEADER,a6],a0
    move.l [ProgramHeader::CLEARED_BYTES,a0],d0
    cmp.l [Frame::FREE_BYTES,a6],d0
    ble HasRoom
    move.w [Frame::FILE,a6],[a7]
    jsr [CloseHandle]
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return

    ; The addresses and sizes of the three parts, in the base page.
    HasRoom:
    movea.l [Frame::PART,a6],a0
    move.l [Frame::PART_START,a6],[a0]
    addq.l #4,[Frame::PART,a6]
    movea.l [Frame::PART,a6],a0
    movea.l [Frame::HEADER,a6],a1
    move.l [ProgramHeader::CODE_BYTES,a1],[a0]
    addq.l #4,[Frame::PART,a6]
    movea.l [Frame::HEADER,a6],a0
    move.l [ProgramHeader::CODE_BYTES,a0],d0
    add.l d0,[Frame::PART_START,a6]
    movea.l [Frame::PART,a6],a0
    move.l [Frame::PART_START,a6],[a0]
    addq.l #4,[Frame::PART,a6]
    movea.l [Frame::PART,a6],a0
    movea.l [Frame::HEADER,a6],a1
    move.l [ProgramHeader::DATA_BYTES,a1],[a0]
    addq.l #4,[Frame::PART,a6]
    movea.l [Frame::HEADER,a6],a0
    move.l [ProgramHeader::DATA_BYTES,a0],d0
    add.l d0,[Frame::PART_START,a6]
    movea.l [Frame::PART,a6],a0
    move.l [Frame::PART_START,a6],[a0]
    addq.l #4,[Frame::PART,a6]
    movea.l [Frame::PART,a6],a0
    movea.l [Frame::HEADER,a6],a1
    move.l [ProgramHeader::CLEARED_BYTES,a1],[a0]
    addq.l #4,[Frame::PART,a6]
    movea.l [Frame::HEADER,a6],a0
    move.l [ProgramHeader::CLEARED_BYTES,a0],d0
    add.l d0,[Frame::PART_START,a6]

    ; The code and the data.
    move.l [Frame::CODE,a6],[a7]
    move.l [Frame::CODE_AND_DATA,a6],-[a7]
    move.w [Frame::FILE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    movea.l [Frame::HEADER,a6],a0
    tst.w [ProgramHeader::HAS_NO_LIST,a0]
    bne.w Clear

    ; The list of addresses comes after the symbols. It starts with the place of the first one, a long.
    clr.w [a7]
    move.w [Frame::FILE,a6],-[a7]
    movea.l [Frame::HEADER,a6],a0
    move.l [ProgramHeader::SYMBOL_BYTES,a0],d0
    add.l [Frame::CODE_AND_DATA,a6],d0
    move.l d0,-[a7]
    addi.l #ProgramHeader::SIZE,[a7]
    jsr [Seek]
    addq.l #6,a7
    pea [Frame::FIRST_ADDRESS,a6]
    move.l #4,-[a7]
    move.w [Frame::FILE,a6],-[a7]
    jsr [Read]
    adda.w #$A,a7
    tst.l [Frame::FIRST_ADDRESS,a6]
    beq.w Clear
    move.l [Frame::START,a6],d6
    add.l [Frame::FIRST_ADDRESS,a6],d6
    cmp.l [Frame::START,a6],d6
    blt IsBad
    cmp.l a3,d6
    bcs IsInside
    IsBad:
    move.w [Frame::FILE,a6],[a7]
    jsr [CloseHandle]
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
    cmp.l a3,d6
    bcs IsInside2
    IsBad2:
    move.w [Frame::FILE,a6],[a7]
    jsr [CloseHandle]
    moveq #ERROR_BAD_PROGRAM,d0
    bra.w Return
    IsInside2:
    move.l a3,[a7]
    move.l [Frame::FREE_BYTES,a6],-[a7]
    move.w [Frame::FILE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    move.l d0,[Frame::READ_BYTES,a6]
    move.l [Frame::READ_BYTES,a6],d5
    movea.l a3,a4
    bra TestStep
    NextStep:
    move.b [a4]+,d7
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

    ; Clears the memory after the code and the data: all of it, or with bit 0 of the flags only the part that the header
    ; asks for.
    Clear:
    movea.l [Frame::HEADER,a6],a0
    btst #0,[ProgramHeader::FLAGS + 3,a0]
    beq ClearAll
    move.l a3,d0
    movea.l [Frame::HEADER,a6],a1
    move.l [ProgramHeader::CLEARED_BYTES,a1],d1
    add.l d1,d0
    move.l d0,[a7]
    move.l a3,-[a7]
    jsr [ClearMemory]
    addq.l #4,a7
    bra Close
    ClearAll:
    move.l a3,d0
    add.l [Frame::FREE_BYTES,a6],d0
    move.l d0,[a7]
    move.l a3,-[a7]
    jsr [ClearMemory]
    addq.l #4,a7
    Close:
    move.w [Frame::FILE,a6],[a7]
    jsr [CloseHandle]
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a3-a5
    unlk a6
    rts
.endproc
.else
;; Loads a program's file after a base page, and changes the addresses in it to where it is.
;; Out: d0 = 0, or an error
.proc LoadProgram
    .enum Frame
        LOCALS = -$40
        FLAGS = -$40
        CODE_BYTES = -$3C
        DATA_BYTES = -$38
        CLEARED_BYTES = -$34
        SYMBOL_BYTES = -$30
        MEMORY_BYTES = -$2C
        FREE_BYTES = -$28
        READ_BYTES = -$24
        FIRST_ADDRESS = -$20
        START = -$1C
        ANSWER = -$18
        CODE_AND_DATA = -$14
        PART_START = -$10
        CODE = -$C
        PART = -8
        HAS_NO_LIST = -4
        MAGIC = -2
        NAME = 8
        BASE_PAGE = $C
    .endenum
    ; D4: the handle. D5: the part's index, and then the bytes left of a piece of the list. D6: the address. D7: the
    ; step.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [Frame::BASE_PAGE,a6],a5
    clr.w [a7]
    move.l [Frame::NAME,a6],-[a7]
    jsr [Open]
    addq.l #4,a7
    move.l d0,[Frame::ANSWER,a6]
    move.w d0,d4
    bge IsOpen
    move.l [Frame::ANSWER,a6],d0
    bra.w Return
    IsOpen:
    pea [Frame::MAGIC,a6]
    move.l #2,-[a7]
    move.w d4,-[a7]
    jsr [Read]
    adda.w #$A,a7
    cmpi.w #PROGRAM_MAGIC,[Frame::MAGIC,a6]
    beq IsProgram
    move.w d4,[a7]
    jsr [CloseHandle]
    moveq #ERROR_BAD_PROGRAM,d0
    bra.w Return

    ; The header: the sizes of the code, the data, the memory to clear and the symbols, a long that isn't used, the
    ; program's flags, and whether there is no list of addresses.
    IsProgram:
    pea [Frame::CODE_BYTES,a6]
    move.l #$10,-[a7]
    move.w d4,-[a7]
    jsr [Read]
    adda.w #$A,a7
    pea [Frame::ANSWER,a6]
    move.l #4,-[a7]
    move.w d4,-[a7]
    jsr [Read]
    adda.w #$A,a7
    pea [Frame::FLAGS,a6]
    move.l #4,-[a7]
    move.w d4,-[a7]
    jsr [Read]
    adda.w #$A,a7
    pea [Frame::HAS_NO_LIST,a6]
    move.l #2,-[a7]
    move.w d4,-[a7]
    jsr [Read]

    ; The code comes after the base page.
    adda.w #$A,a7
    move.l [Frame::DATA_BYTES,a6],d0
    add.l [Frame::CODE_BYTES,a6],d0
    move.l d0,[Frame::CODE_AND_DATA,a6]
    lea [BasePage::CODE,a5],a0
    move.l a0,[Frame::PART,a6]
    move.l [BasePage::END,a5],d0
    sub.l [a5],d0
    add.l #-BasePage::SIZE,d0
    move.l d0,[Frame::MEMORY_BYTES,a6]
    adda.l #BasePage::SIZE,a5
    move.l a5,d0
    move.l d0,[Frame::PART_START,a6]
    move.l d0,[Frame::CODE,a6]
    move.l [Frame::CODE,a6],[Frame::START,a6]
    movea.l [Frame::CODE,a6],a3
    adda.l [Frame::CODE_AND_DATA,a6],a3
    move.l [Frame::MEMORY_BYTES,a6],d0
    sub.l [Frame::CODE_AND_DATA,a6],d0
    move.l d0,[Frame::FREE_BYTES,a6]
    move.l [Frame::CLEARED_BYTES,a6],d0
    cmp.l [Frame::FREE_BYTES,a6],d0
    ble HasRoom
    move.w d4,[a7]
    jsr [CloseHandle]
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
    move.l [-$3C,a1],[a0]
    addq.l #4,[Frame::PART,a6]
    movea.l a6,a0
    movea.l d5,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    move.l [-$3C,a0],d0
    add.l d0,[Frame::PART_START,a6]
    addq.l #1,d5
    TestPart:
    cmp.l #3,d5
    blt NextPart

    ; The code and the data.
    move.l [Frame::CODE,a6],[a7]
    move.l [Frame::CODE_AND_DATA,a6],-[a7]
    move.w d4,-[a7]
    jsr [Read]
    addq.l #6,a7
    tst.w [Frame::HAS_NO_LIST,a6]
    bne.w Clear

    ; The list of addresses comes after the symbols. It starts with the place of the first one, a long.
    clr.w [a7]
    move.w d4,-[a7]
    move.l [Frame::SYMBOL_BYTES,a6],d0
    add.l [Frame::CODE_AND_DATA,a6],d0
    move.l d0,-[a7]
    addi.l #PROGRAM_HEADER_BYTES,[a7]
    jsr [Seek]
    addq.l #6,a7
    pea [Frame::FIRST_ADDRESS,a6]
    move.l #4,-[a7]
    move.w d4,-[a7]
    jsr [Read]
    adda.w #$A,a7
    tst.l [Frame::FIRST_ADDRESS,a6]
    beq.w Clear
    move.l [Frame::START,a6],d6
    add.l [Frame::FIRST_ADDRESS,a6],d6
    cmp.l [Frame::START,a6],d6
    blt IsBad
    cmp.l a3,d6
    bcs IsInside
    IsBad:
    move.w d4,[a7]
    jsr [CloseHandle]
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
    cmp.l a3,d6
    bcs IsInside2
    IsBad2:
    move.w d4,[a7]
    jsr [CloseHandle]
    moveq #ERROR_BAD_PROGRAM,d0
    bra.w Return
    IsInside2:
    move.l a3,[a7]
    move.l [Frame::FREE_BYTES,a6],-[a7]
    move.w d4,-[a7]
    jsr [Read]
    addq.l #6,a7
    move.l d0,[Frame::READ_BYTES,a6]
    move.l [Frame::READ_BYTES,a6],d5
    movea.l a3,a4
    bra TestStep
    NextStep:
    move.b [a4]+,d7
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

    ; Clears the memory after the code and the data: all of it, or with bit 0 of the flags only the part that the header
    ; asks for.
    Clear:
    btst #0,[Frame::FLAGS + 3,a6]
    beq ClearAll
    move.l a3,d0
    add.l [Frame::CLEARED_BYTES,a6],d0
    move.l d0,[a7]
    move.l a3,-[a7]
    jsr [ClearMemory]
    addq.l #4,a7
    bra Close
    ClearAll:
    move.l a3,d0
    add.l [Frame::FREE_BYTES,a6],d0
    move.l d0,[a7]
    move.l a3,-[a7]
    jsr [ClearMemory]
    addq.l #4,a7
    Close:
    move.w d4,[a7]
    jsr [CloseHandle]
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d4-d7/a3-a5
    unlk a6
    rts
.endproc
.endif
