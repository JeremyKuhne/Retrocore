; retrocore: style=strict
;; TOS 2.05 AND 2.06: HOW THE DESKTOP STARTS PROGRAMS
;;
;; Command lines, the files to show or to print, and what runs a program. Tos.asm describes the system as a whole.

;; Puts two texts together as a program's command line, with the length in front.
;; In: a7 = the stack, with the return address, the addresses of the second and of the first text, and that for the
;;   command line
;; Out: d0 = 1, or 0 when it is too long
.proc JoinCommand
    .enum Frame
        SECOND = 8
        FIRST = $C
        COMMAND = $10
    .endenum
    link a6,#-4
    move.l [Frame::FIRST,a6],[a7]
    CallGem MeasureText
    move.w d0,-[a7]
    move.l [Frame::SECOND,a6],-[a7]
    CallGem MeasureText
    addq.l #4,a7

    ; The length and the text need 128 bytes at most.
    add.w [a7]+,d0
    addq.w #1,d0
    cmp.w #START_TEXT_ROOM,d0
    blt Join
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    clr.w d0
    bra Return
    bra Return
    Join:
    move.l [Frame::COMMAND,a6],[a7]
    addq.l #1,[a7]
    move.l [Frame::FIRST,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::COMMAND,a6],[a7]
    addq.l #1,[a7]
    move.l [Frame::SECOND,a6],-[a7]
    CallGem AppendText
    addq.l #4,a7

    ; Put the length in front.
    move.l [Frame::COMMAND,a6],-[a7]
    move.l [Frame::COMMAND,a6],-[a7]
    addq.l #1,[a7]
    CallGem MeasureText
    addq.l #4,a7
    movea.l [a7]+,a0
    move.b d0,[a0]
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Makes a text a program's command line, with the length in front.
;; In: a7 = the stack, with the return address, the addresses of the text, and that for the command line
;; Out: d0 = 1, or 0 when it is too long
.proc MakeCommand
    .enum Frame
        TEXT = 8
        COMMAND = $C
    .endenum
    link a6,#-4
    move.l [Frame::COMMAND,a6],[a7]
    move.l #NoLabel,-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallNear JoinCommand
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Shows a file on the whole screen, and has the desktop drawn again.
;; In: a7 = the stack, with the return address, the path's address
.proc ShowFile
    .enum Frame
        PATH = 8
    .endenum
    link a6,#-4

    ; Take away the menu bar and the pointer, and clear the screen.
    clr.w [a7]
    move.l [DesktopMenu],-[a7]
    CallGem ShowMenuBarAndYield
    addq.l #4,a7
    CallGem HideVdiMouse
    CallGem EnterTextScreen

    ; The last line is for the question to go on.
    move.l #ViewerRows,[a7]
    CallGem GetTextRows
    subq.w #1,[ViewerRows]
    clr.w [a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem TypeFile
    addq.l #4,a7

    ; Bring all back, and have the windows draw what was covered.
    CallGem LeaveTextScreen
    clr.w [a7]
    CallGem ShowVdiMouse
    move.w #1,[a7]
    move.l [DesktopMenu],-[a7]
    CallGem ShowMenuBarAndYield
    addq.l #4,a7
    move.w [DesktopSpace + Rectangle::HEIGHT],[a7]
    move.w [DesktopSpace + Rectangle::WIDTH],-[a7]
    move.w [DesktopSpace + Rectangle::Y],-[a7]
    move.w [DesktopSpace],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #3,-[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7
    CallGem WaitForDesktopEvent
    ReturnGem 0
.endproc

;; Shows the dialog that names the file that is printed, without a name.
.proc ShowPrintDialog
    link a6,#-4
    move.l #NoLabel,[a7]
    move.w #1,-[a7]
    move.w #DesktopTree::PRINT,-[a7]
    CallGem GetTree
    addq.l #2,a7
    move.l d0,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #DesktopTree::PRINT,[a7]
    CallGem ShowDialog
    ReturnGem 0
.endproc

;; Prints a file, and shows its name in the dialog.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = what <TypeFile> answers: 0 to print no more
.proc PrintFile
    .enum Frame
        PATH = 8
    .endenum
    link a6,#-4
    movem.l d7/a5,-[a7]
    move.w #DesktopTree::PRINT,[a7]
    CallGem GetTree
    movea.l d0,a5
    move.l [Frame::PATH,a6],[a7]
    CallGem FindNameInPath
    move.l d0,[a7]
    move.w #PrintDialog::NAME,-[a7]
    move.l a5,-[a7]
    CallGem SetNameField
    addq.l #6,a7
    move.w #PrintDialog::NAME,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    move.w #1,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem TypeFile
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Prints the selected files and programs, and takes the selection from each.
.proc PrintSelection
    .enum Frame
        LOCALS = -$18
        AREA = -$14
        PATH = -$C
        IS_ON_DESKTOP = -8
        IS_SHOWN = -6
        KIND = -4
        HAS_MORE = -2
    .endenum
    link a6,#Frame::LOCALS

    ; Where are the icons that will be drawn again?
    move.w [IconOutlineBottom],[a7]
    move.w [IconOutlineEnd],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    move.l [DesktopTreeAddress],-[a7]
    CallGem FindSelectedArea
    adda.l #10,a7
    move.w d0,[Frame::IS_ON_DESKTOP,a6]
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    move.w d0,[Frame::HAS_MORE,a6]
    clr.w [Frame::IS_SHOWN,a6]
    move.w #1,[a7]
    CallGem ShowBusy
    bra TestIfMore

    ; Only files and programs can be printed.
    NextItem:
    cmpi.w #DesktopKind::FILE,[Frame::KIND,a6]
    beq TestDialog
    cmpi.w #DesktopKind::WINDOW_FILE,[Frame::KIND,a6]
    bne ItemDone
    TestDialog:
    tst.w [Frame::IS_SHOWN,a6]
    bne Print
    move.w #1,[Frame::IS_SHOWN,a6]
    CallNear ShowPrintDialog
    Print:
    move.l [Frame::PATH,a6],[a7]
    CallNear PrintFile
    tst.w d0
    beq Finish
    ItemDone:
    CallGem DeselectItem
    CallGem AskToGoOn
    tst.w d0
    beq Finish
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetNextSelected
    addq.l #4,a7
    move.w d0,[Frame::HAS_MORE,a6]
    TestIfMore:
    tst.w [Frame::HAS_MORE,a6]
    bne NextItem
    Finish:
    tst.w [Frame::IS_SHOWN,a6]
    beq Redraw
    move.w #DesktopTree::PRINT,[a7]
    CallGem HideDialog
    Redraw:
    tst.w [SelectionIsInWindow]
    bne RedrawWindow
    tst.w [Frame::IS_ON_DESKTOP,a6]
    beq IconsDrawn
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    IconsDrawn:
    bra EndBusy
    RedrawWindow:
    move.l [SelectedWindow],[a7]
    CallGem RenewWindow
    EndBusy:
    clr.w [a7]
    CallGem ShowBusy
    ReturnGem 0
.endproc

;; Asks for a program with its command line, and starts it.
.proc RunCommand
    .enum Frame
        LOCALS = -6
        ARGUMENTS = -6
        IS_GEM = -2
    .endenum
    link a6,#Frame::LOCALS

    ; Ask for the command.
    movem.l d7/a5,-[a7]
    move.w #DesktopTree::COMMAND,[a7]
    CallGem GetTree
    movea.l d0,a5
    move.l #NoLabel,[a7]
    move.w #CommandDialog::COMMAND,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    clr.w [a7]
    move.w #DesktopTree::COMMAND,-[a7]
    CallGem RunDesktopDialog
    addq.l #2,a7
    cmp.w #CommandDialog::OK,d0
    bne.w Return
    move.l #CommandText,[a7]
    move.w #CommandDialog::COMMAND,-[a7]
    move.l a5,-[a7]
    CallGem GetDialogText
    addq.l #6,a7

    ; The program is GEM's or not, and its arguments follow the first space.
    tst.b [CommandText]
    beq.w Return
    btst #0,[CommandDialog::USES_GEM * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq NotGem
    moveq #1,d0
    bra KeepIsGem
    NotGem:
    clr.w d0
    KeepIsGem:
    move.w d0,[Frame::IS_GEM,a6]
    move.w #' ',[a7]
    move.l #CommandText,-[a7]
    CallGem FindCharacter
    addq.l #4,a7
    move.l d0,[Frame::ARGUMENTS,a6]
    movea.l [Frame::ARGUMENTS,a6],a0
    tst.b [a0]
    beq NoArguments

    ; Cut the text at the space, and make the rest the command line.
    movea.l [Frame::ARGUMENTS,a6],a0
    clr.b [a0]
    addq.l #1,[Frame::ARGUMENTS,a6]
    move.l #CommandTail,[a7]
    move.l [Frame::ARGUMENTS,a6],-[a7]
    CallNear MakeCommand
    addq.l #4,a7
    tst.w d0
    beq Return
    bra TestDrive
    NoArguments:
    clr.b [CommandTail]

    ; GEMDOS's path wants a capital for the drive.
    TestDrive:
    cmpi.b #':',[CommandText + 1]
    bne Go
    move.b [CommandText],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    move.b d0,[CommandText]
    Go:
    move.w [UsesOwnFolder],[a7]
    move.w [Frame::IS_GEM,a6],-[a7]
    move.l #CommandTail,-[a7]
    move.l #CommandText,-[a7]
    CallNear StartProgram
    adda.l #10,a7
    Return:
    ReturnGem SAVED_A5
.endproc

;; Makes a path's folder GEMDOS's current one, and its drive the current drive.
;; In: a7 = the stack, with the return address, the path's address. It is changed for a moment
;; Out: d0 = 1, or 0 when it can't be done
.proc SetFolderOfPath
    .enum Frame
        PATH = 8
    .endenum
    ; D7: GEMDOS's answer. A5: the address of the path's last backslash.
    link a6,#0

    ; The cartridge has no folders.
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne TestIfRooted
    moveq #1,d0
    bra.w Return
    TestIfRooted:
    moveq #1,d7
    movea.l [Frame::PATH,a6],a0
    cmpi.b #BACKSLASH,[a0]
    bne TestDriveLetter

    ; A path that starts with `\` only sets the drive's root.
    move.l #FolderEnd,[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d0,d7
    bra.w TestError

    ; Without a drive or a `\` in front, nothing is set, and that is no failure.
    TestDriveLetter:
    movea.l [Frame::PATH,a6],a0
    cmpi.b #':',[1,a0]
    bne.w NoDriveGiven

    ; Take the drive, when there is a disk.
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    CallGem HasFiles
    tst.w d0
    beq FolderSet
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    move.w d0,[a7]
    addi.w #-'A' & $FFFF,[a7]
    move.w #GEMDOS_DSETDRV,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [Frame::PATH,a6],[a7]
    CallGem FindLastSlash

    ; The root needs its `\`; other folders go without the last one.
    movea.l d0,a5
    move.l [Frame::PATH,a6],d0
    addq.l #2,d0
    cmpa.l d0,a5
    bne SetFolder
    move.l #FolderEnd,[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d0,d7
    bra FolderSet
    SetFolder:
    clr.b [a5]
    move.l [Frame::PATH,a6],[a7]
    addq.l #2,[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d0,d7
    move.b #BACKSLASH,[a5]
    FolderSet:
    bra TestError
    NoDriveGiven:
    clr.w d7
    TestError:
    tst.w d7
    beq Answer
    clr.w d0
    bra Return
    Answer:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Starts a program, or for a document the program that is installed for it, with the document's path or name for its
;; command line. A document without such a program is shown or printed.
;; In: a7 = the stack, with the return address, the path's address; the address of the <DesktopWindow> that gives it, or
;;   0; the item's place, a word; and the address of the command line that the program gets, with its length in front
.proc StartFile
    .enum Frame
        LOCALS = -$26
        PROGRAM = -$26
        ARGUMENTS = -$22
        TREE = -$10
        BUTTON = -$C
        IN_OWN_FOLDER = -$A
        FULL_PATH = -8
        IS_GEM = -6
        IS_DOCUMENT = -4
        KIND = -2
        PATH = 8
        WINDOW = $C
        PLACE = $10
        COMMAND = $12
    .endenum
    link a6,#Frame::LOCALS

    ; Is it a program, or a document of one? A document starts its program and is the argument.
    movem.l d7/a5,-[a7]
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem FindProgramFor
    addq.l #4,a7
    movea.l d0,a5
    move.w [a5],[Frame::KIND,a6]
    tst.w [Frame::IS_DOCUMENT,a6]
    beq TakeProgram
    movea.l [InstalledProgram::PATH,a5],a0
    tst.b [a0]
    beq TakeProgram
    move.l [Frame::PATH,a6],[Frame::ARGUMENTS,a6]
    move.l [InstalledProgram::PATH,a5],[Frame::PROGRAM,a6]
    bra FindChoices

    ; A program gets what was dropped on it.
    TakeProgram:
    movea.l [Frame::COMMAND,a6],a0
    tst.b [a0]
    beq NoArgument
    move.l [Frame::COMMAND,a6],d0
    addq.l #1,d0
    bra KeepArgument
    NoArgument:
    move.l #NoLabel,d0
    KeepArgument:
    move.l d0,[Frame::ARGUMENTS,a6]
    move.l [Frame::PATH,a6],[Frame::PROGRAM,a6]

    ; The path and the folder that the program gets: the choices of its own record, or the preferences.
    FindChoices:
    move.l [InstalledProgram::PATH,a5],[a7]
    move.l [Frame::PROGRAM,a6],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq TakePreferences
    btst #1,[InstalledProgram::FLAGS + 1,a5]
    beq PassesName
    moveq #1,d0
    bra SetPath
    PassesName:
    clr.w d0
    SetPath:
    move.w d0,[Frame::FULL_PATH,a6]
    btst #0,[InstalledProgram::FLAGS + 1,a5]
    beq InTopWindow
    moveq #1,d0
    bra KeepFolder
    InTopWindow:
    clr.w d0
    KeepFolder:
    move.w d0,[Frame::IN_OWN_FOLDER,a6]
    bra TestPath
    TakePreferences:
    move.w [PassesFullPath],[Frame::FULL_PATH,a6]
    move.w [UsesOwnFolder],[Frame::IN_OWN_FOLDER,a6]
    TestPath:
    tst.w [Frame::FULL_PATH,a6]
    bne MakeArguments
    move.l [Frame::ARGUMENTS,a6],[a7]
    CallGem FindNameInPath
    move.l d0,[Frame::ARGUMENTS,a6]

    ; Its parameters come first.
    MakeArguments:
    move.l #CommandTail,[a7]
    move.l a5,-[a7]
    addi.l #InstalledProgram::PARAMETERS,[a7]
    move.l [Frame::ARGUMENTS,a6],-[a7]
    CallNear JoinCommand
    addq.l #8,a7
    tst.w d0
    beq.w Return
    move.w #1,[Frame::IS_GEM,a6]
    move.w [Frame::KIND,a6],d0
    bra.w ChooseKind

    ; A document without a program: ask whether to show or to print it.
    OnDocument:
    clr.w [a7]
    CallGem ShowPlainAlert
    move.w d0,[Frame::BUTTON,a6]
    cmp.w #2,d0
    bne TestIfShown
    move.w #1,[a7]
    CallGem ShowBusy
    CallNear ShowPrintDialog
    move.l [Frame::PROGRAM,a6],[a7]
    CallNear PrintFile
    clr.w [a7]
    CallGem ShowBusy
    move.w #DesktopTree::PRINT,[a7]
    CallGem HideDialog
    bra DocumentDone
    TestIfShown:
    cmpi.w #1,[Frame::BUTTON,a6]
    bne DocumentDone
    move.l [Frame::PROGRAM,a6],[a7]
    CallNear ShowFile
    DocumentDone:
    bra.w Return
    OnTosParameters:
    clr.w [Frame::IS_GEM,a6]

    ; Ask for the parameters, unless there is an argument already.
    OnGemParameters:
    tst.w [Frame::IS_DOCUMENT,a6]
    bne.w OpenIt
    movea.l [Frame::ARGUMENTS,a6],a0
    tst.b [a0]
    bne.w OpenIt
    move.w #DesktopTree::OPEN,[a7]
    CallGem GetTree
    move.l d0,[Frame::TREE,a6]
    move.l [Frame::PROGRAM,a6],[a7]
    CallGem FindNameInPath
    move.l d0,[Frame::ARGUMENTS,a6]
    move.l [Frame::ARGUMENTS,a6],[a7]
    move.w #1,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetNameField
    addq.l #6,a7
    move.l a5,[a7]
    addi.l #InstalledProgram::PARAMETERS,[a7]
    move.w #OpenDialog::PARAMETERS,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    clr.w [a7]
    move.w #DesktopTree::OPEN,-[a7]
    CallGem RunDesktopDialog
    addq.l #2,a7
    cmp.w #OpenDialog::CANCEL,d0
    beq.w Return

    ; The text of the dialog is the command line.
    movea.l [Frame::TREE,a6],a0
    movea.l [OpenDialog::PARAMETERS * ScreenObject::SIZE + ScreenObject::DETAILS,a0],a0
    move.l [a0],[Frame::ARGUMENTS,a6]
    move.l #CommandTail,[a7]
    move.l [Frame::ARGUMENTS,a6],-[a7]
    CallNear MakeCommand
    addq.l #4,a7
    tst.w d0
    beq.w Return
    bra OpenIt
    OnTos:
    clr.w [Frame::IS_GEM,a6]
    bra OpenIt
    OnGem:
    bra OpenIt
    WrongKind:
    move.w #DesktopText::BAD_KIND,[a7]
    CallGem ShowPlainAlert
    bra Return
    bra OpenIt
    ChooseKind:
    subq.w #1,d0
    cmp.w #9,d0
    bhi WrongKind
    asl.w #2,d0
    movea.w d0,a0
    adda.l #StartRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; Draw the opening box, from an icon or from a window's item.
    OpenIt:
    move.w #1,[a7]
    move.w #1,-[a7]
    tst.l [Frame::WINDOW,a6]
    beq FromIcon
    clr.w -[a7]
    bra DrawBox
    FromIcon:
    move.w #1,-[a7]
    DrawBox:
    move.w [Frame::PLACE,a6],-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    CallGem DrawOpening
    adda.l #10,a7
    move.w [Frame::IN_OWN_FOLDER,a6],[a7]
    move.w [Frame::IS_GEM,a6],-[a7]
    move.l #CommandTail,-[a7]
    move.l [Frame::PROGRAM,a6],-[a7]
    bsr StartProgram
    adda.l #10,a7
    Return:
    ReturnGem SAVED_A5
.endproc

;; Has the AES start a program when the Desktop ends, which it then does. Before that it makes a folder the current one,
;; and keeps the Desktop's state.
;; In: a7 = the stack, with the return address, the path's address; that of the command line; and two words, 1 for a
;;   program with graphics, and 1 for the program's own folder or 0 for that of the window on top
.proc StartProgram
    .enum Frame
        PATH = 8
        COMMAND = $C
        IS_GEM = $10
        IN_OWN_FOLDER = $12
    .endenum
    link a6,#-4

    ; Is the program there?
    move.w #READABLE_FILES,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem LookForFile
    addq.l #4,a7
    tst.w d0
    beq TestLengths
    move.w #DesktopText::NOT_FOUND,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    bra.w Return
    TestLengths:
    move.w #1,[a7]
    CallGem ShowBusy
    move.l [Frame::COMMAND,a6],[a7]
    CallGem MeasureText
    cmp.w #START_TEXT_ROOM,d0
    bge TooLong
    move.l [Frame::PATH,a6],[a7]
    CallGem MeasureText
    cmp.w #START_TEXT_ROOM,d0
    blt ChooseFolder
    TooLong:
    move.w #DesktopText::PATH_TOO_LONG,[a7]
    CallGem ShowPlainAlert
    bra GiveUp
    ChooseFolder:
    tst.w [Frame::IN_OWN_FOLDER,a6]
    beq UseWindowFolder
    UseOwnFolder:
    move.l [Frame::PATH,a6],[a7]
    CallNear SetFolderOfPath
    tst.w d0
    beq NoFolder
    bra KeepState

    ; The top window's, but without a window its own too.
    UseWindowFolder:
    movea.l [FirstDesktopWindow],a0
    cmpi.w #-1,[DesktopWindow::HANDLE,a0]
    beq UseOwnFolder
    movea.l [FirstDesktopWindow],a0
    move.l [DesktopWindow::PATH,a0],[a7]
    CallNear SetFolderOfPath
    tst.w d0
    bne KeepState
    NoFolder:
    move.w #DesktopText::DIRECTORY_FAILED,[a7]
    CallGem ShowPlainAlert
    GiveUp:
    clr.w [a7]
    CallGem ShowBusy
    bra.w Return

    ; Keep the settings for the Desktop's next start.
    KeepState:
    clr.w [a7]
    CallGem WriteSettings
    .if TOS_VERSION >= $206
    tst.w d0
    beq GiveUp
    .endif

    ; Take the Desktop's background from the AES.
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #WindowField::DESKTOP,-[a7]
    clr.w -[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7

    ; Is it a program on the cartridge?
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne FromDisk
    CallGem FindCartridgePrograms
    tst.w d0
    beq NotOnCartridge
    move.w #1,[FromCartridge]
    bra CartridgeChecked
    NotOnCartridge:
    move.w #DesktopText::NO_CARTRIDGE,[a7]
    CallGem ShowPlainAlert
    bra Return
    CartridgeChecked:
    bra UseProgram
    FromDisk:
    clr.w [FromCartridge]

    ; End the command line, and tell the shell what to run.
    UseProgram:
    move.l [Frame::COMMAND,a6],[a7]
    CallGem MeasureText
    ext.l d0
    add.l [Frame::COMMAND,a6],d0
    movea.l d0,a0
    move.b #RETURN,[1,a0]
    move.l [Frame::COMMAND,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    clr.w -[a7]
    move.w [Frame::IS_GEM,a6],-[a7]
    move.w #1,-[a7]
    CallGem SetProgramToRunAndYield
    adda.l #10,a7
    move.w #EndReason::PROGRAM,[EndReasonNow]
    Return:
    ReturnGem 0
.endproc
