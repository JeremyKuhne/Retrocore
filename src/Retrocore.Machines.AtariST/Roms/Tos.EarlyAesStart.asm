; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE START OF THE AES
;;
;; What the BIOS starts as a program: it prepares the calls through <GemCalls> and the resources, and runs GEM again and
;; again. Tos.AesStart.asm has the later versions'. Tos.asm describes the system as a whole.

;; The start of the program: gives back the memory behind it, goes to supervisor mode, prepares the calls through
;; <GemCalls>, copies the resources to memory, and runs GEM again and again. It never ends.
;; In: a7 = the stack of a program's start, with the address of its <BasePage>
.proc StartGem
    movea.l a7,a5
    movea.l #GemStack,a7
    movea.l [4,a5],a5
    move.l [BasePage::CODE_BYTES,a5],d0
    add.l [BasePage::DATA_BYTES,a5],d0
    add.l [BasePage::CLEARED_BYTES,a5],d0
    add.l #BasePage::SIZE,d0
    move.l d0,-[a7]
    move.l a5,-[a7]
    move.w d0,-[a7]
    move.w #GEMDOS_MSHRINK,-[a7]
    trap #1
    adda.l #12,a7
    move.l a7,-[a7]
    move.w #GEMDOS_SUPER,-[a7]
    trap #1
    addq.w #6,a7
    move.l [BasePage::ENVIRONMENT,a5],[GemEnvironment]
    move.w #0,[ChangesResolution]
    move.w #1,[NextResolution]
    move.w #1,[ChosenResolution]
    move.l #0,[UnusedAtStart]

    ; The vector's high byte is 0 once it was set. Until then it has the number that the BIOS gives each vector. The
    ; routine goes into memory because the calls through it are quicker there.
    move.b [LineFVector],d0
    beq ReadTheDisk
    move.l #2 * VECTOR_CODE_WORDS,-[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    trap #1
    addq.l #6,a7
    movea.l d0,a0
    move.w #VECTOR_CODE_WORDS - 1,d1
    movea.l #GemCallTrap,a1
    CopyTrap:
    move.w [a1]+,[a0]+
    dbf d1,CopyTrap
    move.l d0,[LineFVector]
    ReadTheDisk:
    nop
    jsr [CopyResources]
    move.w #1,[ReadsDesktopFile]
    .if TOS_VERSION >= $102
    clr.w [StepIsSent]
    .endif

    ; Each time, the AES's memory is cleared. The first instruction leaves the condition for `dbmi` false, so that this
    ; one counts.
    RunAgain:
    jsr [MeasureGemMemory]
    movea.l #GemData,a0
    clr.l d1
    ClearMemory:
    move.w d1,[a0]+
    dbmi d0,ClearMemory
    lea [IgnorePointer],a0
    move.l a0,[PointerRoutine]
    lea [CountTick],a0
    move.l a0,[TickRoutine]
    lea [DrawListedFile],a0
    move.l a0,[FileTextDrawing]

    ; The main process's supervisor stack ends where its <ProcessContext> does.
    movea.l #GemData,a6
    movea.l a6,a5
    adda.l #GemMemory::SCREEN_CONTEXT,a6
    move.l a6,[ProcessContext::STACK,a5]
    movea.l a6,a7
    jsr [RunGem]
    bra RunAgain
.endproc

;; Calls GEMDOS and keeps its answer in <GemdosAnswer> and <GemdosFailed>.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer
.proc AskGemdos
    move.l [a7]+,[GemdosReturn]
    move.w #0,[GemdosFailed]
    move.w #0,[GemdosAnswer]
    trap #1
    move.w d0,[GemdosAnswer]
    cmp.l #0,d0
    bge Answer
    move.w #1,[GemdosFailed]
    Answer:
    move.l [GemdosReturn],-[a7]
    rts
.endproc

;; Sets the addresses of the parts of <GemMemory> that have variables of their own.
;; Uses: d0-d2, a0-a2
.proc SetGemAddresses
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l #GemData,a5
    lea [GemMemory::PROGRAM,a5],a0
    move.l a0,[ProgramPath]
    lea [GemMemory::COMMAND,a5],a0
    move.l a0,[ProgramCommand]
    lea [GemMemory::SEARCH_PATH,a5],a0
    move.l a0,[SearchedPath]
    lea [GemMemory::ARRAYS,a5],a0
    move.l a0,[GemGlobals]
    move.l #ScreenLock,[ScreenLockAddress]
    ReturnGem SAVED_A5
