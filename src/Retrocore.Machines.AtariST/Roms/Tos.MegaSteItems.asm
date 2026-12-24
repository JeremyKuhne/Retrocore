; retrocore: style=strict
;; TOS 2.05 AND 2.06: HOW THE DESKTOP FINDS PROGRAMS AND ICONS
;;
;; The records of the installed programs and of the desktop's icons, and what is shared by the rest: the pointer, the
;; screen for text, clipping and clicks on items. Tos.asm describes the system as a whole.

;; Has another resolution set the next time the shell runs something, and starts the Desktop again with it.
;; In: a7 = the stack, with the return address, the resolution, a word
;; Out: d0 = 1, or 0 when it is the one that is set
.proc SetNextResolution
    .enum Frame
        RESOLUTION = 8
    .endenum
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::RESOLUTION,a6],d7
    cmp.w [NextResolution],d7
    bne ChangeResolution
    clr.w d0
    bra Return
    ChangeResolution:
    move.w d7,[NextResolution]
    move.w d7,[ResolutionSetting]
    move.w #1,[ChangesResolution]
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Finds which icon the settings have for a file or a folder.
;; In: a7 = the stack, with the return address, the address of its name or path; its kind, <ProgramKind>, or -1 to look
;;   at the installed programs, the files without a program and the icons for files, a word; and the address for the
;;   shape of the icon, a word
;; Out: d0 = the address of the <InstalledProgram>, or 0
.proc FindIconFor
    .enum Frame
        NAME = 8
        KIND = $C
        SHAPE = $E
    .endenum
    ; A5: the name. A4: the address of the <InstalledProgram>.
    link a6,#0
    movem.l d7/a4-a5,-[a7]

    ; Without a record, the icon is the shape 4.
    movea.l [Frame::NAME,a6],a5
    movea.l [ProgramList],a4
    movea.l [Frame::SHAPE,a6],a0
    move.w #4,[a0]
    bra.w TestIfAll

    ; Is the kind asked for? Then the name has to fit the record's pattern.
    TestRecord:
    cmpi.w #-1,[Frame::KIND,a6]
    beq TestAny
    move.w [a4],d0
    cmp.w [Frame::KIND,a6],d0
    bne NotThisKind
    move.l a5,[a7]
    move.l a4,-[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq NotThisKind
    movea.l [Frame::SHAPE,a6],a0
    move.w [InstalledProgram::DOCUMENT_SHAPE,a4],[a0]
    bra Found
    NotThisKind:
    bra NextRecord

    ; Otherwise a record's own path gives the program's shape, and the pattern of a record for documents or for files'
    ; icons that of a document.
    TestAny:
    tst.w [a4]
    beq NextRecord
    move.l a5,[a7]
    move.l [InstalledProgram::PATH,a4],-[a7]
    CallNear IsSamePath
    addq.l #4,a7
    tst.w d0
    beq TestDocument
    movea.l [Frame::SHAPE,a6],a0
    move.w [InstalledProgram::SHAPE,a4],[a0]
    bra Found
    TestDocument:
    cmpi.w #ProgramKind::FILE_ICON,[a4]
    beq CompareDocument
    cmpi.w #ProgramKind::DOCUMENT,[a4]
    bne NextRecord
    CompareDocument:
    move.l a5,[a7]
    move.l a4,-[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    CallNear IsSamePath
    addq.l #4,a7
    tst.w d0
    beq NextRecord
    movea.l [Frame::SHAPE,a6],a0
    move.w [InstalledProgram::DOCUMENT_SHAPE,a4],[a0]
    bra Found
    NextRecord:
    movea.l [InstalledProgram::NEXT,a4],a4
    TestIfAll:
    move.l a4,d0
    bne.w TestRecord
    Found:
    move.l a4,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Takes an installed program from the list, and keeps its place for another one.
;; In: a7 = the stack, with the return address, the address of the <InstalledProgram>
.proc RemoveProgram
    .enum Frame
        PROGRAM = 8
    .endenum
    ; A5: the address of the <InstalledProgram>. A4: that of the one before.
    link a6,#0
    movem.l d7/a4-a5,-[a7]

    ; Take it out of the list.
    movea.l [Frame::PROGRAM,a6],a5
    cmpa.l [ProgramList],a5
    bne FindBefore
    move.l [InstalledProgram::NEXT,a5],[ProgramList]
    bra TakenOut
    FindBefore:
    movea.l [ProgramList],a4
    bra TestIfEnd
    TestNext:
    cmpa.l [InstalledProgram::NEXT,a4],a5
    bne GoOn
    move.l [InstalledProgram::NEXT,a5],[InstalledProgram::NEXT,a4]
    bra TakenOut
    GoOn:
    movea.l [InstalledProgram::NEXT,a4],a4
    TestIfEnd:
    move.l a4,d0
    bne TestNext

    ; Its path isn't needed any more, and its record is free.
    TakenOut:
    CallGem CollectPaths
    move.l [FreePrograms],[InstalledProgram::NEXT,a5]
    move.l a5,[FreePrograms]
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Takes a free <InstalledProgram>, and puts it first in the list.
;; Out: d0 = its address, or 0
.proc AddProgram
    link a6,#0
    movem.l d7/a5,-[a7]
    TakeFree:
    suba.l a5,a5
    tst.l [FreePrograms]
    beq GetMore

    ; Take the first free record, and empty it.
    movea.l [FreePrograms],a5
    movea.l [FreePrograms],a0
    move.l [InstalledProgram::NEXT,a0],[FreePrograms]
    move.l [ProgramList],[InstalledProgram::NEXT,a5]
    move.l a5,[ProgramList]
    clr.b [InstalledProgram::DOCUMENT,a5]
    clr.b [InstalledProgram::PARAMETERS,a5]
    clr.w [InstalledProgram::KEY,a5]
    clr.w [InstalledProgram::FLAGS,a5]
    move.l #NoLabel,[InstalledProgram::PATH,a5]
    bra Answer

    ; There is none: get memory for more.
    GetMore:
    CallGem MakePrograms
    tst.w d0
    bne TakeFree
    Answer:
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Finds the installed program that a file is, or that opens it. One with its own path wins over one without.
;; In: a7 = the stack, with the return address, the address of the path, and that for 1 when the file is a document or 0
;;   when it is the program, a word
;; Out: d0 = the address of the <InstalledProgram>, or 0
.proc FindProgramFor
    .enum Frame
        LOCALS = -4
        FOUND = -4
        PATH = 8
        IS_DOCUMENT = $C
    .endenum
    ; A5: the path. A4: the address of the <InstalledProgram>.
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    movea.l [ProgramList],a4
    clr.l [Frame::FOUND,a6]
    bra.w TestIfAll

    ; Pass over the records of the windows' icons.
    TestRecord:
    tst.w [a4]
    beq.w NextRecord
    cmpi.w #ProgramKind::FILE_ICON,[a4]
    beq.w NextRecord

    ; Is it the program itself? That only counts while the file has not fit a record of documents without a program.
    move.l a5,[a7]
    move.l [InstalledProgram::PATH,a4],-[a7]
    CallNear IsSamePath
    addq.l #4,a7
    tst.w d0
    beq TestDocument
    tst.l [Frame::FOUND,a6]
    bne NextRecord
    movea.l [Frame::IS_DOCUMENT,a6],a0
    clr.w [a0]
    move.l a4,d0
    bra Return

    ; Is it one of its documents? The pattern `*.`, of a program without documents, doesn't count.
    TestDocument:
    move.l #KindPattern,[a7]
    move.l a4,-[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne NextRecord
    move.l a5,[a7]
    move.l a4,-[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    bsr IsSamePath
    addq.l #4,a7
    tst.w d0
    beq NextRecord

    ; The first program with a path is the answer, and otherwise the first record without one.
    movea.l [Frame::IS_DOCUMENT,a6],a0
    move.w #1,[a0]
    movea.l [InstalledProgram::PATH,a4],a0
    tst.b [a0]
    beq KeepFirst
    move.l a4,d0
    bra Return
    KeepFirst:
    tst.l [Frame::FOUND,a6]
    bne NextRecord
    move.l a4,[Frame::FOUND,a6]
    NextRecord:
    movea.l [InstalledProgram::NEXT,a4],a4
    TestIfAll:
    move.l a4,d0
    bne TestRecord
    move.l [Frame::FOUND,a6],d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Tells whether a path is the one asked for. With a `*` in the first one, only the names are compared, as a pattern.
;; In: a7 = the stack, with the return address, the address of the pattern, and that of the path
;; Out: d0 = 1, or 0
.proc IsSamePath
    .enum Frame
        PATTERN = 8
        PATH = $C
    .endenum
    link a6,#-4

    ; Nothing fits an empty pattern.
    movea.l [Frame::PATTERN,a6],a0
    tst.b [a0]
    beq IsEmpty
    move.w #'*',[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem FindCharacter
    addq.l #4,a7
    movea.l d0,a0
    tst.b [a0]
    beq CompareWhole
    move.l [Frame::PATH,a6],[a7]
    CallGem FindNameInPath
    move.l d0,[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem FitsPattern
    addq.l #4,a7
    bra Return
    bra IsEmpty
    CompareWhole:
    move.l [Frame::PATH,a6],[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    bra Return
    IsEmpty:
    clr.w d0
    Return:
    ReturnGem 0
.endproc

;; Finds the installed program that a function key starts.
;; In: a7 = the stack, with the return address, the key's code as in <FunctionKeys>, a word
;; Out: d0 = the address of the <InstalledProgram>, or 0
.proc FindProgramByKey
    .enum Frame
        KEY = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [ProgramList],a5
    bra TestIfAll

    ; Compare the code of the record's function key.
    TestRecord:
    clr.w d0
    move.w [InstalledProgram::KEY,a5],d0
    lsl.w #1,d0
    swap d0
    clr.w d0
    swap d0
    movea.l d0,a0
    movea.l #FunctionKeys,a1
    move.w [0,a0,a1.l],d0
    cmp.w [Frame::KEY,a6],d0
    bne NextRecord
    move.l a5,d0
    bra Return
    NextRecord:
    movea.l [InstalledProgram::NEXT,a5],a5
    TestIfAll:
    move.l a5,d0
    bne TestRecord
    clr.l d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Calls <ResetWindows>, and lets the other applications run.
.proc ResetAesWindows
    link a6,#-4
    CallGem ResetWindows
    CallGem GiveWay
    ReturnGem 0
.endproc

;; Calls <RunFileSelector>, and lets the other applications run.
;; In: a7 = the stack, with the return address, what <RunFileSelector> takes: four addresses
;; Out: d0 = its result
.proc AskForFileName
    .enum Frame
        LOCALS = -6
        RESULT = -2
        PATH = 8
        NAME = $C
        BUTTON = $10
        TITLE = $14
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::TITLE,a6],[a7]
    move.l [Frame::BUTTON,a6],-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem RunFileSelector
    adda.l #12,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Loads a resource file for the Desktop, and lets the other applications run.
;; In: a7 = the stack, with the return address, the address of the file's path
;; Out: d0 = what <LoadResource> returns
.proc LoadDesktopResource
    .enum Frame
        LOCALS = -6
        RESULT = -2
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PATH,a6],[a7]
    move.l #DesktopGlobals,-[a7]
    CallGem LoadResource
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Gives the mouse pointer a shape, with <ChangeMouse> in TOS 2.06 and <SetMouseShapeAndYield> in 2.05, and lets the
;; other applications run.
;; In: a7 = the stack, with the return address, the shape, a word, and the address of an own one
.proc ChangeMousePointer
    .enum Frame
        SHAPE = 8
        FORM = $A
    .endenum
    link a6,#-4
    move.l [Frame::FORM,a6],[a7]
    move.w [Frame::SHAPE,a6],-[a7]
    .if TOS_VERSION >= $206
    CallGem ChangeMouse
    .else
    CallGem SetMouseShapeAndYield
    .endif
    addq.l #2,a7
    CallGem GiveWay
    ReturnGem 0
.endproc

;; Shows the mouse pointer with the VDI's call.
;; In: a7 = the stack, with the return address, 0 to show it even when it was hidden more than once, a word
.proc ShowVdiMouse
    .enum Frame
        COUNTS_CALLS = 8
    .endenum
    link a6,#-4

    ; `v_show_c`.
    move.w [Frame::COUNTS_CALLS,a6],[VdiWords]
    move.w #1,[a7]
    clr.w -[a7]
    move.w #VDI_SHOW_POINTER,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Hides the mouse pointer with the VDI's call.
.proc HideVdiMouse
    link a6,#-4

    ; `v_hide_c`.
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_HIDE_POINTER,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Clears the screen after text, with the VDI's call.
.proc LeaveTextScreen
    link a6,#-4

    ; `v_exit_cur`: the VDI leaves the text and clears the screen for graphics.
    move.w #START_GRAPHICS,[VdiControl + ControlArray::SUBFUNCTION]
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_ESCAPE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Clears the screen for text, with the VDI's call.
.proc EnterTextScreen
    link a6,#-4

    ; `v_enter_cur`.
    move.w #START_TEXT,[VdiControl + ControlArray::SUBFUNCTION]
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_ESCAPE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Keeps what the VDI draws within a rectangle, or no longer does.
;; In: a7 = the stack, with the return address, 1 or 0, a word, and the address of two corners, a column and a line each
.proc SetClippingArea
    .enum Frame
        IS_ON = 8
        CORNERS = $A
    .endenum
    link a6,#-4

    ; `vs_clip`.
    move.w [Frame::IS_ON,a6],[VdiWords]
    movea.l [Frame::CORNERS,a6],a0
    move.w [a0],[VdiPoints]
    movea.l [Frame::CORNERS,a6],a0
    move.w [Rectangle::Y,a0],[VdiPoints + 2]
    movea.l [Frame::CORNERS,a6],a0
    move.w [Rectangle::WIDTH,a0],[VdiPoints + 4]
    movea.l [Frame::CORNERS,a6],a0
    move.w [Rectangle::HEIGHT,a0],[VdiPoints + 6]
    move.w #1,[a7]
    move.w #2,-[a7]
    move.w #$81,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Takes an object of the desktop's tree that isn't used, for a new icon, and puts it into the first free cell.
;; Out: d0 = its number, or -1 when there is none
.proc TakeFreeIcon
    .enum Frame
        LOCALS = -$E
        IS_TAKEN = -$E
        ROW = -$C
        COLUMN = -$A
        ROWS = -8
        COLUMNS = -6
        Y = -4
        X = -2
    .endenum
    ; D7: the object. D6: the new icon. A5: the desktop's tree.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]

    ; Find an object that is hidden.
    movea.l [DesktopTreeAddress],a5
    moveq #1,d7
    bra.w TestIfAll
    TestObject:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #7,[ScreenObject::FLAGS + 1,a0] ; <ObjectFlag::HIDDEN>
    beq.w NextObject

    ; How many cells has the desktop?
    move.w d7,d6
    move.w [DesktopSpace + Rectangle::WIDTH],d0
    ext.l d0
    divs [IconCellWidth],d0
    move.w d0,[Frame::COLUMNS,a6]
    move.w [DesktopSpace + Rectangle::HEIGHT],d0
    ext.l d0
    divs [IconCellHeight],d0
    move.w d0,[Frame::ROWS,a6]
    clr.w [Frame::ROW,a6]
    bra.w TestIfLastRow
    NextRow:
    clr.w [Frame::COLUMN,a6]
    bra TestIfRowEnd

    ; Is there an icon in the cell?
    TestCell:
    clr.w [Frame::IS_TAKEN,a6]
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #2,[a7]
    move.w [Frame::ROW,a6],-[a7]
    move.w [Frame::COLUMN,a6],-[a7]
    CallGem PlaceInCell
    addq.l #8,a7
    moveq #1,d7
    bra TestIfAllOthers
    TestOther:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #7,[ScreenObject::FLAGS + 1,a0] ; <ObjectFlag::HIDDEN>
    bne NextOther
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::X,a5,d0.l],d0
    cmp.w [Frame::X,a6],d0
    bne NextOther
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::Y,a5,d0.l],d0
    cmp.w [Frame::Y,a6],d0
    bne NextOther
    move.w #1,[Frame::IS_TAKEN,a6]
    bra TestIfTaken
    NextOther:
    addq.w #1,d7
    TestIfAllOthers:
    cmp.w [DesktopObjectCount],d7
    ble TestOther
    TestIfTaken:
    tst.w [Frame::IS_TAKEN,a6]
    beq TakeIt

    ; Go on with the next cell.
    addq.w #1,[Frame::COLUMN,a6]
    TestIfRowEnd:
    move.w [Frame::COLUMN,a6],d0
    cmp.w [Frame::COLUMNS,a6],d0
    blt TestCell
    addq.w #1,[Frame::ROW,a6]
    TestIfLastRow:
    move.w [Frame::ROW,a6],d0
    cmp.w [Frame::ROWS,a6],d0
    blt.w NextRow

    ; Show the object there, without a path. When all cells are taken, it lies on the last one.
    TakeIt:
    move.w d6,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.l #0,[DesktopIcon::PATH,a0]
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [ScreenObject::FLAGS,a0]
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [ScreenObject::STATE,a0]
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [Frame::X,a6],[ScreenObject::X,a0]
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [Frame::Y,a6],[ScreenObject::Y,a0]
    move.w d6,d0
    bra Return
    NextObject:
    addq.w #1,d7
    TestIfAll:
    cmp.w [DesktopObjectCount],d7
    ble.w TestObject
    moveq #-1,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Takes the selection from the desktop's icons.
.proc DeselectIcons
    .enum Frame
        LOCALS = -$A
        OBJECT = -$A
        AREA = -8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]

    ; The place to be drawn again.
    movea.l [DesktopTreeAddress],a5
    move.w [IconOutlineBottom],[a7]
    move.w [IconOutlineEnd],-[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.l a5,-[a7]
    CallGem FindSelectedArea
    adda.l #10,a7
    tst.w d0
    beq Return
    move.w #1,[Frame::OBJECT,a6]
    bra TestIfAll
    Deselect:
    movea.l a5,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [ScreenObject::STATE,a0]
    addq.w #1,[Frame::OBJECT,a6]
    TestIfAll:
    move.w [ScreenObject::LAST,a5],d0
    cmp.w [Frame::OBJECT,a6],d0
    bge Deselect
    clr.w [a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    Return:
    ReturnGem SAVED_A5
.endproc

;; Handles a click on an item, or beside one: selects it, drags it, or opens it.
;; In: a7 = the stack, with the return address, the number of clicks, the state of the Shift keys, and the mouse's
;;   place, a column and a line, four words
.proc ClickItem
    .enum Frame
        LOCALS = -$C
        WINDOW = -$C
        STATE = -8
        IS_ADDING = -6
        IS_IN_WINDOW = -4
        ITEM = -2
        CLICKS = 8
        KEYS = $A
        X = $C
        Y = $E
    .endenum
    ; D7: the item. A5: the tree. A4: the address of the <DesktopWindow>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]

    ; With a Shift key, the selection grows.
    cmpi.w #1,[Frame::KEYS,a6]
    beq IsAdding
    cmpi.w #1 << LEFT_SHIFT_BIT,[Frame::KEYS,a6]
    beq IsAdding
    clr.w [Frame::IS_ADDING,a6]
    bra FindItem
    IsAdding:
    move.w #1,[Frame::IS_ADDING,a6]
    FindItem:
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    addi.l #Frame::WINDOW,[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    CallGem FindUnderMouse
    adda.l #12,a7
    tst.w d0
    beq.w Return

    ; In a window: the selection of the desktop and of other windows ends.
    move.w [Frame::ITEM,a6],d7
    movea.l [Frame::WINDOW,a6],a4
    cmpi.w #1,[Frame::IS_IN_WINDOW,a6]
    bne.w OnDesktop
    CallNear DeselectIcons
    tst.l [SelectedWindow]
    beq TestWindowItem
    cmpa.l [SelectedWindow],a4
    beq TestWindowItem
    move.w #1,[a7]
    move.l [SelectedWindow],-[a7]
    CallGem DeselectWindow
    addq.l #4,a7

    ; Beside the items, start a frame, before which all are deselected unless Shift is held.
    TestWindowItem:
    tst.w d7
    bne OnWindowItem
    tst.w [Frame::IS_ADDING,a6]
    bne PullFrame
    clr.w [a7]
    move.l a4,-[a7]
    CallGem DeselectWindow
    addq.l #4,a7
    PullFrame:
    move.l a4,[a7]
    move.w [DesktopWindow::HANDLE,a4],-[a7]
    CallGem DragFrame
    addq.l #2,a7
    move.l a4,[a7]
    CallGem SetInfoLine
    bra.w Return
    bra.w WindowDone
    OnWindowItem:
    movea.l [DesktopWindow::TREE,a4],a5
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1

    ; An item that is selected stays so, for all of them to be dragged; with Shift, it is reversed.
    adda.l d1,a0
    move.w [ScreenObject::STATE,a0],[Frame::STATE,a6]
    btst #0,[Frame::STATE + 1,a6]
    beq TestIfAdding
    tst.w [Frame::IS_ADDING,a6]
    beq.w Selected
    TestIfAdding:
    tst.w [Frame::IS_ADDING,a6]
    bne Reverse
    clr.w [a7]
    move.l a4,-[a7]
    CallGem DeselectWindow
    addq.l #4,a7
    move.w #1,[Frame::STATE,a6]
    bra SetWindowItem
    Reverse:
    eori.w #1,[Frame::STATE,a6]
    SetWindowItem:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [Frame::STATE,a6],[ScreenObject::STATE,a0]
    move.w d7,[a7]
    move.l a4,-[a7]
    CallGem GetWindowItem
    addq.l #4,a7
    movea.l d0,a0
    move.w [Frame::STATE,a6],[FolderItem::STATE,a0]
    move.w d7,[a7]
    move.l #DesktopSpace,-[a7]
    move.w [DesktopWindow::HANDLE,a4],-[a7]
    CallGem DrawPieces
    addq.l #6,a7
    move.l a4,[a7]
    CallGem SetInfoLine
    WindowDone:
    bra.w Selected

    ; On the desktop, the same without a window.
    OnDesktop:
    CallGem DeselectAllWindows
    tst.w d7
    bne OnDesktopIcon
    tst.w [Frame::IS_ADDING,a6]
    bne PullDesktopFrame
    CallNear DeselectIcons
    PullDesktopFrame:
    clr.l [a7]
    clr.w -[a7]
    CallGem DragFrame
    addq.l #2,a7
    bra.w Return
    bra Selected
    OnDesktopIcon:
    movea.l [DesktopTreeAddress],a5
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::STATE,a0],[Frame::STATE,a6]
    btst #0,[Frame::STATE + 1,a6]
    beq TestIfAddingIcon
    tst.w [Frame::IS_ADDING,a6]
    beq Selected
    TestIfAddingIcon:
    tst.w [Frame::IS_ADDING,a6]
    bne ReverseIcon
    move.w #1,[Frame::STATE,a6]
    CallNear DeselectIcons
    bra SetIcon
    ReverseIcon:
    eori.w #1,[Frame::STATE,a6]
    SetIcon:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [Frame::STATE,a6],[ScreenObject::STATE,a0]
    move.w d7,[a7]
    move.l #DesktopSpace,-[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7

    ; Open it with two clicks, or see whether it is dragged.
    Selected:
    CallGem FindSelectedPlace
    CallGem FindSelection
    cmpi.w #2,[Frame::CLICKS,a6]
    bne Drag
    move.l a4,[a7]
    move.w [Frame::IS_IN_WINDOW,a6],-[a7]
    move.w d7,-[a7]
    CallGem OpenItem
    addq.l #4,a7
    bra Return
    Drag:
    move.l a4,[a7]
    move.w [Frame::IS_IN_WINDOW,a6],-[a7]
    move.w d7,-[a7]
    CallGem DragSelection
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc
