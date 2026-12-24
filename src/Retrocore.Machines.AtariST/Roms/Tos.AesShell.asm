; retrocore: style=strict
;; TOS: HOW THE AES RUNS PROGRAMS
;;
;; What runs the programs. <RunShell> goes on until GEM ends: it runs the Desktop, which chooses a program with
;; <SetProgramToRun> and ends, then that program, and then the Desktop again.

;; Tells the path and the command line of the program: the AES's `shel_read`. It copies 128 bytes for each.
;; In: a7 = the stack, with the return address, and the addresses for the path and the command line
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc ReadProgramToRun
    .enum Frame
        PATH_ANSWER = 8
        COMMAND_ANSWER = $C
    .endenum
    link a6,#-4
    move.w #128,[a7]
    move.l [ProgramPath],-[a7]
    move.l [Frame::PATH_ANSWER,a6],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w #128,[a7]
    move.l [ProgramCommand],-[a7]
    move.l [Frame::COMMAND_ANSWER,a6],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    moveq #1,d0
    ReturnGem 0
.endproc

;; Sets the program that runs when this one ends: the AES's `shel_write`.
;; In: a7 = the stack, with the return address, not 0 to run it or 0 to return to the Desktop, not 0 when it uses GEM,
;;   and a word that isn't used, all three words, and the addresses of its path and its command line, 128 bytes each
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc SetProgramToRun
    .enum Frame
        RUNS = 8
        GRAPHICS = $A
        PATH = $E
        COMMAND = $12
    .endenum
    link a6,#-4
    move.w #128,[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.l [ProgramPath],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w #128,[a7]
    move.l [Frame::COMMAND,a6],-[a7]
    move.l [ProgramCommand],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w [Frame::RUNS,a6],[RunsProgram]
    tst.w [Frame::GRAPHICS,a6]
    beq WithoutGraphics
    moveq #1,d0
    bra SetGraphics
    WithoutGraphics:
    clr.w d0
    SetGraphics:
    move.w d0,[WantsGraphics]
    moveq #1,d0
    ReturnGem 0
.endproc

;; Copies from <GemMemory::DESKTOP_TEXT>: the AES's `shel_get`.
;; In: a7 = the stack, with the return address, the address for the text, and the number of bytes, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc GetDesktopText
    .enum Frame
        ANSWER = 8
        BYTES = $C
    .endenum
    link a6,#-4
    move.w [Frame::BYTES,a6],[a7]
    move.l #GemData + GemMemory::DESKTOP_TEXT,-[a7]
    move.l [Frame::ANSWER,a6],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    moveq #1,d0
    ReturnGem 0
.endproc

;; Copies to <GemMemory::DESKTOP_TEXT>: the AES's `shel_put`. The number of bytes isn't checked.
;; In: a7 = the stack, with the return address, the text's address, and the number of bytes, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc PutDesktopText
    .enum Frame
        TEXT = 8
        BYTES = $C
    .endenum
    link a6,#-4
    move.w [Frame::BYTES,a6],[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.l #GemData + GemMemory::DESKTOP_TEXT,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    moveq #1,d0
    ReturnGem 0
.endproc

;; Prepares the screen for GEM: takes the critical errors and the memory for menus, and shows the bee for a mouse
;; pointer.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc SwitchToGraphics
    link a6,#-4
    CallGem LockInterrupts
    CallGem TakeTrapAndErrors
    CallGem UnlockInterrupts
    move.w #1,[a7]
    CallGem SetScreenKind
    move.l #ScreenArea,[a7]
    CallGem SetDrawingArea
    CallGem MakeMenuSave
    move.l [BusyShape],[a7]
    CallGem SetMouseShape
    CallGem ForceMouse
    moveq #1,d0
    ReturnGem 0
.endproc

;; Prepares the screen for a program that doesn't use GEM, and gives back what <SwitchToGraphics> has taken.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc SwitchToText
    link a6,#-4
    move.l [ArrowShape],[a7]
    CallGem SetMouseShape
    CallGem LockInterrupts
    CallGem GiveBackErrorRoutine
    CallGem UnlockInterrupts
    CallGem HideMouse, HideMouse3
    CallGem FreeMenuSave
    clr.w [a7]
    CallGem SetScreenKind
    moveq #1,d0
    ReturnGem 0
.endproc

;; Puts a text into the line at the top of the screen and draws objects of <TitleTree>. The text itself is changed to
;; capitals. Without graphics it does nothing.
;; In: a7 = the stack, with the return address, the text's address, the object to draw, and how many levels below it,
;;   two words
;; Uses: d0-d2, a0-a2
.proc DrawTitleObject
    .enum Frame
        TEXT = 8
        OBJECT = $C
        DEPTH = $E
    .endenum
    ; D6: the character. D7: the tree.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    tst.w [InGraphics]
    beq Return
    move.l #ScreenArea,[a7]
    CallGem SetDrawingArea
    movea.l [Frame::TEXT,a6],a5
    bra TestIfDone
    NextCharacter:
    move.w d6,[a7]
    CallGem ToCapital
    move.b d0,[a5]+
    TestIfDone:
    move.b [a5],d6
    ext.w d6
    bne NextCharacter
    move.l [TitleTree],d7

    ; Object 2 has the text.
    movea.l #$3C,a0
    movea.l [0,a0,d7.l],a0
    move.l [Frame::TEXT,a6],[a0]
    move.l [Frame::OBJECT,a6],-[a7]
    move.l d7,-[a7]
    CallGem DrawObjects
    addq.l #8,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Draws the line at the top with a text, its box included, but not what is behind the windows. The AES doesn't use
;; this.
;; In: a7 = the stack, with the return address and the text's address
;; Uses: d0-d2, a0-a2
.proc DrawTitleText
    .enum Frame
        TEXT = 8
    .endenum
    ; D7: the object.
    link a6,#0
    movem.l d6-d7,-[a7]
    moveq #1,d7
    bra TestIfDone
    NextObject:
    clr.w [a7]
    move.w d7,-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallNearest DrawTitleObject
    addq.l #6,a7
    addq.w #1,d7
    TestIfDone:
    cmp.w #3,d7
    blt NextObject
    ReturnGem SAVED_D7
.endproc

;; Finds the name at the end of a path.
;;
;; Up to TOS 1.04, the search starts at the character behind the final 0. When that is a `\` or `:`, the answer is
;; wrong.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = the address behind the last `\` or `:`, or the path's own
;; Uses: d1-d2, a0-a2
.proc FindFileName
    .enum Frame
        PATH = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    FindEnd:
    tst.b [a5]+
    bne FindEnd
    .if TOS_VERSION < $106
    bra TestIfStart
    .endif
    GoBack:
    subq.l #1,a5
    TestIfStart:
    cmpa.l [Frame::PATH,a6],a5
    bcs Found
    cmpi.b #BACKSLASH,[a5]
    beq Found
    cmpi.b #':',[a5]
    bne GoBack
    Found:
    addq.l #1,a5
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Finds a variable in the AES's environment: the AES's `shel_envrn`. An environment is a row of texts that ends with an
;; empty one. The search ends only where another 0 follows that one's: when what is behind the environment isn't 0, it
;; reads on.
;;
;; The last character isn't really compared: `cmpm` steps past one that is different, and the name is at its end then.
;; So `PATHS=...` is also found as `PATH=`, and the text from there on starts with the `=`. When a text ends before the
;; name's last character, the text after it isn't looked at. When it ends just there, such as `PATH` without the `=`,
;; the answer is the text after it.
;; In: a7 = the stack, with the return address, the address for the answer, which is the address behind the name or 0,
;;   and the address of the name with its `=`
;; Uses: d0-d2, a0-a2
.proc FindVariable
    .enum Frame
        ANSWER = 8
        NAME = $C
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::ANSWER,a6],a5
    movea.l [GemEnvironment],a4
    bra TestIfEnd
    TestName:
    movea.l [Frame::NAME,a6],a3
    NextCharacter:
    tst.b [a3]
    beq TestIfSame
    cmpm.b [a3]+,[a4]+
    beq NextCharacter
    TestIfSame:
    tst.b [a3]
    bne SkipRest
    move.l a4,[a5]
    bra Return
    bra TestIfEnd
    SkipRest:
    tst.b [a4]+
    bne SkipRest
    TestIfEnd:
    tst.b [a4]
    bne TestName
    tst.b [1,a4]
    bne TestName
    clr.l [a5]
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Joins one of the folders of the environment's `PATH=` with a file's name. The folders are separated by `;` or `,`.
;; In: a7 = the stack, with the return address, the folder's number, a word, the address for the path, and that of the
;;   name
;; Out: d0 = the next folder's number, or 0 when there is none with this number
;; Uses: d1-d2, a0-a2
.proc FindPathEntry
    .enum Frame
        LOCALS = -6
        WAS_CHANGED = -6
        FOLDERS = -4
        NUMBER = 8
        ANSWER = $A
        NAME = $E
    .endenum
    ; D6: the count. D7: the character.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    clr.w [Frame::WAS_CHANGED,a6]
    movea.l [Frame::ANSWER,a6],a5
    movea.l [Frame::NAME,a6],a4
    move.l #PathVariable,[a7]
    pea [Frame::FOLDERS,a6]
    CallNearest FindVariable
    addq.l #4,a7
    tst.l [Frame::FOLDERS,a6]
    bne TestIfEmpty
    clr.w d0
    bra.w Return
    TestIfEmpty:
    movea.l [Frame::FOLDERS,a6],a3

    ; An empty `PATH=` can be followed by a text with the folders, as in the environment that TOS makes itself. When
    ; there is no `=` in it, the 0 between them is changed to a `;` until the end of this routine, so that the text
    ; counts as the second folder.
    tst.b [a3]
    bne SkipFolders
    bra NextCharacter
    TestIfVariable:
    cmpi.b #'=',[a3]
    bne NextCharacter
    clr.w d0
    bra.w Return
    NextCharacter:
    addq.l #1,a3
    movea.l a3,a0
    tst.b [a0]
    bne TestIfVariable
    move.w #1,[Frame::WAS_CHANGED,a6]
    movea.l [Frame::FOLDERS,a6],a3
    move.b #';',[a3]
    SkipFolders:
    move.b [a3],d7
    move.w [Frame::NUMBER,a6],d6
    bra TestIfThere
    SkipCharacter:
    move.b [a3]+,d7
    beq FolderSkipped
    cmp.b #';',d7
    beq FolderSkipped
    cmp.b #',',d7
    bne SkipCharacter
    FolderSkipped:
    subq.w #1,d6
    TestIfThere:
    tst.w d6
    bgt SkipCharacter
    tst.b d7
    bne CopyFolder
    tst.w [Frame::WAS_CHANGED,a6]
    beq NoFolder
    movea.l [Frame::FOLDERS,a6],a0
    clr.b [a0]
    NoFolder:
    clr.w d0
    bra Return
    CopyFolder:
    bra TestIfCopied
    CopyCharacter:
    move.b [a3]+,d7
    move.b d7,[a5]+
    TestIfCopied:
    tst.b [a3]
    beq TestBackslash
    cmpi.b #';',[a3]
    beq TestBackslash
    cmpi.b #',',[a3]
    bne CopyCharacter

    ; For an empty folder D7 is a separator, the one in front or for the first folder the one behind, so its path is
    ; that of the drive's root.
    TestBackslash:
    cmp.b #BACKSLASH,d7
    beq AddName
    cmp.b #':',d7
    beq AddName
    move.b #BACKSLASH,[a5]+
    AddName:
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem CopyText
    addq.l #4,a7
    tst.w [Frame::WAS_CHANGED,a6]
    beq TellNext
    movea.l [Frame::FOLDERS,a6],a0
    clr.b [a0]
    TellNext:
    move.w [Frame::NUMBER,a6],d0
    addq.w #1,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Looks for the file <SearchedPath>.
;; In: a7 = the stack, with the return address, and the address of a routine that is first called with the path's
;;   address on the stack, or 0
;; Out: d0 = 1 when the file is there, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc TryFile
    .enum Frame
        ROUTINE = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::ROUTINE,a6],a5
    move.l a5,d0
    beq LookForIt
    move.l [SearchedPath],[a7]
    jsr [a5]
    LookForIt:
    move.w #ALL_READABLE_FILES,[a7]
    move.l [SearchedPath],-[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Looks for a file in the program's folder, then at the given path, and then in the folders of the environment's
;; `PATH=`: the AES's `shel_find`.
;; In: a7 = the stack, with the return address, the address of the path, in whose place the one of the file is put, and
;;   the address of a routine for each path, or 0
;; Out: d0 = 1 when it is found, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc FindProgramFile
    .enum Frame
        LOCALS = -$12
        OLD_TRANSFER = -$12
        NAME = -$E
        PATH = 8
        ROUTINE = $C
    .endenum
    ; D5: whether it is found. D6: the number. D7: the path.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    clr.w d5
    move.l [Frame::PATH,a6],d7
    movea.l [Frame::ROUTINE,a6],a5
    move.w #GEMDOS_FGETDTA,[a7]
    CallGem AskGemdos
    move.l d0,[Frame::OLD_TRANSFER,a6]
    move.l #GemData + GemMemory::SEARCH,[a7]
    CallGem CallFsetdta
    move.l d7,[a7]
    CallNear FindFileName
    movea.l d0,a4
    pea [Frame::NAME,a6]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    move.l [ProgramPath],[a7]
    CallNear FindFileName
    movea.l d0,a4
    move.l a4,d0
    sub.l [ProgramPath],d0
    move.w d0,d6
    lea [Frame::NAME,a6],a4
    tst.w d6
    beq TestIfFound
    move.w d6,[a7]
    move.l [ProgramPath],-[a7]
    move.l [SearchedPath],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.l a4,[a7]
    move.w d6,d0
    ext.l d0
    add.l [SearchedPath],d0
    move.l d0,-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l a5,[a7]
    CallNear TryFile
    move.w d0,d5
    TestIfFound:
    tst.w d5
    bne TakePath
    clr.w d6
    move.l [SearchedPath],[a7]
    move.l d7,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    TryIt:
    move.l a5,[a7]
    CallNear TryFile
    move.w d0,d5
    tst.w d5
    bne TestIfMore
    move.l a4,[a7]
    move.l [SearchedPath],-[a7]
    move.w d6,-[a7]
    CallNear FindPathEntry
    addq.l #6,a7
    move.w d0,d6
    TestIfMore:
    tst.w d6
    beq TakePath
    tst.w d5
    beq TryIt
    TakePath:
    tst.w d5
    beq EndSearch
    move.l d7,[a7]
    move.l [SearchedPath],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    EndSearch:
    move.l [Frame::OLD_TRANSFER,a6],[a7]
    CallGem CallFsetdta
    move.w d5,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Runs the Desktop and the programs by turns, until GEM ends or the resolution changes.
;; Uses: d0-d2, a0-a2
.proc RunShell
    .enum Frame
        LOCALS = -$E
        PROCESS = -$E
        NAME = -8
        IS_DONE = -4
        RESOLUTION = -2
    .endenum
    ; D7: what <RunDesktop> has answered.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    movea.l #GemData,a5
    move.l [TitleTree],d6
    clr.w [Frame::IS_DONE,a6]
    Next:
    clr.w [ClickWaiters]
    tst.w [ChangesResolution]
    bne.w Return
    move.w [InGraphics],d0
    cmp.w [WantsGraphics],d0
    beq SetGraphics
    tst.w [InGraphics]
    beq ToGraphics
    CallNear SwitchToText
    bra SetGraphics
    ToGraphics:
    CallNear SwitchToGraphics
    SetGraphics:
    move.w [WantsGraphics],[InGraphics]
    tst.w [InGraphics]
    beq TestCartridge
    CallGem StartWindows
    CallGem ForceMouse
    TestCartridge:
    tst.w [FromCartridge]
    beq TestIfDesktop

    ; A program of the cartridge: its command line gets its length for the call, and an empty text after it.
    move.l a5,[a7]
    addi.l #GemMemory::COMMAND + 1,[a7]
    CallGem MeasureText
    move.b d0,[GemMemory::COMMAND,a5]
    move.w #1,[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallNear DrawTitleObject
    addq.l #6,a7
    clr.w [RunsProgram]
    move.w #1,[WantsGraphics]
    move.l [ProgramCommand],[a7]
    move.l [ProgramPath],-[a7]
    CallNear FindFileName
    addq.l #4,a7
    move.l d0,-[a7]
    CallGem RunCartridgeProgram
    addq.l #4,a7
    clr.b [GemMemory::COMMAND,a5]
    clr.w [FromCartridge]
    .if TOS_VERSION >= $200
    bra.w TestIfLast
    .else
    bra.w TestIfDone
    .endif
    TestIfDesktop:
    tst.w [RunsProgram]
    .if TOS_VERSION >= $200
    bne.w RunIt
    .else
    bne RunIt
    .endif

    ; No program is chosen, so the Desktop runs.
    .if TOS_VERSION >= $200
    CallGem RunNewDesktop
    .else
    CallGem RunDesktop
    .endif
    move.w d0,d7

    ; On a screen with colors, what is behind the windows becomes green.
    move.w #GET_RESOLUTION_CALL,[a7]
    CallGem AskXbios
    move.w d0,[Frame::RESOLUTION,a6]
    cmpi.w #HIGH_RESOLUTION,[Frame::RESOLUTION,a6]
    .if TOS_VERSION >= $200
    beq SetWhite
    cmpi.w #TT_HIGH_RESOLUTION,[Frame::RESOLUTION,a6]
    beq SetWhite
    .else
    beq TestIfEnds
    .endif
    .if TOS_VERSION >= $200
    movea.l [TitleTree],a0
    adda.l #ScreenObject::DETAILS,a0
    move.l #GREEN_DESKTOP,[a0]
    bra TestIfEnds
    SetWhite:
    movea.l [TitleTree],a0
    adda.l #ScreenObject::DETAILS,a0
    move.l #WHITE_DESKTOP,[a0]
    .else
    cmpi.w #4,[Frame::RESOLUTION,a6]
    beq TestIfEnds
    movea.l [TitleTree],a0
    adda.l #ScreenObject::DETAILS,a0
    move.l #$1173,[a0]
    .endif
    TestIfEnds:
    tst.w d7
    bne DesktopDone

    ; When GEM is to start again, in another resolution, no program is left behind.
    move.w #1,[Frame::IS_DONE,a6]
    move.l #NoCommandLine,[a7]
    move.l #NoProgram,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    CallNear SetProgramToRun
    adda.w #10,a7
    CallNear SwitchToText
    DesktopDone:
    .if TOS_VERSION >= $200
    bra.w TestIfLast
    .else
    bra.w TestIfDone
    .endif

    ; A program: its name goes to the top and becomes the process's name.
    RunIt:
    move.l [ProgramPath],[a7]
    CallNear FindFileName
    move.l d0,[Frame::NAME,a6]
    move.w #1,[a7]
    clr.w -[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear DrawTitleObject
    addq.l #6,a7
    clr.w [RunsProgram]
    move.w #1,[WantsGraphics]
    move.l [Frame::NAME,a6],[a7]
    move.l [CurrentProcess],-[a7]
    CallGem SetProcessName
    addq.l #4,a7
    move.l [CurrentProcess],[Frame::PROCESS,a6]
    move.l [ProgramCommand],[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallGem RunProgramNow
    addq.l #6,a7
    move.l #NoProcessName,[a7]
    move.l [Frame::PROCESS,a6],-[a7]
    CallGem SetProcessName
    addq.l #4,a7

    ; After a program with graphics, the windows start anew. An error of GEMDOS that kept it from running is shown.
    tst.w [InGraphics]
    beq TestIfDone
    CallGem ResetWindows
    tst.w [GemdosFailed]
    beq TestIfDone
    cmpi.w #-32,[GemdosAnswer]
    bge TestIfDone
    move.w [GemdosAnswer],d0
    not.w d0
    move.w d0,[a7]
    addi.w #-30,[a7]
    CallGem ShowGemdosError
    TestIfDone:
    .if TOS_VERSION >= $200
    move.l [Frame::PROCESS,a6],d0
    move.l d0,[MouseOwner]
    move.l d0,[AreaOwner]
    move.l d0,[KeyboardOwner]
    TestIfLast:
    .endif
    tst.w [Frame::IS_DONE,a6]
    beq.w Next
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc
