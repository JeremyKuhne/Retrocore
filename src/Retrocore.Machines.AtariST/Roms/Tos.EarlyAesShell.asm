; retrocore: style=strict
;; TOS 1.00 AND 1.02: STARTING PROGRAMS
;;
;; What starts the Desktop and the programs one after the other, with their paths and command lines. Tos.AesShell.asm
;; has the later versions'. Tos.asm describes the system as a whole.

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

.if TOS_VERSION < $102

;; Sets the program that runs when this one ends, or runs one at once: the AES's `shel_write`.
;; In: a7 = the stack, with the return address, not 0 to run it or 0 to return to the Desktop, not 0 when it uses GEM,
;;   and 0 to run it at once, all three words, and the addresses of its path and its command line, 128 bytes each
;; Out: d0 = 1, or 0 when a program to run at once isn't found
;; Uses: d1-d2, a0-a2
.proc SetProgramToRun
    .enum Frame
        RUNS = 8
        GRAPHICS = $A
        WAITS = $C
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
    tst.w [Frame::WAITS,a6]
    beq RunAtOnce
    move.w [Frame::RUNS,a6],[RunsProgram]
    clr.w [StartsGraphics]
    clr.w [ProgramNameHidden]
    tst.w [Frame::GRAPHICS,a6]
    bne SetWantsGraphics
    clr.w d0
    bra SetGraphics
    SetWantsGraphics:
    moveq #1,d0
    SetGraphics:
    move.w d0,[WantsGraphics]
    bra AnswerYes
    RunAtOnce:
    CallGem CapitalizeCommand
    clr.l [a7]
    move.l [ProgramPath],-[a7]
    CallGem FindProgramFile
    addq.l #4,a7
    tst.w d0
    beq NotFound
    move.w #1,[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallGem DrawTitleObject
    addq.l #6,a7
    move.l [ProgramCommand],[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallGem RunProgramNow
    addq.l #6,a7
    bra AnswerYes
    NotFound:
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

.else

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
    clr.w [StartsGraphics]
    clr.w [ProgramNameHidden]
    tst.w [Frame::GRAPHICS,a6]
    bne SetWantsGraphics
    clr.w d0
    bra SetGraphics
    SetWantsGraphics:
    moveq #1,d0
    SetGraphics:
    move.w d0,[WantsGraphics]
    moveq #1,d0
    ReturnGem 0
.endproc

.endif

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
    .if TOS_VERSION < $102
    CallGem ForceMouse
    .endif
    move.l [BusyShape],[a7]
    .if TOS_VERSION >= $102
    CallGem SetMouseShape
    .endif
    .if TOS_VERSION < $102
    CallGem SetMouseShape
    .else
    CallGem ForceMouse
    .endif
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
    .if TOS_VERSION < $102
    CallGem HideGemMouse
    .else
    CallGem HideMouse, HideMouse3
    .endif
    CallGem FreeMenuSave
    clr.w [a7]
    CallGem SetScreenKind
    moveq #1,d0
    ReturnGem 0
.endproc

;; Puts a text into the line at the top of the screen and draws objects of <TitleTree>. Without graphics, or while
;; <ProgramNameHidden> is set, it does nothing.
;; In: a7 = the stack, with the return address, the text's address, the object to draw, and how many levels below it,
;;   two words
;; Uses: d0-d2, a0-a2
.proc DrawTitleObject
    .enum Frame
        TREE = -4
        TEXT = 8
        OBJECT = $C
        DEPTH = $E
    .endenum
    link a6,#-8
    tst.w [InGraphics]
    beq Return
    tst.w [ProgramNameHidden]
    bne Return
    move.l [TitleTree],[Frame::TREE,a6]
    move.l #ScreenArea,[a7]
    CallGem SetDrawingArea
    movea.l [TitleDetails],a0
    move.l [Frame::TEXT,a6],[a0]
    .if TOS_VERSION < $102
    move.w [Frame::DEPTH,a6],[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    .else
    move.l [Frame::OBJECT,a6],-[a7]
    .endif
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjects
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    Return:
    ReturnGem 0
.endproc

;; Draws the line at the top with a text, its box included, but not what is behind the windows. <RunShell> has
;; <FindProgramFile> call it for a program that was found.
;; In: a7 = the stack, with the return address and the text's address
;; Uses: d0-d2, a0-a2
.proc DrawTitleText
    .enum Frame
        LOCALS = -6
        OBJECT = -2
        TEXT = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w #1,[Frame::OBJECT,a6]
    bra TestIfDone
    NextObject:
    clr.w [a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem DrawTitleObject
    addq.l #6,a7
    addq.w #1,[Frame::OBJECT,a6]
    TestIfDone:
    cmpi.w #3,[Frame::OBJECT,a6]
    blt NextObject
    ReturnGem 0
.endproc

;; Finds the name at the end of a path.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = the address behind the last `\` or `:`, or the path's own
;; Uses: d1-d2, a0-a2
.proc FindFileName
    .enum Frame
        PATH = 8
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    move.l a5,[a7]
    CallGem MeasureText
    ext.l d0
    movea.l d0,a4
    move.l a5,d0
    adda.l d0,a4
    bra TestCharacter
    StepBack:
    subq.l #1,a4
    TestCharacter:
    cmpa.l a5,a4
    bcs Found
    cmpi.b #'\',[a4]
    beq Found
    cmpi.b #':',[a4]
    bne StepBack
    Found:
    addq.l #1,a4
    move.l a4,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Finds a variable in the AES's environment: the AES's `shel_envrn`.
;;
;; It looks only at the environment's first 50 bytes. It copies them to <PathEndText> and makes the sixth byte a `;`:
;; when TOS starts GEM, that is the 0 between an empty `PATH=` and a text with the folders, which so becomes the
;; variable's. Every character is compared with the name's first one, so that the name is also found inside a text. The
;; name can't have more than 15 characters.
;; In: a7 = the stack, with the return address, the address for the answer, which is the address behind the name in the
;;   copy, or 0, and the address of the name with its `=`
;; Uses: d0-d2, a0-a2
.proc FindVariable
    .enum Frame
        NAME_COPY = -$2E
        CANDIDATE = -$1E
        CHARACTER = -$E
        IS_INSIDE = -$C
        LENGTH = -$A
        CANDIDATE_ADDRESS = -8
        PLACE = -4
        ANSWER = 8
        NAME = $C
    .endenum
    link a6,#-$2E
    movem.l d6-d7,-[a7]
    move.l [Frame::NAME,a6],d7
    move.l d7,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME_COPY,[a7]
    CallGem CopyText
    addq.l #4,a7
    move.w d0,[Frame::LENGTH,a6]
    subq.w #1,[Frame::LENGTH,a6]
    lea [Frame::CANDIDATE,a6],a0
    move.l a0,[Frame::CANDIDATE_ADDRESS,a6]
    movea.l a6,a0
    movea.w [Frame::LENGTH,a6],a1
    adda.l a1,a0
    clr.b [Frame::CANDIDATE,a0]
    move.w #50,[a7]
    move.l [GemEnvironment],-[a7]
    move.l #PathEndText,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.b #';',[PathEndText + 5]
    move.l #PathEndText,[Frame::PLACE,a6]
    clr.w [Frame::IS_INSIDE,a6]
    NextCharacter:
    movea.l [Frame::PLACE,a6],a0
    move.b [a0],[Frame::CHARACTER,a6]
    addq.l #1,[Frame::PLACE,a6]

    ; The 0 of another text doesn't end the search, only one that follows a 0 does: $FF takes its place.
    tst.w [Frame::IS_INSIDE,a6]
    beq CompareFirst
    tst.b [Frame::CHARACTER,a6]
    bne CompareFirst
    clr.w [Frame::IS_INSIDE,a6]
    move.b #$FF,[Frame::CHARACTER,a6]
    bra TestIfEnd
    CompareFirst:
    move.b [Frame::NAME_COPY,a6],d0
    ext.w d0
    cmp.b [Frame::CHARACTER,a6],d0
    bne SkipText
    move.w [Frame::LENGTH,a6],[a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::CANDIDATE,[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.l a6,[a7]
    addi.l #Frame::NAME_COPY + 1,[a7]
    move.l a6,-[a7]
    addi.l #Frame::CANDIDATE,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq OtherText
    move.w [Frame::LENGTH,a6],d0
    ext.l d0
    add.l d0,[Frame::PLACE,a6]
    bra SearchDone
    OtherText:
    bra TestIfEnd
    SkipText:
    move.w #1,[Frame::IS_INSIDE,a6]
    TestIfEnd:
    tst.b [Frame::CHARACTER,a6]
    bne NextCharacter
    SearchDone:
    tst.b [Frame::CHARACTER,a6]
    bne SetAnswer
    clr.l [Frame::PLACE,a6]
    SetAnswer:
    movea.l [Frame::ANSWER,a6],a0
    move.l [Frame::PLACE,a6],[a0]
    ReturnGem SAVED_D7
.endproc

;; Joins one of the folders of the environment's `PATH=` with a file's name. The folders are separated by `;`.
;; In: a7 = the stack, with the return address, the folder's number, a word, the address for the path, and that of the
;;   name
;; Out: d0 = the next folder's number, or 0 when there is none with this number
;; Uses: d1-d2, a0-a2
.proc FindPathEntry
    .enum Frame
        LOCALS = -4
        FOLDERS = -4
        NUMBER = 8
        ANSWER = $A
        NAME = $E
    .endenum
    ; D5: how many folders are left to skip. D6: the last character that was copied. D7: the character.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a5,-[a7]
    movea.l [Frame::NAME,a6],a5
    clr.w [a7]
    CallGem FindSystemText
    move.l d0,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FOLDERS,[a7]
    CallGem FindVariable
    addq.l #4,a7
    tst.l [Frame::FOLDERS,a6]
    bne FindFolder
    clr.w d0
    bra.w Return
    FindFolder:
    move.w [Frame::NUMBER,a6],d5
    move.b #';',d7
    bra TestIfFound
    SkipFolder:
    bra TestCharacter
    SkipCharacter:
    addq.l #1,[Frame::FOLDERS,a6]
    cmp.b #';',d7
    beq FolderDone
    TestCharacter:
    movea.l [Frame::FOLDERS,a6],a0
    move.b [a0],d7
    bne SkipCharacter
    FolderDone:
    subq.w #1,d5
    TestIfFound:
    tst.w d5
    bne SkipFolder
    tst.b d7
    bne CopyFolder
    clr.w d0
    bra Return
    CopyFolder:
    bra TestLetter
    NextLetter:
    cmp.b #';',d7
    beq FolderEnds
    movea.l [Frame::ANSWER,a6],a0
    move.b d7,[a0]
    addq.l #1,[Frame::ANSWER,a6]
    move.b d7,d6
    addq.l #1,[Frame::FOLDERS,a6]
    bra TestLetter
    FolderEnds:
    bra AddName
    TestLetter:
    movea.l [Frame::FOLDERS,a6],a0
    move.b [a0],d7
    bne NextLetter
    AddName:
    cmp.b #BACKSLASH,d6
    beq CopyName
    cmp.b #':',d6
    beq CopyName
    movea.l [Frame::ANSWER,a6],a0
    move.b #BACKSLASH,[a0]
    addq.l #1,[Frame::ANSWER,a6]
    CopyName:
    move.l a5,[a7]
    move.l [Frame::ANSWER,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.w [Frame::NUMBER,a6],d0
    addq.w #1,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Looks for a file at the given path, then with a `\` in front of it, in the current drive's root, and then in the
;; folders of the environment's `PATH=`: the AES's `shel_find`.
;; In: a7 = the stack, with the return address, the address of the path, in whose place the one of the file is put, and
;;   the address of a routine that is called with the path that was found, or 0
;; Out: d0 = 1 when it is found, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc FindProgramFile
    .enum Frame
        LOCALS = -$1A
        NAME_COPY = -$16
        FILE_NAME = -8
        TRIES_ROOT = -4
        FOLDER = -2
        PATH = 8
        ROUTINE = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l #GemData + GemMemory::SEARCH,[a7]
    CallGem CallFsetdta
    move.l [Frame::PATH,a6],[a7]
    move.l [SearchedPath],-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l #GemData + GemMemory::SEARCH_PATH,[a7]
    CallGem FindFileName
    move.l d0,[Frame::FILE_NAME,a6]
    move.l a6,[a7]
    addi.l #Frame::NAME_COPY,[a7]
    move.l [Frame::FILE_NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    clr.w [Frame::FOLDER,a6]
    move.w #1,[Frame::TRIES_ROOT,a6]
    TryPath:
    move.w #5,[a7]
    move.l [SearchedPath],-[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    tst.w [GemdosFailed]
    beq.w EndSearch
    cmpi.w #2,[GemdosAnswer]
    beq IsMissing
    cmpi.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    beq IsMissing
    cmpi.w #3,[GemdosAnswer]
    bne EndSearch
    IsMissing:
    tst.w [Frame::TRIES_ROOT,a6]
    beq TakeNextFolder
    move.b #'\',[PathEndText]
    clr.b [PathEndText + 1]
    move.l #PathEndText,[a7]
    move.l [SearchedPath],-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.l #PathEndText,[a7]
    move.l [SearchedPath],-[a7]
    CallGem CopyText
    addq.l #4,a7
    clr.w [Frame::TRIES_ROOT,a6]
    move.w #1,[Frame::FOLDER,a6]
    bra NextPathReady
    TakeNextFolder:
    move.l a6,[a7]
    addi.l #Frame::NAME_COPY,[a7]
    move.l [SearchedPath],-[a7]
    move.w [Frame::FOLDER,a6],-[a7]
    CallGem FindPathEntry
    addq.l #6,a7
    move.w d0,[Frame::FOLDER,a6]
    move.w #1,[GemdosFailed]
    NextPathReady:
    bra TestIfMore
    EndSearch:
    clr.w [Frame::FOLDER,a6]
    TestIfMore:
    tst.w [GemdosFailed]
    beq SearchDone
    tst.w [Frame::FOLDER,a6]
    bne.w TryPath
    SearchDone:
    tst.w [GemdosFailed]
    bne TellIfFound
    move.l [SearchedPath],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    tst.l [Frame::ROUTINE,a6]
    beq TellIfFound
    move.l [SearchedPath],-[a7]
    movea.l [Frame::ROUTINE,a6],a0
    jsr [a0]
    addq.l #4,a7
    TellIfFound:
    tst.w [GemdosFailed]
    beq AnswerYes
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

.if TOS_VERSION < $102

;; Makes all letters of the command line capital letters.
;; Uses: d0-d2, a0-a2
.proc CapitalizeCommand
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l #GemData,a5
    move.b [GemMemory::COMMAND,a5],d7
    ext.w d7
    bra TestIfDone
    NextLetter:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    move.l a0,-[a7]
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    move.b [GemMemory::COMMAND,a0],d0
    ext.w d0
    move.w d0,-[a7]
    CallGem ToCapital
    addq.l #2,a7
    movea.l [a7]+,a0
    move.b d0,[GemMemory::COMMAND,a0]
    subq.w #1,d7
    TestIfDone:
    tst.w d7
    bgt NextLetter
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

.endif

;; Runs the Desktop and the programs by turns, until GEM ends or the resolution changes.
;; Uses: d0-d2, a0-a2
.proc RunShell
    .enum Frame
        LOCALS = -$A
        RESOLUTION = -$A
        ERROR = -8
        GOES_ON = -6
        TRIES_AGAIN = -4
    .endenum
    ; D7: the tree <TITLE_TREE>.
    .if TOS_VERSION < $102
    link a6,#-8
    .else
    link a6,#Frame::LOCALS
    .endif
    movem.l d6-d7/a5,-[a7]
    movea.l #GemData,a5
    move.l [TitleTree],d7
    movea.l d7,a0
    adda.l #2 * ScreenObject::SIZE + ScreenObject::DETAILS,a0
    move.l [a0],[TitleDetails]
    moveq #1,d0
    move.w d0,[WantsGraphics]
    move.w d0,[InGraphics]
    moveq #1,d0
    move.w d0,[StartsGraphics]
    move.w d0,[RunsProgram]
    move.w #1,[ProgramNameHidden]
    clr.w [Frame::ERROR,a6]
    NextRun:
    clr.w [StartedGraphics]
    tst.w [StartsGraphics]
    beq ChooseScreen
    moveq #1,d0
    move.w d0,[WantsGraphics]
    move.w d0,[StartedGraphics]
    ChooseScreen:
    move.w #1,[StartsGraphics]
    move.w [WantsGraphics],d0
    cmp.w [InGraphics],d0
    beq ScreenDone
    move.w [WantsGraphics],[InGraphics]
    tst.w [InGraphics]
    beq ToText
    CallGem SwitchToGraphics
    bra ScreenDone
    ToText:
    CallGem SwitchToText
    ScreenDone:
    tst.w [InGraphics]
    beq TestCartridge
    CallGem StartWindows
    CallGem ForceMouse
    TestCartridge:
    .if TOS_VERSION >= $102
    tst.w [FromCartridge]
    beq TestIfDesktop
    .endif

    ; A program of the cartridge: its command line gets its length for the call, and an empty text after it.
    .if TOS_VERSION < $102
    cmpi.b #COMMAND_FROM_CARTRIDGE,[GemMemory::COMMAND,a5]
    bne NotFromCartridge
    .endif
    move.l a5,[a7]
    addi.l #GemMemory::COMMAND + 1,[a7]
    CallGem MeasureText
    move.b d0,[GemMemory::COMMAND,a5]
    move.w #1,[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallGem DrawTitleObject
    addq.l #6,a7
    move.l [ProgramCommand],[a7]
    move.l [ProgramPath],-[a7]
    CallGem RunCartridgeProgram
    addq.l #4,a7
    clr.b [GemMemory::COMMAND,a5]
    .if TOS_VERSION >= $102
    clr.w [FromCartridge]
    .endif
    move.w #1,[ProgramNameHidden]
    .if TOS_VERSION >= $102
    bra.w TestIfRunsAgain
    .endif
    TestIfDesktop:
    .if TOS_VERSION < $102
    NotFromCartridge:
    CallGem CapitalizeCommand
    .endif
    tst.w [ProgramNameHidden]
    beq RunChosen

    ; No program is chosen, so the Desktop runs.
    CallGem TakeDesktopMemory
    CallGem RunDesktop
    move.w d0,[Frame::GOES_ON,a6]
    .if TOS_VERSION >= $102
    clr.w [ClickWaiters]
    .endif
    CallGem FreeDesktopMemory

    ; On a screen with colors, what is behind the windows becomes green.
    move.w #GET_RESOLUTION_CALL,[a7]
    CallGem AskXbios
    .if TOS_VERSION < $102
    cmp.w #2,d0
    .else
    move.w d0,[Frame::RESOLUTION,a6]
    cmpi.w #2,[Frame::RESOLUTION,a6]
    beq TestIfEnds
    cmpi.w #4,[Frame::RESOLUTION,a6]
    .endif
    beq TestIfEnds
    movea.l [TitleTree],a0
    adda.l #ScreenObject::DETAILS,a0
    move.l #GREEN_DESKTOP,[a0]
    TestIfEnds:
    tst.w [Frame::GOES_ON,a6]
    beq EndGem
    clr.w [ProgramNameHidden]
    bra DesktopDone
    EndGem:
    ; When GEM is to start again, in another resolution, no program is left behind.
    clr.w [RunsProgram]
    DesktopDone:
    bra.w TestIfRunsAgain
    RunChosen:
    CallGem RunBuiltInProgram
    tst.w d0
    beq RunIt
    move.w #1,[ProgramNameHidden]
    bra.w TestIfRunsAgain
    RunIt:
    move.w #1,[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallGem DrawTitleObject
    addq.l #6,a7
    move.w #1,[ProgramNameHidden]
    TestError:
    tst.w [Frame::ERROR,a6]
    beq FindIt
    move.w [Frame::ERROR,a6],[a7]
    CallGem ShowGemdosError
    move.w d0,[Frame::GOES_ON,a6]
    clr.w [Frame::ERROR,a6]
    bra TestIfAgain
    FindIt:
    ; A program: its name goes to the top and becomes the process's name.
    clr.w [Frame::TRIES_AGAIN,a6]
    move.l #DrawTitleText,[a7]
    move.l [ProgramPath],-[a7]
    CallGem FindProgramFile
    addq.l #4,a7
    tst.w d0
    beq NotFound
    move.l a5,[a7]
    addi.l #GemMemory::PROGRAM,[a7]
    CallGem FindFileName
    move.l d0,[a7]
    move.l [CurrentProcess],-[a7]
    CallGem SetProcessName
    addq.l #4,a7
    move.l [ProgramCommand],[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallGem RunProgramNow
    addq.l #6,a7

    ; An error of GEMDOS that kept the program from running is shown, but only with graphics.
    tst.w [InGraphics]
    beq ProgramDone
    tst.w [GemdosFailed]
    beq ProgramDone
    cmpi.w #-32,[GemdosAnswer]
    bge ProgramDone
    move.w [GemdosAnswer],d0
    not.w d0
    add.w #-30 & $FFFF,d0
    move.w d0,[Frame::ERROR,a6]
    ProgramDone:
    bra TestIfAgain
    NotFound:
    move.w #2,[Frame::ERROR,a6]
    TestIfAgain:
    tst.w [Frame::TRIES_AGAIN,a6]
    bne.w TestError
    tst.w [Frame::ERROR,a6]
    bne.w TestError
    TestIfRunsAgain:
    tst.w [RunsProgram]
    bne.w NextRun
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Runs what the Desktop does as if it were a program of its own: showing, printing, and formatting and copying disks.
;; The length of the command line, which no real one has, tells which. The line at the top shows what it does, except
;; when it shows a file.
;; Out: d0 = 1, or 0 when it is a real program
;; Uses: d1-d2, a0-a2
.proc RunBuiltInProgram
    .enum Frame
        ANSWER = -2
    .endenum
    link a6,#-2
    movem.l d7/a5,-[a7]
    move.w #1,[Frame::ANSWER,a6]
    movea.l #GemData + GemMemory::COMMAND + 1,a5
    move.b [GemData + GemMemory::COMMAND],d0
    ext.w d0
    and.w #$FF,d0
    bra.w ChooseWhat
    ShowIt:
    move.l a5,[a7]
    CallGem ShowFile
    bra.w Return
    PrintIt:
    move.l [ProgramPath],[a7]
    move.l #PrintingText,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [ProgramPath],[a7]
    move.l a5,-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.w #1,[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallGem DrawTitleObject
    addq.l #6,a7
    move.l a5,[a7]
    CallGem PrintFile
    bra Return
    FormatIt:
    move.w #1,[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallGem DrawTitleObject
    addq.l #6,a7
    move.l [ProgramPath],[a7]
    move.l a5,-[a7]
    CallGem FormatWholeDisk
    addq.l #4,a7
    bra Return
    CopyIt:
    move.w #1,[a7]
    clr.w -[a7]
    move.l [ProgramPath],-[a7]
    CallGem DrawTitleObject
    addq.l #6,a7
    move.l [ProgramPath],[a7]
    move.l a5,-[a7]
    CallGem CopyWholeDisk
    addq.l #4,a7
    bra Return
    IsProgram:
    clr.w [Frame::ANSWER,a6]
    bra Return
    ChooseWhat:
    cmp.w #COPY_A_DISK,d0
    beq CopyIt
    cmp.w #FORMAT_A_DISK,d0
    beq FormatIt
    cmp.w #PRINT_A_FILE,d0
    beq.w PrintIt
    cmp.w #SHOW_A_FILE,d0
    beq.w ShowIt
    bra IsProgram
    Return:
    move.w [Frame::ANSWER,a6],d0
    ReturnGem SAVED_A5
.endproc