.endproc

;; Lets the other processes run once, and waits until none of them draws.
.proc LetOthersRun
    .enum Frame
        LOCALS = -6
        TURNS = -2
    .endenum
    link a6,#Frame::LOCALS
    clr.w [Frame::TURNS,a6]
    bra TestTurns
    NextTurn:
    CallGem GiveWay
    addq.w #1,[Frame::TURNS,a6]
    TestTurns:
    cmpi.w #1,[Frame::TURNS,a6]
    blt NextTurn
    move.w #1,[a7]
    CallGem LockScreen
    clr.w [a7]
    CallGem LockScreen
    ReturnGem 0
.endproc

;; Starts GEM, runs the Desktop and the programs until the resolution is to change, and ends GEM.
;;
;; The first process is the program itself. The second is the screen manager, and an accessory takes the third; for more
;; of them, <LoadAccessories> takes memory.
.proc RunGem
    .enum Frame
        LOCALS = -8
        TREE = -8
        PICTURE = -4
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l #GemData,a5
    CallGem SetGemAddresses

    ; With the interrupts off: the traps, and the lists of the processes and of what they wait for.
    CallGem DisableInterrupts
    CallGem TakeGemTrap
    clr.w [IsRecording]
    clr.w [RecordRoom]
    clr.l [RecordAddress]
    move.l #LinkPlaces + 4,d0
    sub.l #LinkPlaces,d0
    move.l d0,[LinkDistance]
    clr.l [FreeEvents]
    clr.w d7
    bra TestIfLinked
    NextEvent:
    movea.l a5,a0
    move.w d7,d1
    muls #EventBlock::SIZE,d1
    adda.l d1,a0
    move.l [FreeEvents],[GemMemory::EVENTS,a0]
    move.l a5,d0
    move.w d7,d1
    muls #EventBlock::SIZE,d1
    add.l d1,d0
    add.l #GemMemory::EVENTS,d0
    move.l d0,[FreeEvents]
    addq.w #1,d7
    TestIfLinked:
    cmp.w #EVENT_COUNT,d7
    blt NextEvent
    clr.w d0
    ext.l d0
    move.l d0,[ReadyList]
    move.l d0,[WaitingList]
    clr.w d0
    ext.l d0
    move.l d0,[FinishedEvents]
    move.l d0,[TimerEvents]
    clr.w d0
    move.w d0,[PendingCount]
    move.w d0,[PendingIn]
    move.w d0,[PendingOut]
    clr.b [RunsPendingCalls]
    clr.w [ScreenLock]
    clr.l [ScreenLock + LockRecord::OWNER]
    clr.l [ScreenLock + LockRecord::WAITING]
    clr.w d7
    bra TestIfPrepared
    NextProcess:
    move.l a5,d0
    move.w d7,d1
    muls #ProcessInput::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #GemMemory::INPUTS,[a7]
    move.l a5,d0
    move.w d7,d1
    muls #ProcessRecord::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #GemMemory::PROCESSES,[a7]
    CallGem PrepareProcess
    addq.l #4,a7
    addq.w #1,d7
    TestIfPrepared:
    cmp.w #PROCESS_COUNT,d7
    blt NextProcess

    ; The first three processes' contexts, and the stacks of two of them.
    move.l a5,[GemMemory::PROCESSES + ProcessRecord::CONTEXT,a5]
    lea [GemMemory::SCREEN_CONTEXT,a5],a0
    move.l a0,[GemMemory::PROCESSES + ProcessRecord::SIZE + ProcessRecord::CONTEXT,a5]
    lea [GemMemory::THIRD_CONTEXT,a5],a0
    move.l a0,[GemMemory::PROCESSES + 2 * ProcessRecord::SIZE + ProcessRecord::CONTEXT,a5]
    lea [GemMemory::THIRD_CONTEXT - 4,a5],a0
    move.l a0,[GemMemory::SCREEN_CONTEXT + ProcessContext::STACK,a5]
    lea [GemMemory::PROCESSES - 4,a5],a0
    move.l a0,[GemMemory::THIRD_CONTEXT + ProcessContext::STACK,a5]

    ; The main process is the one that runs.
    clr.w [ProcessCount]
    move.l a5,d0
    move.w [ProcessCount],d1
    muls #ProcessRecord::SIZE,d1
    add.l d1,d0
    add.l #GemMemory::PROCESSES,d0
    move.l d0,[CurrentProcess]
    movea.l [CurrentProcess],a0
    move.w [ProcessCount],[ProcessRecord::ID,a0]
    addq.w #1,[ProcessCount]
    movea.l [CurrentProcess],a0
    move.l #0,[a0]
    movea.l [CurrentProcess],a0
    clr.w [ProcessRecord::STATE,a0]
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::INPUT,a0],[CurrentInput]
    CallGem EnableInterrupts
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],[a7]
    CallGem StartScreenManager
    move.l d0,[ScreenManager]
    move.l d0,[KeyboardOwner]
    move.l d0,[MouseOwner]

    ; The settings, the resources, the accessories and the screen.
    CallGem ReadStartSettings
    clr.w [a7]
    move.l [GemGlobals],-[a7]
    clr.w -[a7]
    CallGem ChooseResource
    addq.l #6,a7
    .if TOS_VERSION < $102
    move.l #ArrowShape,[a7]
    move.w #ARROW_POINTER,-[a7]
    move.w #SHAPE_RESOURCE,-[a7]
    .else
    move.l #ArrowShape,[a7]
    move.l #SHAPE_RESOURCE << 16 | ARROW_POINTER,-[a7]
    .endif
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [ArrowShape],a0
    move.l [a0],[ArrowShape]
    .if TOS_VERSION < $102
    move.l #BusyShape,[a7]
    move.w #BUSY_POINTER,-[a7]
    move.w #SHAPE_RESOURCE,-[a7]
    .else
    move.l #BusyShape,[a7]
    move.l #SHAPE_RESOURCE << 16 | BUSY_POINTER,-[a7]
    .endif
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [BusyShape],a0
    move.l [a0],[BusyShape]
    CallGem LoadAccessories
    CallGem SetStartDrive
    clr.w [ButtonsNow]
    clr.w [ClickedButtons]
    clr.w [ClickTicks]
    clr.w [ClickCount]
    CallGem OpenGemScreen

    ; The three icons of the alerts are converted for the screen.
    clr.w d7
    bra TestIfConverted
    NextPicture:
    move.l a6,[a7]
    subq.l #-Frame::PICTURE,[a7]
    move.w d7,-[a7]
    move.w #PICTURE_RESOURCE,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    move.w #PictureDetails::SIZE,[a7]
    move.l [Frame::PICTURE,a6],-[a7]
    move.l #GadgetPicture,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w [GadgetPicture + PictureDetails::HEIGHT],[a7]
    move.w [GadgetPicture + PictureDetails::WIDTH_BYTES],-[a7]
    move.l [GadgetPicture],-[a7]
    move.w [GadgetPicture + PictureDetails::WIDTH_BYTES],-[a7]
    move.l [GadgetPicture],-[a7]
    CallGem ConvertPicture
    adda.l #12,a7
    addq.w #1,d7
    TestIfConverted:
    cmp.w #3,d7
    blt NextPicture
    CallGem LockInterrupts

    ; The routine for errors, the screen for graphics, and the timer's routine.
    CallGem TakeErrorRoutine
    CallGem UnlockInterrupts
    CallGem SwitchToGraphics
    CallGem LockInterrupts
    move.l #OldTickRoutine,[a7]
    move.l [TickRoutine],-[a7]
    CallGem SetVdiRoutine
    addq.l #4,a7
    move.w d0,[TickLength]
    CallGem UnlockInterrupts

    ; The time for a double click.
    move.w #1,[a7]
    move.w #3,-[a7]
    CallGem SetClickSpeed
    addq.l #2,a7
    tst.w [IsAesResourceReady]
    bne SetTree
    move.l [GemGlobals],[a7]
    CallGem FitResource
    move.w #2,[IsAesResourceReady]
    SetTree:
    CallGem StartWindows
    CallGem StartSelector
    move.l #TitleTree,[a7]
    move.w #TITLE_TREE,-[a7]
    clr.w -[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    move.l [TitleTree],[Frame::TREE,a6]

    ; All three objects of the title's tree get the screen's width. The first gets the height of all lines of text, the
    ; title's box that of a line and 2, and its text that and 3.
    clr.w d7
    bra TestIfWide
    NextObject:
    move.w [LetterWidth],d0
    muls [TextColumns],d0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    add.l #ScreenObject::WIDTH,d1
    movea.l d1,a1
    move.w d0,[a1]
    addq.w #1,d7
    TestIfWide:
    cmp.w #3,d7
    blt NextObject
    move.w [LetterHeight],d0
    muls [TextRows],d0
    movea.l [Frame::TREE,a6],a1
    adda.l #ScreenObject::HEIGHT,a1
    move.w d0,[a1]
    move.w [LetterHeight],d0
    addq.w #2,d0
    movea.l [Frame::TREE,a6],a1
    adda.l #ScreenObject::SIZE + ScreenObject::HEIGHT,a1
    move.w d0,[a1]
    move.w [LetterHeight],d0
    addq.w #3,d0
    movea.l [Frame::TREE,a6],a1
    adda.l #2 * ScreenObject::SIZE + ScreenObject::HEIGHT,a1
    move.w d0,[a1]
    .if TOS_VERSION >= $102

    ; From here on the other processes run.
    clr.b [KeepsProcess]
    .endif
    CallGem GiveWay
    CallGem LetOthersRun

    ; The Desktop and the programs, until the resolution changes. Then everything is given back.
    CallGem RunShell
    CallGem FreeMenuSave
    CallGem LockInterrupts
    CallGem GiveBackErrorRoutine
    CallGem UnlockInterrupts
    move.l [GemGlobals],[a7]
    CallGem FreeResource
    CallGem FreeAccessories
    CallGem LockInterrupts
    move.l #OldTickRoutine,[a7]
    move.l [OldTickRoutine],-[a7]
    CallGem SetVdiRoutine
    addq.l #4,a7
    move.w d0,[TickLength]
    CallGem UnlockInterrupts
    CallGem CloseGemScreen
    move.w #2,[a7]
    CallGem SwitchScreen
    CallGem LockInterrupts
    CallGem GiveBackGemTrap
    CallGem UnlockInterrupts
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Prepares a <ProcessRecord> record: its input, its queue and an empty name.
.proc PrepareProcess
    .enum Frame
        PROCESS = 8
        INPUT = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PROCESS,a6],a5
    move.l [Frame::INPUT,a6],[ProcessRecord::INPUT,a5]
    lea [ProcessRecord::QUEUE,a5],a0
    move.l a0,[ProcessRecord::QUEUE_ADDRESS,a5]
    clr.w [ProcessRecord::QUEUE_BYTES,a5]
    move.l a5,[a7]
    addi.l #$C,[a7]
    .if TOS_VERSION < $102
    move.w #32,-[a7]
    move.w #8,-[a7]
    .else
    move.l #8 << 16 | 32,-[a7]
    .endif
    CallGem FillMemory
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Reads the line of DESKTOP.INF that is needed before the screen is opened, and keeps the file's text for the Desktop.
;; It looks for the file in the current drive's root and then in that of the drive C. Without it, the text is the one in
;; the resources.
;;
;; The line `#E` has the resolution in its second byte. When the resolution was changed from the Desktop, that one goes
;; into the text, and otherwise the text's is taken. In TOS 1.02 the byte's high digit is the blitter's use, which stays
;; as it is.
;; Out: d0 = 0 without a file, or when its line `#E` is taken and asks for the current resolution, and otherwise 1.
;;   Nothing uses it.
;; Uses: d1-d2, a0-a2
.proc ReadStartSettings
    .enum Frame
        LOCALS = -8
        DRIVE = -8
        TEXT = -6
        SETTING = -2
    .endenum
    ; A5: the place. D4: not 0 while the lines go on, and 0 once a line `#E` was taken. D5: the answer. D6: the handle.
    ; D7: the bytes.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]
    move.l #2048,[a7]
    CallGem CallMalloc
    move.l d0,[Frame::TEXT,a6]
    clr.w d5
    move.w #2048,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem GetDesktopText
    addq.l #4,a7

    ; The text of the last run is copied, but the file's or the ROM's then takes its place. The file comes first, if a
    ; drive can be read.
    CallGem ReadDrives
    tst.w d0
    beq.w TestFile
    tst.w [ReadsDesktopFile]
    beq.w TestFile
    CallGem CallDgetdrv
    move.w d0,[Frame::DRIVE,a6]
    move.l #RootFolder,[a7]
    CallGem CallDsetpath
    clr.w [a7]
    move.l #DesktopFileName,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d6
    tst.w [GemdosFailed]
    beq ReadTheFile
    CallGem ReadDrives
    and.w #DRIVE_C_BIT,d0
    beq NoFile
    move.w #2,[a7]
    CallGem CallDsetdrv
    move.l #DriveCRoot,[a7]
    CallGem CallDsetpath
    clr.w [a7]
    move.l #DesktopFileName2,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d6
    bra ReadTheFile
    NoFile:
    move.w #1,[GemdosFailed]
    ReadTheFile:
    tst.w [GemdosFailed]
    bne UseText
    move.l [Frame::TEXT,a6],[a7]
    move.w #2048,-[a7]
    move.w d6,-[a7]
    CallGem CallFread
    addq.l #4,a7
    move.w d0,d7
    move.w d6,[a7]
    CallGem CallFclose
    moveq #1,d5
    move.w [Frame::DRIVE,a6],[a7]
    CallGem CallDsetdrv
    bra FileDone
    UseText:
    clr.w [a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w #3,-[a7]
    CallGem ChooseResource
    addq.l #6,a7
    FileDone:
    bra TestIfRead
    TestFile:
    clr.w [a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w #3,-[a7]
    CallGem ChooseResource
    addq.l #6,a7
    TestIfRead:
    tst.w d5
    .if TOS_VERSION < $102
    beq KeepText
    .else
    beq.w KeepText
    .endif

    ; The line that starts with `#E`. When the resolution was changed from the Desktop, all such lines up to the text's
    ; 0 get it.
    movea.l [Frame::TEXT,a6],a5
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    clr.b [a0]
    moveq #1,d4
    bra TestEnd
    TestLine:
    cmpi.b #'#',[a5]
    beq TestStart
    addq.l #1,a5
    bra TestEnd
    TestStart:
    addq.l #1,a5
    cmpi.b #'E',[a5]
    bne TestEnd
    addq.l #5,a5
    move.l a6,[a7]
    subq.l #-Frame::SETTING,[a7]
    move.l a5,-[a7]
    CallGem ReadHexNumber
    addq.l #4,a7
    .if TOS_VERSION < $102
    andi.w #3,[Frame::SETTING,a6]
    addq.w #1,[Frame::SETTING,a6]
    .endif
    tst.w [ChangesResolution]
    beq TakeResolution
    .if TOS_VERSION < $102
    move.w [NextResolution],[a7]
    subq.w #1,[a7]
    .else
    move.w [Frame::SETTING,a6],[a7]
    andi.w #$F0,[a7]
    move.w [NextResolution],d0
    subq.w #1,d0
    or.w d0,[a7]
    .endif
    move.l a5,-[a7]
    CallGem WriteHexNumber
    addq.l #4,a7
    bra TestEnd
    TakeResolution:
    .if TOS_VERSION >= $102
    andi.w #3,[Frame::SETTING,a6]
    addq.w #1,[Frame::SETTING,a6]
    .endif
    clr.w [ChangesResolution]
    move.w [Frame::SETTING,a6],[a7]
    CallGem SetNextResolution
    tst.w d0
    bne ResolutionSet
    clr.w d5
    ResolutionSet:
    clr.w d4
    TestEnd:
    tst.b [a5]
    beq KeepText
    tst.w d4
    bne TestLine
    KeepText:
    move.w #2048,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem PutDesktopText
    addq.l #4,a7
    move.l [Frame::TEXT,a6],[a7]
    CallGem CallMfree, CallMfree2
    tst.w d5
    beq Answer
    moveq #1,d0
    bra Return
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc
