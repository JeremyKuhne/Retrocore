; retrocore: style=strict
;; TOS 2.05 AND 2.06: HOW THE DESKTOP INSTALLS PROGRAMS AND ICONS
;;
;; The dialogs for programs, icons and drives, and the records that keep what they answer. Tos.asm describes the system
;; as a whole.

;; Shows the dialog about installing an application for each selected program.
.proc InstallApplication
    .enum Frame
        LOCALS = -$2A
        KEY = -$2A
        TEXT = -$26
        TEXT_REST = -$24
        PATH = -$1E
        IS_GEM = -$1A
        SHAPE = -$18
        WAS_AUTO = -$16
        KIND = -$14
        FIELD = -$12
        PASSES_PATH = -$10
        USES_OWN = -$E
        HAS_MORE = -$C
        IS_NEW = -$A
        IS_AUTO = -8
        IS_DOCUMENT = -6
        OTHER = -4
        ANSWER = -2
    .endenum
    ; A5: the dialog's tree. A4: the address of the <InstalledProgram>.
    link a6,#Frame::LOCALS

    ; Go through what is selected.
    movem.l d7/a4-a5,-[a7]
    move.w #1,[Frame::HAS_MORE,a6]
    suba.l a5,a5
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    move.w d0,[Frame::HAS_MORE,a6]
    bra.w TestIfMore

    ; Only files and programs count, and not a document.
    NextOne:
    cmpi.w #DesktopKind::WINDOW_FILE,[Frame::KIND,a6]
    beq Find
    cmpi.w #DesktopKind::FILE,[Frame::KIND,a6]
    bne.w FindNext
    Find:
    move.l a6,[a7]
    subq.l #6,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem FindProgramFor
    addq.l #4,a7
    movea.l d0,a4
    tst.w [Frame::IS_DOCUMENT,a6]
    bne.w FindNext

    ; Has the program settings of its own, or are these of a pattern for many, which makes it a new one?
    move.w #DesktopTree::PROGRAM,[a7]
    CallGem GetTree
    movea.l d0,a5
    move.w [InstalledProgram::SHAPE,a4],[Frame::SHAPE,a6]
    move.w #'*',[a7]
    move.l [InstalledProgram::PATH,a4],-[a7]
    CallGem FindCharacter
    addq.l #4,a7
    movea.l d0,a0
    cmpi.b #'*',[a0]
    bne IsKnown
    move.w #1,[Frame::IS_NEW,a6]
    bra TestAuto
    IsKnown:
    clr.w [Frame::IS_NEW,a6]

    ; Is it the program that starts by itself?
    TestAuto:
    tst.b [AutoProgram]
    bne CompareAuto
    clr.w [Frame::IS_AUTO,a6]
    bra KeepWasAuto
    CompareAuto:
    move.l #AutoProgram + 3,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    move.w d0,[Frame::IS_AUTO,a6]
    KeepWasAuto:
    tst.w [Frame::IS_AUTO,a6]
    beq WasNotAuto
    moveq #1,d0
    bra ShowAuto
    WasNotAuto:
    clr.w d0
    ShowAuto:
    move.w d0,[Frame::WAS_AUTO,a6]
    tst.w [Frame::IS_AUTO,a6]
    beq NotAuto
    moveq #1,d0
    bra MarkAuto
    NotAuto:
    clr.w d0
    MarkAuto:
    move.w d0,[ProgramDialog::AUTO * ScreenObject::SIZE + ScreenObject::STATE,a5]
    tst.w [Frame::IS_AUTO,a6]
    beq NotNormal
    clr.w d0
    bra MarkNormal
    NotNormal:
    moveq #1,d0

    ; No button is chosen for the other questions.
    MarkNormal:
    move.w d0,[ProgramDialog::NORMAL * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ProgramDialog::USES_GEM * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ProgramDialog::TOS * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ProgramDialog::TOS_PARAMETERS * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ProgramDialog::GEM_PARAMETERS * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ProgramDialog::OWN_FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ProgramDialog::WINDOW_FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ProgramDialog::FULL_PATH * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ProgramDialog::FILE_NAME * ScreenObject::SIZE + ScreenObject::STATE,a5]
    move.l [InstalledProgram::PATH,a4],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem IsSameText
    addq.l #4,a7

    ; The path and the folder that the program gets: its own choices, or the preferences for a new one.
    tst.w d0
    beq TakePreferences
    btst #1,[InstalledProgram::FLAGS + 1,a4]
    beq PassesName
    moveq #1,d0
    bra KeepPasses
    PassesName:
    clr.w d0
    KeepPasses:
    move.w d0,[Frame::PASSES_PATH,a6]
    btst #0,[InstalledProgram::FLAGS + 1,a4]
    beq NotOwnFolder
    moveq #1,d0
    bra KeepUses
    NotOwnFolder:
    clr.w d0
    KeepUses:
    move.w d0,[Frame::USES_OWN,a6]
    bra MarkFolder
    TakePreferences:
    move.w [PassesFullPath],[Frame::PASSES_PATH,a6]
    move.w [UsesOwnFolder],[Frame::USES_OWN,a6]
    MarkFolder:
    tst.w [Frame::USES_OWN,a6]
    beq MarkWindowFolder
    move.w #ObjectState::SELECTED,[ProgramDialog::OWN_FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a5]
    bra MarkPath
    MarkWindowFolder:
    move.w #ObjectState::SELECTED,[ProgramDialog::WINDOW_FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a5]
    MarkPath:
    tst.w [Frame::PASSES_PATH,a6]
    beq MarkName
    move.w #ObjectState::SELECTED,[ProgramDialog::FULL_PATH * ScreenObject::SIZE + ScreenObject::STATE,a5]
    bra FillDocuments
    MarkName:
    move.w #ObjectState::SELECTED,[ProgramDialog::FILE_NAME * ScreenObject::SIZE + ScreenObject::STATE,a5]

    ; The type of its documents, its name, and its parameters.
    FillDocuments:
    tst.w [Frame::IS_NEW,a6]
    beq HasDocuments
    move.l #NoLabel,[a7]
    bra PutDocuments
    HasDocuments:
    move.l a4,[a7]
    addi.l #$C,[a7]
    PutDocuments:
    move.w #ProgramDialog::DOCUMENTS,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l [Frame::PATH,a6],[a7]
    CallGem FindNameInPath
    move.l d0,[a7]
    move.w #ProgramDialog::NAME,-[a7]
    move.l a5,-[a7]
    CallGem SetNameField
    addq.l #6,a7
    tst.w [Frame::IS_NEW,a6]
    beq HasParameters
    move.l #NoLabel,[a7]
    bra PutParameters
    HasParameters:
    move.l a4,[a7]
    addi.l #$1C,[a7]
    PutParameters:
    move.w #ProgramDialog::PARAMETERS,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7

    ; The button for the program's kind. From here on, <Frame::IS_AUTO> holds the number of a button.
    move.w [a4],d0
    bra ChooseKind
    OnGem:
    move.w #ProgramDialog::USES_GEM,[Frame::IS_AUTO,a6]
    bra MarkKind
    OnTosParameters:
    move.w #ProgramDialog::TOS_PARAMETERS,[Frame::IS_AUTO,a6]
    bra MarkKind
    OnTos:
    move.w #ProgramDialog::TOS,[Frame::IS_AUTO,a6]
    bra MarkKind
    OnGemParameters:
    move.w #ProgramDialog::GEM_PARAMETERS,[Frame::IS_AUTO,a6]
    bra MarkKind
    OnDocument:
    move.w #DesktopText::NOT_A_PROGRAM,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    bra.w FindNext
    bra MarkKind
    ChooseKind:
    subq.w #1,d0
    cmp.w #9,d0
    bhi OnDocument
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ProgramButtonRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; Then the function key, when it has one.
    MarkKind:
    movea.l a5,a0
    move.w [Frame::IS_AUTO,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectState::SELECTED,[ScreenObject::STATE,a0]
    tst.w [InstalledProgram::KEY,a4]
    beq NoKey
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    clr.l d0
    move.w [InstalledProgram::KEY,a4],d0
    move.l d0,-[a7]
    CallGem WriteNumber
    addq.l #4,a7
    bra PutKey
    NoKey:
    clr.b [Frame::TEXT,a6]
    PutKey:
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.w #ProgramDialog::KEY,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #DesktopTree::PROGRAM,[a7]
    CallGem ShowDialog
    clr.w [Frame::FIELD,a6]

    ; Let the user work with it.
    Ask:
    move.w [Frame::FIELD,a6],[a7]
    move.l a5,-[a7]
    CallGem AskInDialog
    addq.l #4,a7
    move.w d0,[Frame::IS_AUTO,a6]
    cmpi.w #ProgramDialog::SKIP,[Frame::IS_AUTO,a6]
    beq.w FindNext
    cmpi.w #ProgramDialog::CANCEL,[Frame::IS_AUTO,a6]
    bne TestInstall
    clr.w [Frame::HAS_MORE,a6]
    bra.w FindNext
    TestInstall:
    cmpi.w #ProgramDialog::INSTALL,[Frame::IS_AUTO,a6]
    bne.w TestRemove

    ; To install it, the function key has to be a number from 1 to 20, or nothing.
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.w #ProgramDialog::KEY,-[a7]
    move.l a5,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::KEY,[a7]
    move.l a6,-[a7]
    addi.l #Frame::TEXT,[a7]
    CallGem ReadNumber
    addq.l #4,a7
    tst.b [Frame::TEXT,a6]
    beq.w UseRecord
    cmpi.l #FUNCTION_KEYS,[Frame::KEY,a6]
    bgt WrongKey
    cmpi.l #1,[Frame::KEY,a6]
    bge TestKeyUse
    WrongKey:
    move.w #DesktopText::BAD_KEY,[a7]
    CallGem ShowPlainAlert
    ClearKey:
    clr.w [ProgramDialog::INSTALL * ScreenObject::SIZE + ScreenObject::STATE,a5]
    move.l #NoLabel,[a7]
    move.w #ProgramDialog::KEY,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #ProgramDialog::KEY,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    move.w #ProgramDialog::INSTALL,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    move.w #ProgramDialog::KEY,[Frame::FIELD,a6]
    bra.w Ask

    ; No other program may have the key, or the user takes it from that one.
    TestKeyUse:
    move.l [ProgramList],[Frame::OTHER,a6]
    bra TestIfAll
    TestProgram:
    tst.w [Frame::IS_NEW,a6]
    bne CompareKey
    cmpa.l [Frame::OTHER,a6],a4
    beq NextProgram
    CompareKey:
    movea.l [Frame::OTHER,a6],a0
    clr.w d0
    move.w [InstalledProgram::KEY,a0],d0
    swap d0
    clr.w d0
    swap d0
    move.l [Frame::KEY,a6],d1
    cmp.l d1,d0
    bne NextProgram
    move.w #DesktopText::KEY_IN_USE,[a7]
    CallGem ShowPlainAlert
    cmp.w #2,d0
    beq ClearKey
    movea.l [Frame::OTHER,a6],a0
    clr.w [InstalledProgram::KEY,a0]
    NextProgram:
    movea.l [Frame::OTHER,a6],a0
    move.l [InstalledProgram::NEXT,a0],[Frame::OTHER,a6]
    TestIfAll:
    tst.l [Frame::OTHER,a6]
    bne TestProgram

    ; A new program gets a record; a known one loses its document type.
    UseRecord:
    tst.w [Frame::IS_NEW,a6]
    beq ForgetDocument
    CallGem AddProgram
    movea.l d0,a4
    move.l a4,d0
    bne HasRecord
    move.w #DesktopText::NO_MORE_PROGRAMS,[a7]
    CallGem ShowPlainAlert
    bra.w Hide
    HasRecord:
    bra SetDocument
    ForgetDocument:
    clr.b [InstalledProgram::DOCUMENT,a4]

    ; Put the document's type behind `*.`, and find its icon.
    SetDocument:
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.l #DocumentPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::TEXT_REST,[a7]
    move.w #ProgramDialog::DOCUMENTS,-[a7]
    move.l a5,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a4,[a7]
    addq.l #InstalledProgram::DOCUMENT_SHAPE,[a7]
    move.w #-1,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::TEXT,[a7]
    CallGem FindIconFor
    addq.l #6,a7

    ; Keep the path and the parameters.
    move.l a4,[a7]
    addq.l #InstalledProgram::PATH,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem KeepPath
    addq.l #4,a7
    CallGem CollectPaths
    move.l a4,[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::TEXT,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a4,[a7]
    addi.l #InstalledProgram::PARAMETERS,[a7]
    move.w #ProgramDialog::PARAMETERS,-[a7]
    move.l a5,-[a7]
    CallGem GetDialogText
    addq.l #6,a7

    ; The kind, by the button.
    move.w #1,[Frame::IS_GEM,a6]
    btst #0,[ProgramDialog::USES_GEM * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq TestGemParameters
    move.w #ProgramKind::USES_GEM,[Frame::KIND,a6]
    TestGemParameters:
    btst #0,[ProgramDialog::GEM_PARAMETERS * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq TestTos
    move.w #ProgramKind::GEM_PARAMETERS,[Frame::KIND,a6]
    TestTos:
    btst #0,[ProgramDialog::TOS * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq TestTosParameters
    clr.w [Frame::IS_GEM,a6]
    move.w #ProgramKind::TOS,[Frame::KIND,a6]
    TestTosParameters:
    btst #0,[ProgramDialog::TOS_PARAMETERS * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq SetKind
    clr.w [Frame::IS_GEM,a6]
    move.w #ProgramKind::TOS_PARAMETERS,[Frame::KIND,a6]

    ; The flags for the folder and the path.
    SetKind:
    move.w [Frame::KIND,a6],[a4]
    move.w [Frame::SHAPE,a6],[InstalledProgram::SHAPE,a4]
    clr.w [InstalledProgram::FLAGS,a4]
    btst #0,[ProgramDialog::OWN_FOLDER * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq TestFullPath
    move.w #1,[InstalledProgram::FLAGS,a4]
    TestFullPath:
    btst #0,[ProgramDialog::FULL_PATH * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq TestAutoButton
    addq.w #2,[InstalledProgram::FLAGS,a4]

    ; Make it the program that starts by itself, for which the path may have up to 123 letters.
    TestAutoButton:
    btst #0,[ProgramDialog::AUTO * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq TestWasAuto
    movea.l [Frame::PATH,a6],a0
    tst.b [a0]
    beq AutoDone
    move.l [Frame::PATH,a6],[a7]
    CallGem MeasureText
    cmp.w #AUTO_PATH_ROOM,d0
    bge LongPath
    move.w [Frame::IS_GEM,a6],[a7]
    move.l #AutoProgram,-[a7]
    CallGem WriteHexNumber
    addq.l #4,a7
    move.b #' ',[AutoProgram + 2]
    move.l #AutoProgram + 3,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra AutoDone
    LongPath:
    move.w #DesktopText::AUTO_FAILED,[a7]
    CallGem ShowPlainAlert
    AutoDone:
    bra SetKey

    ; Or take that away from it.
    TestWasAuto:
    tst.w [Frame::WAS_AUTO,a6]
    beq SetKey
    move.l #AutoProgram,[a7]
    move.l #NoLabel,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    SetKey:
    move.l [Frame::KEY,a6],d0
    move.w d0,[InstalledProgram::KEY,a4]

    ; To remove it, give up its record. The program that starts by itself is forgotten too, whichever it is.
    TestRemove:
    cmpi.w #ProgramDialog::REMOVE,[Frame::IS_AUTO,a6]
    bne FindNext
    tst.w [Frame::IS_NEW,a6]
    bne ForgetAuto
    move.l a4,[a7]
    CallGem RemoveProgram
    ForgetAuto:
    movea.l [Frame::PATH,a6],a0
    tst.b [a0]
    beq FindNext
    move.l #AutoProgram,[a7]
    move.l #NoLabel,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    FindNext:
    tst.w [Frame::HAS_MORE,a6]
    beq Hide
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetNextSelected
    addq.l #4,a7
    move.w d0,[Frame::HAS_MORE,a6]
    TestIfMore:
    tst.w [Frame::HAS_MORE,a6]
    bne.w NextOne
    Hide:
    move.l a5,d0
    beq TellNothing
    move.w #DesktopTree::PROGRAM,[a7]
    CallGem HideDialog
    bra Return
    TellNothing:
    move.w #DesktopText::NOTHING_TO_INSTALL,[a7]
    CallGem ShowPlainAlert
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Shows the dialog about the desktop's icons, for each selected one or for a new one.
.proc InstallIcon
    .enum Frame
        LOCALS = -$2A
        AREA = -$2A
        AREA_Y = -$28
        AREA_WIDTH = -$26
        AREA_HEIGHT = -$24
        NAME = -$22
        LETTER = -$14
        LETTER_END = -$13
        OLD_LETTER = -$12
        KIND_BUTTON = -$10
        IS_ENDED = -$E
        HAS_KIND_BUTTONS = -$C
        NEXT = -$A
        FLAGS = -8
        IS_CHANGED = -6
        SHAPE_COUNT = -4
        ANSWER = -2
    .endenum
    ; D7: the icon's kind. D6: the icon. D5: its shape. D4: the state of the buttons for the kind and of the letter's
    ; field. A5: the dialog's tree. A4: the address of the <IconDetails> there, and then of the icon's own. A3: the
    ; desktop's tree.
    link a6,#Frame::LOCALS

    ; Start with the first selected icon.
    movem.l d3-d7/a3-a5,-[a7]
    clr.w [Frame::IS_ENDED,a6]
    move.w [SelectedObject],d6
    move.w d6,[Frame::NEXT,a6]
    move.w #DesktopTree::ICON,[a7]
    CallGem GetTree
    movea.l d0,a5
    clr.b [Frame::LETTER_END,a6]
    movea.l [DesktopTreeAddress],a3
    move.w [IconShapeCount],[Frame::SHAPE_COUNT,a6]
    bra.w TestIfMore

    ; Take its kind, its name, its letter and its shape.
    NextIcon:
    movea.l [IconDialog::SHAPE * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a4
    clr.w [Frame::IS_CHANGED,a6]
    tst.w [HasSelectedObject]
    beq NewIcon
    move.w d6,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.w [a0],d7
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    movea.l [ScreenObject::DETAILS,a3,d0.l],a0
    move.l [IconDetails::LABEL,a0],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l [DesktopIcons],a0
    move.w d6,d1
    muls #DesktopIcon::SIZE,d1
    move.b [DesktopIcon::ICON + IconDetails::LETTER + 1,a0,d1.l],d0
    ext.w d0
    move.b d0,[Frame::LETTER,a6]
    move.b d0,[Frame::OLD_LETTER,a6]
    move.w d6,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.w [DesktopIcon::SHAPE,a0],d5
    cmp.w [IconShapeCount],d5
    blt ShapeFits
    move.w [IconShapeCount],d5
    subq.w #1,d5
    ShapeFits:
    bra TestKind

    ; Or start with a drive without a name and a letter.
    NewIcon:
    clr.b [Frame::NAME,a6]
    clr.b [Frame::LETTER,a6]
    clr.w d5
    moveq #DesktopKind::DRIVE,d7
    clr.b [Frame::OLD_LETTER,a6]

    ; The kind of a file's or a folder's icon can't be changed.
    TestKind:
    cmp.w #DesktopKind::FILE,d7
    beq DisableKinds
    cmp.w #DesktopKind::FOLDER,d7
    bne EnableKinds
    DisableKinds:
    moveq #ObjectState::DISABLED,d4
    clr.w [Frame::FLAGS,a6]
    clr.w [Frame::HAS_KIND_BUTTONS,a6]
    bra SetButtons
    EnableKinds:
    move.w #1,[Frame::HAS_KIND_BUTTONS,a6]
    clr.w d4
    move.w #ObjectFlag::EDITABLE,[Frame::FLAGS,a6]
    cmp.w #DesktopKind::DRIVE,d7
    bne TestTrash
    move.w #IconDialog::DRIVE,[Frame::ANSWER,a6]
    TestTrash:
    cmp.w #DesktopKind::TRASH,d7
    bne TestPrinter
    move.w #IconDialog::TRASH,[Frame::ANSWER,a6]
    TestPrinter:
    cmp.w #DesktopKind::PRINTER,d7
    bne SetButtons
    move.w #IconDialog::PRINTER,[Frame::ANSWER,a6]
    SetButtons:
    move.w [Frame::FLAGS,a6],[IconDialog::LETTER * ScreenObject::SIZE + ScreenObject::FLAGS,a5]
    move.w d4,[IconDialog::DRIVE * ScreenObject::SIZE + ScreenObject::STATE,a5]
    move.w d4,[IconDialog::TRASH * ScreenObject::SIZE + ScreenObject::STATE,a5]
    move.w d4,[IconDialog::PRINTER * ScreenObject::SIZE + ScreenObject::STATE,a5]
    move.w d4,[IconDialog::LETTER * ScreenObject::SIZE + ScreenObject::STATE,a5]
    tst.w [Frame::HAS_KIND_BUTTONS,a6]
    beq ShowShape
    movea.l a5,a0
    move.w [Frame::ANSWER,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectState::SELECTED,[ScreenObject::STATE,a0]
    ShowShape:
    move.l a4,[a7]
    move.w d5,-[a7]
    CallGem GetIconShape
    addq.l #2,a7
    move.l d0,-[a7]
    CallNear CopyIconShape
    addq.l #4,a7
    clr.b [IconDetails::LETTER + 1,a4]
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.w #IconDialog::NAME,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::LETTER,[a7]
    move.w #IconDialog::LETTER,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    Show:
    move.w #DesktopTree::ICON,[a7]
    CallGem ShowDialog
    Ask:
    clr.w [a7]
    move.l a5,-[a7]
    CallGem AskInDialog
    addq.l #4,a7

    ; The buttons to go through the shapes.
    move.w d0,[Frame::ANSWER,a6]
    cmpi.w #IconDialog::EARLIER,[Frame::ANSWER,a6]
    bne TestLater
    tst.w d5
    beq IsFirst

    ; Show the one before.
    subq.w #1,d5
    bra ShowNextShape
    bra TestLater
    IsFirst:
    bra Ask
    TestLater:
    cmpi.w #IconDialog::LATER,[Frame::ANSWER,a6]
    bne TestCancel
    move.w d5,d0
    addq.w #1,d0
    cmp.w [Frame::SHAPE_COUNT,a6],d0
    bge IsLast
    addq.w #1,d5

    ; Draw it, and wait so that a held button doesn't run through them.
    ShowNextShape:
    move.l a4,[a7]
    move.w d5,-[a7]
    CallGem GetIconShape
    addq.l #2,a7
    move.l d0,-[a7]
    CallNear CopyIconShape
    addq.l #4,a7
    clr.b [IconDetails::LETTER + 1,a4]
    move.w [DesktopSpace + Rectangle::HEIGHT],[a7]
    move.w [DesktopSpace + Rectangle::WIDTH],-[a7]
    move.w [DesktopSpace + Rectangle::Y],-[a7]
    move.w [DesktopSpace],-[a7]
    move.w #1,-[a7]
    move.w #IconDialog::SHAPE_BOX,-[a7]
    move.l a5,-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    CallNear WaitForClickSpeed
    IsLast:
    bra.w Ask
    TestCancel:
    cmpi.w #IconDialog::CANCEL,[Frame::ANSWER,a6]
    bne TestSkip
    move.w #1,[Frame::IS_ENDED,a6]
    bra.w Redraw
    TestSkip:
    cmpi.w #IconDialog::SKIP,[Frame::ANSWER,a6]
    beq.w Redraw

    ; The letter of a drive is a capital, but that of the cartridge is a small `c`.
    move.l a6,[a7]
    addi.l #Frame::LETTER,[a7]
    move.w #2,-[a7]
    move.l a5,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    cmpi.b #'c',[Frame::LETTER,a6]
    beq TestLetter
    move.b [Frame::LETTER,a6],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    move.b d0,[Frame::LETTER,a6]

    ; A drive needs a letter. With another letter it becomes a new icon.
    TestLetter:
    tst.w [Frame::HAS_KIND_BUTTONS,a6]
    beq TestIfNew
    move.w #3,[a7]
    move.w #IconDialog::DRIVE,-[a7]
    move.l a5,-[a7]
    CallGem FindSelected
    addq.l #6,a7
    move.w d0,[Frame::KIND_BUTTON,a6]
    bne TestIfNew
    tst.b [Frame::LETTER,a6]
    beq WithoutLetter
    cmpi.b #' ',[Frame::LETTER,a6]
    bne TestNewLetter
    WithoutLetter:
    move.w #DesktopText::NO_LETTER,[a7]
    CallGem ShowPlainAlert
    bra.w Show
    bra TestIfNew
    TestNewLetter:
    cmp.w #DesktopKind::DRIVE,d7
    bne TestIfNew
    move.b [Frame::LETTER,a6],d0
    ext.w d0
    cmp.b [Frame::OLD_LETTER,a6],d0
    bne TakeIcon
    TestIfNew:
    tst.w [HasSelectedObject]
    bne Change
    TakeIcon:
    CallGem TakeFreeIcon
    move.w d0,d6
    cmp.w #-1,d6
    bne Change
    move.w #DesktopText::NO_MORE_ICONS,[a7]
    CallGem ShowPlainAlert
    bra.w Redraw

    ; Give the icon the shape, the name, the letter and the kind.
    Change:
    move.w #1,[Frame::IS_CHANGED,a6]
    movea.l a3,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    movea.l [ScreenObject::DETAILS,a0],a4
    move.l a4,[a7]
    move.w d5,-[a7]
    CallGem GetIconShape
    addq.l #2,a7
    move.l d0,-[a7]
    CallNear CopyIconShape
    addq.l #4,a7
    move.w d6,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.w d5,[DesktopIcon::SHAPE,a0]
    move.l [IconDetails::LABEL,a4],[a7]
    movea.l [IconDialog::NAME * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.l [a0],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    tst.w [Frame::HAS_KIND_BUTTONS,a6]
    beq NoDriveLetter
    tst.w [Frame::KIND_BUTTON,a6]
    bne SetTrash
    moveq #DesktopKind::DRIVE,d7
    move.b [Frame::LETTER,a6],[IconDetails::LETTER + 1,a4]
    bra KindDone
    SetTrash:
    cmpi.w #1,[Frame::KIND_BUTTON,a6]
    bne UsePrinter
    moveq #DesktopKind::TRASH,d0
    bra KindChosen
    UsePrinter:
    moveq #DesktopKind::PRINTER,d0
    KindChosen:
    move.w d0,d7
    clr.b [IconDetails::LETTER + 1,a4]
    KindDone:
    bra KeepKind
    NoDriveLetter:
    clr.b [IconDetails::LETTER + 1,a4]
    KeepKind:
    move.w d6,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.w d7,[a0]

    ; Draw its place again.
    Redraw:
    tst.w [Frame::IS_CHANGED,a6]
    beq GoOn
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::X,a3,d0.l],d0
    add.w [ScreenObject::X,a3],d0
    move.w d0,[Frame::AREA,a6]
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::Y,a3,d0.l],d0
    add.w [ScreenObject::Y,a3],d0
    move.w d0,[Frame::AREA_Y,a6]
    movea.l a3,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::WIDTH,a0],[Frame::AREA_WIDTH,a6]
    movea.l a3,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::HEIGHT,a0],[Frame::AREA_HEIGHT,a6]
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    GoOn:
    tst.w [Frame::IS_ENDED,a6]
    bne Hide
    addq.w #1,[Frame::NEXT,a6]
    move.l a6,[a7]
    addi.l #Frame::NEXT,[a7]
    move.l a3,-[a7]
    move.w [Frame::NEXT,a6],-[a7]
    CallGem FindSelectedObject
    addq.l #6,a7
    tst.w d0
    beq Hide
    move.w [Frame::NEXT,a6],d6
    TestIfMore:
    bra.w NextIcon
    Hide:
    move.w #DesktopTree::ICON,[a7]
    CallGem HideDialog
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Copies the shape of an icon: its pictures, its letter and the letter's place, but not its text.
;; In: a7 = the stack, with the return address, the address of the <IconDetails>, and that for the copy
.proc CopyIconShape
    .enum Frame
        FROM = 8
        TO = $C
    .endenum
    ; A5: the address of the <IconDetails>. A4: that for the copy.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::FROM,a6],a5
    movea.l [Frame::TO,a6],a4
    move.l [a5],[a4]
    move.l [IconDetails::PICTURE,a5],[IconDetails::PICTURE,a4]
    move.b [IconDetails::LETTER,a5],[IconDetails::LETTER,a4]
    move.b [IconDetails::LETTER + 1,a5],[IconDetails::LETTER + 1,a4]
    move.w [IconDetails::LETTER_X,a5],[IconDetails::LETTER_X,a4]
    move.w [IconDetails::LETTER_Y,a5],[IconDetails::LETTER_Y,a4]
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Shows the dialog about which icon files or folders of some name have in the windows.
.proc InstallWindowIcon
    .enum Frame
        LOCALS = -$36
        PATH = -$36
        FIELD = -$32
        NAME = -$24
        ICON = -$16
        HAS_MORE = -$12
        FLAGS = -$10
        KIND = -$C
        ITEM_KIND = -$A
        IS_ENDED = -8
        SHAPE = -6
        SHAPE_COUNT = -4
        ANSWER = -2
    .endenum
    ; A5: the address of the <InstalledProgram>. A4: the dialog's tree.
    link a6,#Frame::LOCALS

    ; Start with the first selected item.
    movem.l d7/a4-a5,-[a7]
    move.w #DesktopTree::WINDOW_ICON,[a7]
    CallGem GetTree
    movea.l d0,a4
    move.w [IconShapeCount],[Frame::SHAPE_COUNT,a6]
    clr.w [Frame::IS_ENDED,a6]
    move.l a6,[a7]
    addi.l #Frame::ITEM_KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    move.w #1,[Frame::HAS_MORE,a6]
    bra.w TestIfMore

    ; Start without a name, with the button for files chosen and both buttons to choose from.
    NextItem:
    move.l [WindowIconDialog::SHAPE * ScreenObject::SIZE + ScreenObject::DETAILS,a4],[Frame::ICON,a6]
    move.l #NoLabel,[a7]
    move.w #WindowIconDialog::NAME,-[a7]
    move.l a4,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    clr.w [WindowIconDialog::FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a4]
    move.w #ObjectState::SELECTED,[WindowIconDialog::FILE * ScreenObject::SIZE + ScreenObject::STATE,a4]
    move.w #GROUP_BUTTON,[WindowIconDialog::FOLDER * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    move.w #GROUP_BUTTON,[WindowIconDialog::FILE * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    clr.w [Frame::FLAGS,a6]
    tst.w [HasSelection]
    beq.w NoItem

    ; With an item, the name is the item's, and can't be typed; it is a folder or a file.
    clr.w [WindowIconDialog::NAME * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    cmpi.w #DesktopKind::WINDOW_FOLDER,[Frame::ITEM_KIND,a6]
    bne IsFile
    move.w #ObjectState::SELECTED,[WindowIconDialog::FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a4]
    move.w #ObjectState::DISABLED,[WindowIconDialog::FILE * ScreenObject::SIZE + ScreenObject::STATE,a4]
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyFolderName
    addq.l #4,a7
    bra FindShape
    IsFile:
    move.w #ObjectState::DISABLED,[WindowIconDialog::FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a4]
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem FindNameInPath
    addq.l #4,a7
    move.l d0,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; Take the shape that such items have.
    FindShape:
    clr.w [WindowIconDialog::FOLDER * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    clr.w [WindowIconDialog::FILE * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    move.l a6,[a7]
    subq.l #6,[a7]
    cmpi.w #DesktopKind::WINDOW_FOLDER,[Frame::ITEM_KIND,a6]
    bne FindForFile
    clr.w -[a7]
    bra Find
    FindForFile:
    move.w #-1,-[a7]
    Find:
    move.l a6,-[a7]
    addi.l #Frame::FIELD,[a7]
    CallGem FindIconFor
    addq.l #6,a7
    movea.l d0,a5
    move.w [InstalledProgram::FLAGS,a5],[Frame::FLAGS,a6]
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.w #WindowIconDialog::NAME,-[a7]
    move.l a4,-[a7]
    CallGem SetNameField
    addq.l #6,a7
    bra ShowShape

    ; Without one, the user types the name.
    NoItem:
    clr.w [Frame::SHAPE,a6]
    move.w #ObjectFlag::EDITABLE,[WindowIconDialog::NAME * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    clr.b [Frame::FIELD,a6]
    ShowShape:
    move.l [Frame::ICON,a6],[a7]
    move.w [Frame::SHAPE,a6],-[a7]
    CallGem GetIconShape
    addq.l #2,a7
    move.l d0,-[a7]
    CallNear CopyIconShape
    addq.l #4,a7
    movea.l [Frame::ICON,a6],a0
    clr.b [IconDetails::LETTER + 1,a0]
    move.w #DesktopTree::WINDOW_ICON,[a7]
    CallGem ShowDialog
    bra.w AskAgain

    ; Which button is it? The name and the kind are read first.
    Ask:
    clr.w [a7]
    move.l a4,-[a7]
    CallGem AskInDialog
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.w #WindowIconDialog::NAME,-[a7]
    move.l a4,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FIELD,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    btst #0,[WindowIconDialog::FILE * ScreenObject::SIZE + ScreenObject::STATE + 1,a4] ; <ObjectState::SELECTED>
    beq KindIsFolder
    move.w #ProgramKind::FILE_ICON,[Frame::KIND,a6]
    bra TestEarlier
    KindIsFolder:
    clr.w [Frame::KIND,a6]
    TestEarlier:
    cmpi.w #WindowIconDialog::EARLIER,[Frame::ANSWER,a6]
    bne TestLater
    tst.w [Frame::SHAPE,a6]
    beq IsFirst
    subq.w #1,[Frame::SHAPE,a6]
    bra ShowNextShape
    IsFirst:
    bra.w AskAgain
    TestLater:
    cmpi.w #WindowIconDialog::LATER,[Frame::ANSWER,a6]
    bne TestButton
    move.w [Frame::SHAPE,a6],d0
    addq.w #1,d0
    cmp.w [Frame::SHAPE_COUNT,a6],d0
    bge IsLast
    addq.w #1,[Frame::SHAPE,a6]

    ; Draw it, and wait so that a held button doesn't run through them.
    ShowNextShape:
    move.l [Frame::ICON,a6],[a7]
    move.w [Frame::SHAPE,a6],-[a7]
    CallGem GetIconShape
    addq.l #2,a7
    move.l d0,-[a7]
    CallNear CopyIconShape
    addq.l #4,a7
    movea.l [Frame::ICON,a6],a0
    clr.b [IconDetails::LETTER + 1,a0]
    move.w [DesktopSpace + Rectangle::HEIGHT],[a7]
    move.w [DesktopSpace + Rectangle::WIDTH],-[a7]
    move.w [DesktopSpace + Rectangle::Y],-[a7]
    move.w [DesktopSpace],-[a7]
    move.w #1,-[a7]
    move.w #WindowIconDialog::SHAPE_BOX,-[a7]
    move.l a4,-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    CallNear WaitForClickSpeed
    IsLast:
    bra.w AskAgain
    TestButton:
    move.w [Frame::ANSWER,a6],d0
    bra.w ChooseButton
    Cancel:
    move.w #1,[Frame::IS_ENDED,a6]
    bra.w ButtonDone

    ; Remove the record with this name and kind.
    Remove:
    tst.b [Frame::NAME,a6]
    beq.w ButtonDone
    movea.l [ProgramList],a5
    bra TestIfAllRecords
    TestRecord:
    move.w [a5],d0
    cmp.w [Frame::KIND,a6],d0
    bne NextRecord
    move.l a5,[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq NextRecord
    move.l a5,[a7]
    CallGem RemoveProgram
    bra TestIfRemoved
    NextRecord:
    movea.l [InstalledProgram::NEXT,a5],a5
    TestIfAllRecords:
    move.l a5,d0
    bne TestRecord
    TestIfRemoved:
    move.l a5,d0
    bne RemoveDone
    move.w #DesktopText::NO_SUCH_ICON,[a7]
    CallGem ShowPlainAlert
    RemoveDone:
    bra.w ButtonDone

    ; Change the record with this name and kind, or make a new one.
    Install:
    tst.b [Frame::NAME,a6]
    beq.w InstallDone
    movea.l [ProgramList],a5
    bra TestIfAllNames
    TestSameName:
    move.w [a5],d0
    cmp.w [Frame::KIND,a6],d0
    bne NextSameName
    move.l a5,[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne UseRecord
    NextSameName:
    movea.l [InstalledProgram::NEXT,a5],a5
    TestIfAllNames:
    move.l a5,d0
    bne TestSameName
    UseRecord:
    move.l a5,d0
    bne FillRecord
    CallGem AddProgram
    movea.l d0,a5
    move.l a5,d0
    bne FillRecord
    move.w #DesktopText::NO_MORE_ICONS,[a7]
    CallGem ShowPlainAlert
    bra ButtonDone
    FillRecord:
    clr.w [InstalledProgram::SHAPE,a5]
    clr.w [InstalledProgram::DOCUMENT_SHAPE,a5]
    move.w [Frame::FLAGS,a6],[InstalledProgram::FLAGS,a5]
    move.w [Frame::KIND,a6],[a5]
    move.l a5,[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a5,[a7]
    addq.l #InstalledProgram::PATH,[a7]
    move.l #NoLabel,-[a7]
    CallGem KeepPath
    addq.l #4,a7
    move.w [Frame::SHAPE,a6],[InstalledProgram::DOCUMENT_SHAPE,a5]
    move.w [Frame::SHAPE,a6],[InstalledProgram::SHAPE,a5]
    InstallDone:
    bra ButtonDone
    ChooseButton:
    cmp.w #WindowIconDialog::REMOVE,d0
    beq.w Remove
    cmp.w #WindowIconDialog::INSTALL,d0
    beq.w Install
    cmp.w #WindowIconDialog::CANCEL,d0
    beq.w Cancel
    ButtonDone:
    bra GoOn
    AskAgain:
    bra.w Ask
    GoOn:
    tst.w [Frame::IS_ENDED,a6]
    bne Hide
    tst.w [HasSelection]
    beq NoMore
    move.l a6,[a7]
    addi.l #Frame::ITEM_KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetNextSelected
    addq.l #4,a7
    move.w d0,[Frame::HAS_MORE,a6]
    bra TestIfMore
    NoMore:
    bra Hide
    TestIfMore:
    tst.w [Frame::HAS_MORE,a6]
    bne.w NextItem

    ; The windows' icons may all have changed.
    Hide:
    move.w #DesktopTree::WINDOW_ICON,[a7]
    CallGem HideDialog
    move.w #1,[a7]
    clr.w -[a7]
    CallGem RenewAllWindows
    addq.l #2,a7
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Gives each drive an icon on the desktop, and takes those of drives that don't exist.
.proc InstallDevices
    .enum Frame
        LOCALS = -8
        DRIVES = -8
        HAS_REMOVED = -4
        HAS_NEW = -2
    .endenum
    ; D7: the icon, and then the drive. D6: the drive's letter. A5: the desktop's tree.
    link a6,#Frame::LOCALS

    ; Which drives are there?
    movem.l d5-d7/a5,-[a7]
    move.l #ChangedDrives,[a7]
    clr.w -[a7]
    move.w #DRIVE_LETTERS,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    movea.l [DesktopTreeAddress],a5
    clr.w [Frame::HAS_REMOVED,a6]
    move.w #BIOS_DRIVES,[a7]
    CallGem AskDesktopBios
    move.l d0,[Frame::DRIVES,a6]
    moveq #1,d7
    bra.w TestIfAllIcons

    ; Note each drive that has an icon already.
    TestIcon:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #7,[ScreenObject::FLAGS + 1,a0] ; <ObjectFlag::HIDDEN>
    bne NextIcon
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    cmpi.w #5,[a0]
    bne NextIcon
    movea.l [DesktopIcons],a0
    move.w d7,d1
    muls #DesktopIcon::SIZE,d1
    move.b [DesktopIcon::ICON + IconDetails::LETTER + 1,a0,d1.l],d0
    ext.w d0
    move.w d0,d6
    cmp.w #'A' + DRIVE_LETTERS - 1,d6
    bgt NextIcon
    cmp.w #'A',d6
    blt NextIcon

    ; And hide the icon when the drive isn't there.
    movea.w d6,a0
    adda.l #ChangedDrives,a0
    move.b #1,[-'A',a0]
    move.l [Frame::DRIVES,a6],d0
    move.w d6,d1
    add.w #-'A' & $FFFF,d1
    asr.l d1,d0
    and.l #1,d0
    bne NextIcon
    move.w #1,[Frame::HAS_REMOVED,a6]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    NextIcon:
    addq.w #1,d7
    TestIfAllIcons:
    cmp.w [DesktopObjectCount],d7
    ble.w TestIcon

    ; The cartridge gets an icon when there are programs on it.
    clr.w [Frame::HAS_NEW,a6]
    CallGem FindCartridgePrograms
    tst.w d0
    beq BeginDrives
    move.l #DriveText,[a7]
    move.w #DesktopKind::DRIVE,-[a7]
    clr.w -[a7]
    move.w #'c',-[a7]
    CallGem AddIcon
    addq.l #6,a7
    cmp.w #-1,d0
    beq BeginDrives
    move.w #1,[Frame::HAS_NEW,a6]
    BeginDrives:
    clr.w d7
    bra TestIfAllDrives

    ; Give an icon to each drive that is there and has none.
    TestDrive:
    movea.l #ChangedDrives,a0
    tst.b [0,a0,d7.w]
    bne NextDrive
    btst #0,[Frame::DRIVES + 3,a6]
    beq NextDrive
    move.l #DriveText,[a7]
    move.w #DesktopKind::DRIVE,-[a7]
    clr.w -[a7]
    move.w d7,-[a7]
    addi.w #'A',[a7]
    CallGem AddIcon
    addq.l #6,a7
    cmp.w #-1,d0
    beq IconsAreFull
    move.w #1,[Frame::HAS_NEW,a6]
    bra NextDrive
    IconsAreFull:
    move.w #DesktopText::NO_MORE_ICONS,[a7]
    CallGem ShowPlainAlert
    bra TestIfChanged
    NextDrive:
    move.l [Frame::DRIVES,a6],d0
    asr.l #1,d0
    move.l d0,[Frame::DRIVES,a6]
    addq.w #1,d7
    TestIfAllDrives:
    cmp.w #$20,d7
    blt TestDrive
    TestIfChanged:
    tst.w [Frame::HAS_NEW,a6]
    bne ShowDesktop
    tst.w [Frame::HAS_REMOVED,a6]
    beq Return
    ShowDesktop:
    clr.w [a7]
    move.l #DesktopSpace,-[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Counts for a while: longer, the lower the number of the speed of double clicks is.
.proc WaitForClickSpeed
    .enum Frame
        LOCALS = -$C
        LIMIT = -8
        COUNTER = -4
    .endenum
    link a6,#Frame::LOCALS

    ; 100000 turns, divided by the speed's number unless that is 0.
    move.l #$186A0,[Frame::LIMIT,a6]
    clr.w [a7]
    clr.w -[a7]
    CallGem SetClickSpeedAndYield
    addq.l #2,a7
    ext.l d0
    move.l d0,[Frame::COUNTER,a6]
    tst.l [Frame::COUNTER,a6]
    beq BeginCount
    move.l [Frame::COUNTER,a6],-[a7]
    move.l [Frame::LIMIT,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,[Frame::LIMIT,a6]
    BeginCount:
    clr.l [Frame::COUNTER,a6]
    bra TestIfDone
    CountOn:
    addq.l #1,[Frame::COUNTER,a6]
    TestIfDone:
    move.l [Frame::COUNTER,a6],d0
    cmp.l [Frame::LIMIT,a6],d0
    blt CountOn
    ReturnGem 0
.endproc

;; Gets the memory for 48 more installed programs.
;; Out: d0 = 1, or 0 when there is not enough memory
.proc MakePrograms
    .enum Frame
        LOCALS = -4
        NEXT = -4
    .endenum
    ; D7: the program. A5: the new memory. A4: the address of the <InstalledProgram> there.
    link a6,#Frame::LOCALS

    ; The new memory is for all programs, the old ones too.
    movem.l d6-d7/a4-a5,-[a7]
    addi.w #PROGRAMS_MORE,[ProgramCount]
    clr.w d0
    move.w [ProgramCount],d0
    mulu #InstalledProgram::SIZE,d0
    move.l d0,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a5
    move.l a5,d0
    bne BeginLinks
    clr.w d0
    bra.w Return
    BeginLinks:
    clr.w d7
    bra TestIfLinked

    ; Link the records to a list.
    LinkNext:
    move.l a5,d0
    clr.w d1
    move.w d7,d1
    addq.w #1,d1
    mulu #InstalledProgram::SIZE,d1
    add.l d1,d0
    movea.l a5,a1
    clr.w d2
    move.w d7,d2
    mulu #InstalledProgram::SIZE,d2
    adda.l d2,a1
    move.l d0,[InstalledProgram::NEXT,a1]
    addq.w #1,d7
    TestIfLinked:
    cmp.w [ProgramCount],d7
    bcs LinkNext

    ; The last one ends it.
    movea.l a5,a0
    clr.w d1
    move.w d7,d1
    subq.w #1,d1
    mulu #InstalledProgram::SIZE,d1
    adda.l d1,a0
    move.l #0,[InstalledProgram::NEXT,a0]
    tst.l [ProgramList]
    beq AllFree

    ; Copy the old programs to its start, but keep its own links.
    movea.l a5,a4
    bra TestIfAllCopied
    CopyProgram:
    move.l [InstalledProgram::NEXT,a4],[Frame::NEXT,a6]
    movea.l [ProgramList],a1
    movea.l a4,a0
    moveq #$15,d0
    CopyWord:
    move.w [a1]+,[a0]+
    dbf d0,CopyWord
    move.l [Frame::NEXT,a6],[InstalledProgram::NEXT,a4]
    movea.l [ProgramList],a0
    move.l [InstalledProgram::NEXT,a0],[ProgramList]
    tst.l [ProgramList]
    bne NextProgram

    ; What is left becomes the list of free records.
    move.l [InstalledProgram::NEXT,a4],[FreePrograms]
    clr.l [InstalledProgram::NEXT,a4]
    bra TestIfAllCopied
    NextProgram:
    movea.l [InstalledProgram::NEXT,a4],a4
    TestIfAllCopied:
    tst.l [ProgramList]
    bne CopyProgram
    move.l a5,[ProgramList]
    bra FreeOld
    AllFree:
    move.l a5,[FreePrograms]

    ; Give the old memory back.
    FreeOld:
    tst.l [ProgramMemory]
    beq KeepMemory
    move.l [ProgramMemory],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    KeepMemory:
    move.l a5,[ProgramMemory]
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Gets the memory for the paths of the icons and installed programs, and for the programs themselves.
;; Out: d0 = 1, or 0 when there is not enough memory
.proc PreparePrograms
    link a6,#-4
    move.l #KEPT_PATHS_ROOM,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[KeptPaths]
    move.l d0,[NextKeptPath]
    bne HasMemory
    MemoryIsFull:
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    clr.w d0
    bra Return
    HasMemory:
    move.l [NextKeptPath],d0
    add.l #KEPT_PATHS_ROOM,d0
    move.l d0,[KeptPathsEnd]
    CallNear MakePrograms
    tst.w d0
    bne Answer
    move.l [KeptPaths],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    bra MemoryIsFull
    Answer:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Copies a path into the memory for them, and keeps its address.
;; In: a7 = the stack, with the return address, the address of the path, which ends with a 0 or a `@`, and that for its
;;   new address
;; Out: d0 = the address behind the path, or, when it can't be kept and the new address is 0, that of the first letter
;;   that wasn't copied
.proc KeepPath
    .enum Frame
        LOCALS = -4
        COPY = -4
        PATH = 8
        KEPT = $C
    .endenum
    ; A5: the place in the path. A4: the place in the memory.
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]

    ; Without memory, or when it is full, there is no path.
    movea.l [Frame::PATH,a6],a5
    tst.l [KeptPaths]
    beq CannotKeep
    movea.l [NextKeptPath],a4
    move.l a4,[Frame::COPY,a6]
    TestIfFull:
    cmpa.l [KeptPathsEnd],a4
    bcs CopyLetter
    CannotKeep:
    movea.l [Frame::KEPT,a6],a0
    move.l #0,[a0]
    move.l a5,d0
    bra Return
    CopyLetter:
    cmpi.b #'@',[a5]
    bne CopyOther
    clr.b [a4]+
    addq.l #1,a5
    bra Kept
    CopyOther:
    move.b [a5],[a4]+
    tst.b [a5]+
    bne TestIfFull
    Kept:
    move.l a4,[NextKeptPath]
    movea.l [Frame::KEPT,a6],a0
    move.l [Frame::COPY,a6],[a0]
    move.l a5,d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Copies the paths that are in use to new memory, without the gaps that others have left.
;; Out: d0 = 1, or 0 when there is not enough memory
.proc CollectPaths
    .enum Frame
        LOCALS = -4
        NEW_ROOM = -4
    .endenum
    ; D7: the icon. A5: the desktop's tree. A4: the address of the <InstalledProgram>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]

    ; Get new memory of the same size.
    move.l #KEPT_PATHS_ROOM,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::NEW_ROOM,a6]
    tst.l [Frame::NEW_ROOM,a6]
    bne Collect
    move.w #DesktopText::COLLECTING_FAILED,[a7]
    CallGem ShowPlainAlert
    clr.w d0
    bra.w Return

    ; From here on, <KeepPath> puts the paths into the new memory.
    Collect:
    movea.l [DesktopTreeAddress],a5
    move.l [Frame::NEW_ROOM,a6],[NextKeptPath]
    move.l [NextKeptPath],d0
    add.l #KEPT_PATHS_ROOM,d0
    move.l d0,[KeptPathsEnd]
    moveq #1,d7
    bra TestIfAllIcons

    ; The paths of the icons that are shown.
    TestIcon:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmpi.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    beq NextIcon
    movea.l [DesktopIcons],a0
    move.w d7,d1
    muls #DesktopIcon::SIZE,d1
    tst.l [DesktopIcon::PATH,a0,d1.l]
    beq NextIcon
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    move.l d0,[a7]
    addi.l #DesktopIcon::PATH,[a7]
    movea.l [DesktopIcons],a0
    move.w d7,d1
    muls #DesktopIcon::SIZE,d1
    move.l [DesktopIcon::PATH,a0,d1.l],-[a7]
    CallNear KeepPath
    addq.l #4,a7
    NextIcon:
    addq.w #1,d7
    TestIfAllIcons:
    cmp.w [ScreenObject::LAST,a5],d7
    ble TestIcon

    ; Those of the programs.
    movea.l [ProgramList],a4
    bra TestIfAll
    KeepProgram:
    move.l a4,[a7]
    addq.l #InstalledProgram::PATH,[a7]
    move.l [InstalledProgram::PATH,a4],-[a7]
    CallNear KeepPath
    addq.l #4,a7
    movea.l [InstalledProgram::NEXT,a4],a4
    TestIfAll:
    move.l a4,d0
    bne KeepProgram

    ; Give back the old memory.
    move.l [KeptPaths],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [Frame::NEW_ROOM,a6],[KeptPaths]
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc
