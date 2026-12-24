; retrocore: style=strict
;; TOS: GEM FROM ITS START TO ITS END
;;
;; What <StartGem> calls again and again: a run of GEM, from the screen's resolution to the next one, with the Desktop
;; and the programs, and the settings that are read at its start. Tos.asm describes the system as a whole.

;; Starts GEM, runs the Desktop and the programs until the resolution is to change, and ends GEM.
;;
;; The first process is the program itself. The second is the screen manager, and an accessory takes the third; for more
;; of them, <LoadAccessories> takes memory.
.proc RunGem
    .enum Frame
        LOCALS = -$C
        TREE = -8
        PICTURE = -4
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    movea.l #GemData,a5
    move.w #18,[PrintAlert]
    move.w #26,[BadCallAlert]
    lea [GemMemory::PROGRAM,a5],a0
    move.l a0,[ProgramPath]
    lea [GemMemory::COMMAND,a5],a0
    move.l a0,[ProgramCommand]
    lea [GemMemory::SEARCH_PATH,a5],a0
    move.l a0,[SearchedPath]
    lea [GemMemory::ARRAYS,a5],a0
    move.l a0,[GemGlobals]
    move.l #ScreenLock,[ScreenLockAddress]
    move.l #CALL_STACK_BYTES,[a7]
    CallGem CallMalloc
    move.l d0,[CallStack]
    addi.l #CALL_STACK_BYTES,[CallStack]

    ; With the interrupts off: the traps, and the lists of the processes and of what they wait for.
    CallGem DisableInterrupts
    CallGem TakeGemTrap
    clr.w [IsRecording]
    clr.w [RecordRoom]
    clr.l [RecordAddress]
    move.l #LinkPlaces + EventBlock::NEXT,d0
    sub.l #LinkPlaces,d0
    move.l d0,[LinkDistance]
    clr.l [FreeEvents]
    clr.w d7
    bra TestIndex
    RepeatSetEvents:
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
    TestIndex:
    cmp.w #EVENT_COUNT,d7
    blt RepeatSetEvents
    clr.l [ReadyList]
    clr.l [WaitingList]
    clr.l [FinishedEvents]
    clr.l [TimerEvents]
    clr.w [PendingCount]
    clr.w [PendingIn]
    clr.w [PendingOut]
    clr.b [RunsPendingCalls]
    .if TOS_VERSION >= $200
    clr.w [ErrorAlertShows]
    .endif
    clr.w [ScreenLock]
    clr.l [ScreenLock + LockRecord::OWNER]
    clr.l [ScreenLock + LockRecord::WAITING]
    clr.w [ButtonsNow]
    clr.w [ClickedButtons]
    clr.w [ClickTicks]
    clr.w [ClickCount]
    clr.w d7
    bra TestIndex2
    Next:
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
    CallNear PrepareProcess
    addq.l #4,a7
    addq.w #1,d7
    TestIndex2:
    cmp.w #PROCESS_COUNT,d7
    blt Next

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
    .if TOS_VERSION >= $200
    move.w #PROCESS_CAN_RUN,[ProcessRecord::STATE,a0]
    .else
    clr.w [ProcessRecord::STATE,a0]
    .endif
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::INPUT,a0],[CurrentInput]
    CallGem EnableInterrupts
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],[a7]
    CallGem StartScreenManager
    move.l d0,[ScreenManager]
    move.l d0,[KeyboardOwner]
    move.l d0,[MouseOwner]

    .if TOS_VERSION >= $206
    ; Whether Control is held. `Kbshift` would take a word with the new state, -1 for none, but doesn't get one here.
    move.w #KBSHIFT_CALL,[a7]
    CallGem AskDesktopBios
    and.l #1 << CONTROL_BIT,d0
    beq WithoutControl
    moveq #1,d0
    bra KeepControl
    WithoutControl:
    clr.w d0
    KeepControl:
    move.w d0,[SkipsAccessories]

    .endif
    ; The resources, the accessories, the settings and the screen.
    CallGem CopyResources
    .if TOS_VERSION >= $206
    tst.w [SkipsAccessories]
    bne ReadSettings
    .endif
    CallGem LoadAccessories
    .if TOS_VERSION >= $200
    ReadSettings:
    .endif
    CallNear ReadStartSettings
    .if TOS_VERSION >= $200
    CallNear SetStartDrive
    .else
    CallGem SetStartDrive
    .endif
    CallGem OpenGemScreen
    move.l [GemGlobals],[a7]
    clr.w -[a7]
    CallGem ChooseResource
    addq.l #2,a7
    move.l #ArrowShape,[a7]
    move.l #SHAPE_RESOURCE << 16 | ARROW_POINTER,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [ArrowShape],a0
    move.l [a0],[ArrowShape]
    move.l #BusyShape,[a7]
    move.l #SHAPE_RESOURCE << 16 | BUSY_POINTER,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [BusyShape],a0
    move.l [a0],[BusyShape]
    .if TOS_VERSION >= $206
    movea.l [BusyShape],a1
    movea.l #MouseShapeNow,a0
    moveq #MOUSE_SHAPE_WORDS - 1,d0
    CopyWord:
    move.w [a1]+,[a0]+
    dbf d0,CopyWord
    .endif

    ; The three icons of the alerts are converted for the screen.
    clr.w d7
    bra TestIndex3
    RepeatDoFindResource:
    pea [Frame::PICTURE,a6]
    move.w d7,-[a7]
    move.w #PICTURE_RESOURCE,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    adda.w #12,a7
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
    adda.w #12,a7
    addq.w #1,d7
    TestIndex3:
    cmp.w #3,d7
    blt RepeatDoFindResource

    ; The routines for errors, the mouse and the timer.
    CallGem LockInterrupts
    CallGem TakeErrorRoutine
    CallGem UnlockInterrupts
    CallGem SwitchToGraphics
    move.w #1,[InGraphics]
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
    move.l #TitleTree,[a7]
    move.w #TITLE_TREE,-[a7]
    clr.w -[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    move.l [TitleTree],[Frame::TREE,a6]
    .if TOS_VERSION >= $106
    ; The background, which a program that starts by itself keeps, is green, except on a monochrome screen, and in
    ; the resolution 4 of a TT, or from TOS 2.05 on in its resolution 6.
    move.w #XBIOS_GET_RESOLUTION,[a7]
    CallGem AskXbios
    move.w d0,d7
    cmp.w #HIGH_RESOLUTION,d7
    .if TOS_VERSION >= $200
    beq SetWhite
    cmp.w #TT_HIGH_RESOLUTION,d7
    beq SetWhite
    .else
    beq HasBackground
    .endif
    .if TOS_VERSION >= $200
    movea.l [TitleTree],a0
    adda.l #ScreenObject::DETAILS,a0
    move.l #GREEN_DESKTOP,[a0]
    bra HasBackground
    SetWhite:
    movea.l [TitleTree],a0
    adda.l #ScreenObject::DETAILS,a0
    move.l #WHITE_DESKTOP,[a0]
    .else
    cmp.w #TT_MEDIUM_RESOLUTION,d7
    beq HasBackground
    movea.l [TitleTree],a0
    adda.l #ScreenObject::DETAILS,a0
    move.l #GREEN_AREA,[a0]
    .endif
    HasBackground:
    .endif
    .if TOS_VERSION >= $200
    CallGem StartWindowColors
    .else
    CallGem StartWindows
    .endif

    ; All three objects of the title's tree get the screen's width. The first gets the height of all lines of text, the
    ; title's box that of a line and 2, and its text that and 3.
    clr.w d7
    bra TestIndex4
    RepeatStepIndex:
    move.w [LetterWidth],d0
    muls [TextColumns],d0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    add.l #ScreenObject::WIDTH,d1
    movea.l d1,a1
    move.w d0,[a1]
    addq.w #1,d7
    TestIndex4:
    cmp.w #3,d7
    blt RepeatStepIndex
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
    move.l #SelectorTitle,[a7]
    move.l #TEXT_RESOURCE << 16 | SELECTOR_TEXT,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7

    ; From here on the other processes run. Then comes the program that is started with the system: its folder becomes
    ; the current one, and the shell gets its path.
    clr.b [KeepsProcess]
    CallGem GiveWay
    .if TOS_VERSION >= $200
    CallGem LetOthersRun
    .else
    CallNear LetOthersRun
    .endif
    tst.b [AutoStartProgram]
    beq DoRunShell
    clr.w d7
    bra TestIndex5
    RepeatDoLetOthersRun:
    .if TOS_VERSION >= $200
    CallGem LetOthersRun
    .else
    CallNear LetOthersRun
    .endif
    addq.w #1,d7
    TestIndex5:
    cmp.w #6,d7
    blt RepeatDoLetOthersRun
    movea.l #StartFolder,a4
    move.l a4,[a7]
    move.l #AutoStartProgram,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a4,[a7]
    CallGem FindFileName
    movea.l d0,a0
    clr.b [a0]
    move.l a4,[a7]
    move.b [a4],d0
    ext.w d0
    move.w d0,-[a7]
    addi.w #-'A',[a7]
    CallGem GoToFolder
    addq.l #2,a7
    .if TOS_VERSION >= $200
    move.l #NoDesktopTail,[a7]
    .else
    move.l #NoText,[a7]
    .endif
    move.l #AutoStartProgram,-[a7]
    clr.w -[a7]
    move.w [AutoStartsGem],-[a7]
    move.w #1,-[a7]
    CallGem SetProgramToRun
    adda.w #10,a7

    ; The Desktop and the programs, until the resolution changes. Then everything is given back.
    DoRunShell:
    CallGem RunShell
    CallGem FreeResources
    subi.l #CALL_STACK_BYTES,[CallStack]
    move.l [CallStack],[a7]
    CallGem CallMfree, CallMfree2
    CallGem FreeMenuSave
    CallGem LockInterrupts
    CallGem GiveBackErrorRoutine
    CallGem UnlockInterrupts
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
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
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
    pea [ProcessRecord::NAME,a5]
    move.l #8 << 16 | ' ',-[a7]
    CallGem FillMemory
    addq.l #8,a7
    ReturnGem SAVED_A5
.endproc

.if TOS_VERSION >= $200
;; Sets the 68030's cache register.
;; In: a7 = the stack, with the return address and the register's new value, a long
;; Out: d0 = the old value
.proc SetCaches
    .enum Frame
        VALUE = 8
    .endenum
    link a6,#0
    movem.l d6-d7,-[a7]
    move.l [Frame::VALUE,a6],d7
    .dbyt $4E7A, $0002 ; movec cacr,d0
    .dbyt $4E7B, $7002 ; movec d7,cacr
    ReturnGem SAVED_D7
.endproc
.endif

;; Reads the lines of DESKTOP.INF that are needed before the screen is opened, and keeps its text for the Desktop. It
;; looks for the file in the current drive's root and then in that of the drive C. Without it, the text is the one in
;; the ROM.
;;
;; The line `#Z` has the program that is started with the system: `00` or `01` for one that uses GEM, its path, and an
;; `@`. It counts only at the first start. The line `#E` has the resolution and the blitter's use in its second byte.
;; When the resolution was changed from the Desktop, that one goes into the text, and otherwise the text's is taken.
;; Out: d0 = 0 without a file, or when its line `#E` is taken and asks for the current resolution, and otherwise 1, also
;;   when the resolution was changed from the Desktop. Nothing uses it.
.proc ReadStartSettings
    .enum Frame
        .if TOS_VERSION >= $200
        LOCALS = -$E
        DRIVE = -$A
        TEXT = -8
        CACHES = -4
        .else
        LOCALS = -$C
        DRIVE = -8
        TEXT = -6
        .endif
        SETTING = -2
    .endenum
    ; A5: the place. D4: 1, so that the lines go on to the text's 0. D5: the answer. D6: the handle. D7: the bytes.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]
    clr.b [AutoStartProgram]
    move.l #SETTINGS_ROOM,[a7]
    CallGem CallMalloc
    move.l d0,[Frame::TEXT,a6]
    clr.w d5
    move.w #SETTINGS_ROOM,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem GetDesktopText
    addq.l #4,a7
    clr.w [a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w #SETTINGS_RESOURCE,-[a7]
    CallGem ChooseResource
    addq.l #6,a7

    ; A copy of the ROM's text is already there. Now the file, if a drive can be read.
    .if TOS_VERSION >= $206
    tst.w [SkipsAccessories]
    bne.w TestFile
    .endif
    CallGem ReadDrives
    tst.w d0
    beq.w TestFile
    tst.w [ReadsDesktopFile]
    beq.w TestFile
    CallGem CallDgetdrv
    move.w d0,[Frame::DRIVE,a6]
    .if TOS_VERSION >= $200
    move.l #SettingsRoot,[a7]
    CallGem CallDsetpath
    clr.w [a7]
    move.l #NewDesktopName,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d6
    tst.w [GemdosFailed]
    beq ReadTheFile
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
    move.l #SettingsRootC,[a7]
    move.w #2,-[a7]
    CallGem GoToFolder
    addq.l #2,a7
    clr.w [a7]
    move.l #NewDesktopNameC,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d6
    tst.w [GemdosFailed]
    beq HasFileC
    clr.w [a7]
    move.l #DesktopFileName,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d6
    HasFileC:
    bra ReadTheFile
    .else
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
    move.l #DriveCRoot,[a7]
    move.w #2,-[a7]
    CallGem GoToFolder
    addq.l #2,a7
    clr.w [a7]
    move.l #DesktopFileName,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d6
    bra ReadTheFile
    .endif
    NoFile:
    move.w #1,[GemdosFailed]
    ReadTheFile:
    tst.w [GemdosFailed]
    bne TestFile
    move.l [Frame::TEXT,a6],[a7]
    move.w #SETTINGS_ROOM,-[a7]
    move.w d6,-[a7]
    CallGem CallFread
    addq.l #4,a7
    move.w d0,d7
    move.w d6,[a7]
    CallGem CallFclose
    moveq #1,d5
    move.w [Frame::DRIVE,a6],[a7]
    CallGem CallDsetdrv
    TestFile:
    tst.w d5
    beq.w KeepText

    ; Each line that starts with `#Z` or `#E`, up to the text's 0.
    movea.l [Frame::TEXT,a6],a5
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    clr.b [a0]
    moveq #1,d4
    bra.w TestEnd
    TestLine:
    cmpi.b #'#',[a5]
    beq TestStart
    addq.l #1,a5
    bra.w TestEnd
    TestStart:
    addq.l #1,a5
    cmpi.b #'Z',[a5]
    bne TestSettings
    tst.w [FirstStart]
    beq TestSettings
    addq.l #2,a5
    move.l #AutoStartsGem,[a7]
    move.l a5,-[a7]
    CallGem ReadHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.l #AutoStartProgram,[a7]
    move.l a5,-[a7]
    CallGem ReadName
    addq.l #4,a7
    movea.l d0,a5
    BranchOver bra, TestEnd
    TestSettings:
    cmpi.b #'E',[a5]
    .if TOS_VERSION >= $200
    bne.w TestEnd
    .else
    bne TestEnd
    .endif

    ; The second byte of the line `#E`: the blitter in the high digit, and the resolution in the low one, 1 to 3 as the
    ; Desktop saves it. A fault of TOS 1.06: the digit is taken here as the number in <NextResolution>, without the 1
    ; that <KeepSettings> took off, so a saved medium resolution starts as the low one.
    addq.l #5,a5
    pea [Frame::SETTING,a6]
    move.l a5,-[a7]
    CallGem ReadHexNumber
    addq.l #8,a7
    .if TOS_VERSION >= $200

    ; On a 68030, whose exception frames are long ones, bit 1 of the fourth byte is for the caches, and there is no
    ; blitter to switch.
    tst.w [longframe]
    beq TestBlitter
    pea [Frame::CACHES,a6]
    pea [6,a5]
    CallGem ReadHexNumber
    addq.l #8,a7
    btst #1,[Frame::CACHES + 1,a6]
    beq CachesDone
    move.l #CACHES_ON,[a7]
    bsr.w SetCaches
    CachesDone:
    bra KeepSettings
    TestBlitter:
    .endif
    move.w [Frame::SETTING,a6],d0
    and.w #$F0,d0
    asr.w #4,d0
    beq WithoutBlitter
    move.l #BLITTER_CALL << 16 | 1,[a7]
    bra SetBlitter
    WithoutBlitter:
    move.l #BLITTER_CALL << 16,[a7]
    SetBlitter:
    CallGem AskXbios
    .if TOS_VERSION >= $200
    KeepSettings:
    .endif
    tst.w [ChangesResolution]
    beq TakeResolution
    move.w [Frame::SETTING,a6],[a7]
    andi.w #$F0,[a7]
    move.w [NextResolution],d0
    .if TOS_VERSION < $106
    subq.w #1,d0
    .endif
    or.w d0,[a7]
    move.l a5,-[a7]
    CallGem WriteHexNumber
    addq.l #4,a7
    bra TestEnd
    TakeResolution:
    andi.w #$F,[Frame::SETTING,a6]
    .if TOS_VERSION < $106
    addq.w #1,[Frame::SETTING,a6]
    .endif
    clr.w [ChangesResolution]
    move.w [Frame::SETTING,a6],[a7]
    CallGem SetNextResolution
    tst.w d0
    bne TestEnd
    clr.w d5
    TestEnd:
    tst.b [a5]
    beq KeepText
    tst.w d4
    bne.w TestLine
    KeepText:
    clr.w [FirstStart]
    move.w #SETTINGS_ROOM,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem PutDesktopText
    addq.l #4,a7
    move.l [Frame::TEXT,a6],[a7]
    CallGem CallMfree, CallMfree2
    move.w d5,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc
