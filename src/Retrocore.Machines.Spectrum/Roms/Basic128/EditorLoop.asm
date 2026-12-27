; retrocore: style=strict

;; The editor of 128 BASIC, which is a screen editor: its menus, and the loop that gets a key and does what it says.

;; The editor's keys, for <FindKeyRoutine>.
EditorKeyRoutines:
    .byte 21
    KeyRoutine Key::UP, UpKey
    KeyRoutine Key::DOWN, DownKey
    KeyRoutine Key::LEFT, LeftKey
    KeyRoutine Key::RIGHT, RightKey
    KeyRoutine EditorKey::TEN_UP, TenUpKey
    KeyRoutine EditorKey::TEN_DOWN, TenDownKey
    KeyRoutine EditorKey::PREVIOUS_WORD, PreviousWordKey
    KeyRoutine EditorKey::NEXT_WORD, NextWordKey
    KeyRoutine EditorKey::FIRST_LINE, FirstLineKey
    KeyRoutine EditorKey::LAST_LINE, LastLineKey
    KeyRoutine EditorKey::LINE_START, LineStartKey
    KeyRoutine EditorKey::LINE_END, LineEndKey
    KeyRoutine EditorKey::DELETE_RIGHT, DeleteRightKey
    KeyRoutine Key::DELETE, DeleteKey
    KeyRoutine EditorKey::DELETE_NEXT_WORD, DeleteNextWordKey
    KeyRoutine EditorKey::DELETE_WORD, DeleteWordKey
    KeyRoutine EditorKey::DELETE_TO_END, DeleteToEndKey
    KeyRoutine EditorKey::DELETE_TO_START, DeleteToStartKey
    KeyRoutine Key::ENTER, EnterKey
    KeyRoutine EditorKey::OTHER_SCREEN, UseOtherScreen
    KeyRoutine Key::EDIT, ShowMenu

;; The keys while a menu is shown, for <FindKeyRoutine>.
MenuKeyRoutines:
    .byte 4
    KeyRoutine Key::UP, MenuUp
    KeyRoutine Key::DOWN, MenuDown
    KeyRoutine Key::EDIT, ChooseItem
    KeyRoutine Key::ENTER, ChooseItem

;; Sets up the editor's variables, once.
.proc StartEditor
    CALL SetUpperScreen
    LD HL,0
    LD [LineAbove],HL
    LD A,1<<ROWS_FIXED|1<<MENU_SHOWN
    LD [EditorFlags],A
    LD HL,0
    LD [EditedLine],HL
    CALL SetRowStart
    CALL ResetKeys
    RET
.endproc

;; Starts the editor with its first menu.
.proc ShowMainMenu
    LD HL,EditorStack
    LD [OtherStack],HL
    CALL UseEditorStack
    LD A,SCREEN_STREAM
    CallBasic Basic48::OpenChannel
    WithScreen:
    LD HL,MainMenuRoutines
    LD [MenuRoutines],HL
    LD HL,MainMenu
    LD [MenuText],HL
    PUSH HL
    LD HL,EditorFlags
    SET MENU_SHOWN,[HL]
    RES DIGITS_WANTED,[HL]
    DEC HL                              ; HL = <MenuItem>
    LD [HL],0
    POP HL
    .if MODEL = MODEL_PLUS3
    XOR A
    .endif
    CALL DrawMenu
    JP ContinueEditor::MainLoop
.endproc

;; Goes back to the editor after a report. It waits for a key, so that the report can be read.
.proc ContinueEditor
    LD IX,EditorWindow
    LD HL,EditorStack
    LD [OtherStack],HL
    CALL UseEditorStack
    LD A,SCREEN_STREAM
    CallBasic Basic48::OpenChannel
    CALL SetKeyModes
    LD HL,Flags
    WaitForKey:
    BIT NEW_KEY,[HL]
    JR Z,WaitForKey
    LD HL,EditorFlags
    RES LINE_CHANGED,[HL]
    BIT EDIT_LOWER,[HL]
    JR NZ,ListProgram

    ; The report may have scrolled the banner away.
    LD A,[EditorMode]
    CP CALCULATOR_MODE
    JR Z,Calculator
    CP BASIC_MODE
    JP NZ,ShowMenuAgain                 ; the tape loader
    CALL ShowBasicBanner
    JR ListProgram
    Calculator:
    CALL ShowCalculatorBanner
    ;; Shows the program, or for the calculator only waits for a key.
    ListProgram:
    CALL ClearRowsBelow
    CALL ClearRowsAbove
    LD A,[EditorMode]
    CP CALCULATOR_MODE
    JR Z,MainLoop
    LD HL,[EditedLine]
    LD A,H
    OR L
    JR NZ,HaveLine
    LD HL,[ProgramStart]
    LD BC,[VariablesStart]
    AND A
    SBC HL,BC
    JR NZ,UseLast                       ; there is a program
    LD HL,0
    LD [LastEnteredLine],HL
    UseLast:
    LD HL,[LastEnteredLine]
    HaveLine:
    CALL UseBasicStack
    CallBasic Basic48::FindLine         ; there may be only one after it
    CallBasic Basic48::GetLineNumber    ; DE = its number
    CALL UseEditorStack
    LD [EditedLine],DE
    LD HL,EditorFlags
    BIT CALCULATING,[HL]
    JR NZ,MainLoop
    LD HL,0
    LD [CharactersToCursor],HL
    CALL ListAroundLine
    CALL ShowOldCursor
    CALL EnterKey                       ; goes to the next row
    ;; Gets keys and does what they say, for ever.
    MainLoop:
    LD SP,EditorStack
    .if MODEL != MODEL_PLUS3
    CALL SetKeyModes
    .endif
    ;; Gets one key and does what it says.
    NextKey:
    CALL GetKey
    PUSH AF
    LD A,[KeyClickLength]
    CALL SoundKey
    POP AF
    CALL DoKey
    .if MODEL = MODEL_PLUS3
    JR NextKey
    .else
    JR MainLoop
    .endif
.endproc

;; Does what a key says.
;; In: A = the key
.proc DoKey
    LD HL,EditorFlags
    BIT MENU_SHOWN,[HL]
    PUSH AF
    LD HL,MenuKeyRoutines
    JR NZ,Find
    LD HL,EditorKeyRoutines
    Find:
    CALL FindKeyRoutine
    JR NZ,NotSpecial                    ; it isn't there
    CALL NC,SoundError                  ; its routine couldn't do it
    POP AF
    RET
    NotSpecial:
    POP AF
    JR Z,Type                           ; no menu
    XOR A
    LD [KeyboardMode],A
    RET
    Type:
    LD HL,EditorFlags
    BIT LINE_FULL,[HL]
    JR Z,HasRoom
    CALL SoundError
    RET
    HasRoom:
    CP Token::SPECTRUM                  ; words aren't typed here
    .if MODEL = MODEL_PLUS3
    JR NC,ContinueEditor::NextKey
    .else
    JR NC,ContinueEditor::MainLoop
    .endif
    JP TypeKey
.endproc

;; The key <EditorKey::OTHER_SCREEN>: goes from the upper to the lower screen, or back.
.proc UseOtherScreen
    LD A,[EditorMode]
    CP CALCULATOR_MODE
    RET Z
    CALL ClearRows
    LD HL,EditorFlags
    RES LINE_CHANGED,[HL]
    LD A,[HL]
    XOR 1<<EDIT_LOWER
    LD [HL],A
    AND 1<<EDIT_LOWER
    JR Z,ToUpper
    CALL UseLowerScreen
    JR Done
    ToUpper:
    CALL UseUpperScreen
    Done:
    SCF
    RET
.endproc

;; Puts the editor in the lower screen.
.proc UseLowerScreen
    CALL ClearBanner
    LD HL,EditorFlags
    SET EDIT_LOWER,[HL]
    CALL SetLowerRows
    CALL SetLowerWindow
    CALL SetLowerCursor
    JR UseUpperScreen::List
.endproc

;; Puts the editor in the upper screen.
.proc UseUpperScreen
    LD HL,EditorFlags
    RES EDIT_LOWER,[HL]
    CALL SetUpperScreen
    CALL ShowBasicBanner
    ;; Lists the program there.
    List:
    LD HL,[LineAbove]
    LD A,H
    OR L
    CALL NZ,GetLineBefore
    CALL ListAroundLine
    JP ShowOldCursor
.endproc

;; Makes the sound of a key that does nothing.
.proc SoundError
    LD A,[RaspLength]
    SRL A
.endproc

;; Makes a key's click.
;; In: A = how long it is
.proc SoundKey
    PUSH IX
    LD D,0
    LD E,A
    LD HL,KEY_PITCH
    Sound:
    CallBasic Basic48::Beep
    POP IX
    RET
.endproc

;; Makes the sound of a line that is right.
.proc SoundEntered
    PUSH IX
    LD DE,48
    LD HL,ENTERED_PITCH
    JR SoundKey::Sound
.endproc

;; The key <Key::EDIT>: shows the menu.
.proc ShowMenu
    CALL TakeCursorAway
    LD HL,EditorFlags
    SET MENU_SHOWN,[HL]
    DEC HL                              ; HL = <MenuItem>
    LD [HL],0
    Show:
    LD HL,[MenuText]
    .if MODEL = MODEL_PLUS3
    XOR A
    .endif
    CALL DrawMenu
    SCF
    RET
.endproc

;; The keys <Key::EDIT> and <Key::ENTER> in a menu: takes it away, and does what the marked item says.
.proc ChooseItem
    LD HL,EditorFlags
    RES MENU_SHOWN,[HL]
    DEC HL                              ; HL = <MenuItem>
    LD A,[HL]
    LD HL,[MenuRoutines]
    PUSH HL
    PUSH AF
    CALL RestoreMenuArea
    POP AF
    POP HL
    CALL FindKeyRoutine                 ; the item's routine
    JP ShowOldCursor
.endproc

;; The key <Key::UP> in a menu: goes to the item above, or from the first one to the last.
.proc MenuUp
    SCF
    JR MenuDown::Move
.endproc

;; The key <Key::DOWN> in a menu: goes to the item below, or from the last one to the first.
.proc MenuDown
    AND A
    Move:
    LD HL,MenuItem
    LD A,[HL]
    PUSH HL
    LD HL,[MenuText]
    CALL C,MarkItemAbove
    CALL NC,MarkItemBelow
    POP HL
    LD [HL],A
    Done:
    SCF
    RET
.endproc

;; The items of <MainMenu>, for <FindKeyRoutine>.
MainMenuRoutines:
    .if MODEL = MODEL_128K
    .byte 5
    .else
    .byte 4
    .endif
    KeyRoutine 0, TapeLoaderItem
    KeyRoutine 1, BasicItem
    KeyRoutine 2, CalculatorItem
    KeyRoutine 3, Start48
    .if MODEL = MODEL_128K
    KeyRoutine 4, TapeTesterItem
    .endif

;; The first menu: the count of its lines, its title, and its items. The texts are also those of the banners.
MainMenu:
    .if MODEL = MODEL_128K
    .byte 6
    .else
    .byte 5
    .endif
    .if MODEL = MODEL_PLUS3
    .byte "128 +3  ", TEXT_END
    .else
    .byte "128     ", TEXT_END
    .endif

;; The first item.
TapeLoaderText:
    .if MODEL = MODEL_PLUS3
    Word "Loader"
    .else
    Word "Tape Loader"
    .endif

;; The second item.
BasicText:
    .if MODEL = MODEL_PLUS3
    Word "+3 BASIC"
    .else
    Word "128 BASIC"
    .endif

;; The third and fourth items.
CalculatorText:
    Word "Calculator"
    Word "48 BASIC"

.if MODEL = MODEL_128K

;; The last item, which only the 128 has.
TapeTesterText:
    Word "Tape Tester"

.endif

    ; An empty line.
    .byte ' ' | LAST_CHARACTER

;; The items of <EditMenu>, for <FindKeyRoutine>.
EditMenuRoutines:
    .byte 5
    KeyRoutine 0, MenuDown::Done
    KeyRoutine 1, RenumberItem
    KeyRoutine 2, ScreenItem
    KeyRoutine 3, PrintItem
    KeyRoutine 4, ExitItem

;; The editor's menu.
EditMenu:
    .byte 6
    .byte "Options ", TEXT_END
    .if MODEL = MODEL_PLUS3
    Word "+3 BASIC"
    .else
    Word "128 BASIC"
    .endif
    Word "Renumber"
    Word "Screen"
    Word "Print"
    Word "Exit"
    .byte ' ' | LAST_CHARACTER

;; The items of <CalculatorMenu>, for <FindKeyRoutine>.
CalculatorMenuRoutines:
    .byte 2
    KeyRoutine 0, MenuDown::Done
    KeyRoutine 1, ExitItem

;; The calculator's menu.
CalculatorMenu:
    .byte 3
    .byte "Options ", TEXT_END
    Word "Calculator"
    Word "Exit"
    .byte ' ' | LAST_CHARACTER

;; What the lower screen says while a tape is loaded.
CancelText:
    .if MODEL = MODEL_128K
    .byte Control::AT, 1, 0
    .else
    .byte Control::AT, 0, 0
    .endif
    .byte Control::INK, 0
    .byte Control::PAPER, 7
    .byte Control::BRIGHT, 0
    .if MODEL != MODEL_128K
    .byte "Insert tape and press PLAY", Control::ENTER
    .endif
    Word "To cancel - press BREAK twice"

;; The item `Screen`: goes to the other screen.
.proc ScreenItem
    CALL UseOtherScreen
    JR BasicItem::EditProgram
.endproc

.if MODEL = MODEL_128K

;; The item Tape Tester.
.proc TapeTesterItem
    CALL ShowTapeTesterBanner
    CALL TestTape
.endproc

.endif

;; The item Exit: goes back to the first menu.
.proc ExitItem
    LD HL,EditorFlags
    RES EDIT_LOWER,[HL]
    CALL SetUpperScreen
    LD B,0
    LD D,23
    CALL ClearLines
    CALL UseBasicStack
    JP ShowMainMenu
.endproc

.if MODEL = MODEL_PLUS3

;; The item 48 BASIC: starts ROM 3 as a 48K Spectrum does.
.proc Start48
    CALL UseBasicStack
    CallSyntax SyntaxRom::Start48Basic
    RET
.endproc

.endif

;; The item Tape Loader, or on the +3 Loader, which takes a program from a disk first. A machine without a drive gets
;; the message for a tape.
.proc TapeLoaderItem
    CALL ShowTapeLoaderBanner
    LD HL,ScreenFlags
    SET LOWER_SCREEN,[HL]
    LD DE,CancelText
    .if MODEL = MODEL_PLUS3
    PUSH HL
    LD HL,MachineFlags
    BIT HAS_DISK,[HL]
    POP HL
    JR NZ,TextShown
    .endif
    CALL PrintText
    TextShown:
    RES LOWER_SCREEN,[HL]
    SET KEEP_LOWER,[HL]
    LD A,TAPE_ITEM_MODE
    LD [EditorMode],A
    LD BC,0
    CALL MoveTo
    .if MODEL = MODEL_PLUS3
    CALL UseBasicStack
    CallSyntax SyntaxRom::RunTapeLoader
    RET
    .else
    JP RunTapeLoader
    .endif
.endproc

;; The item `Renumber`.
.proc RenumberItem
    CALL Renumber
    CALL NC,SoundError                  ; there are too many lines, or too little room
    LD HL,0
    LD [EditedLine],HL
    LD [LastEnteredLine],HL
    JR PrintItem::InSameScreen
.endproc

;; The item Print: lists the program on the printer.
.proc PrintItem
    .if MODEL = MODEL_PLUS3
    CALL UseBasicStack
    CallSyntax SyntaxRom::RunListOnPrinter
    .else
    CALL RunTapeLoader::RunListOnPrinter
    .endif
    InSameScreen:
    LD HL,EditorFlags
    BIT EDIT_LOWER,[HL]
    JR NZ,BasicItem::EditProgram
.endproc

;; The item 128 BASIC.
.proc BasicItem
    LD HL,ScreenFlags
    RES LOWER_SCREEN,[HL]
    CALL ShowBasicBanner
    ;; Goes to the editor.
    EditProgram:
    LD HL,EditorFlags
    RES CALCULATING,[HL]
    RES DIGITS_WANTED,[HL]
    LD A,BASIC_MODE
    LD HL,EditMenuRoutines
    LD DE,EditMenu
    JR CalculatorItem::Start
.endproc

;; The item Calculator.
.proc CalculatorItem
    LD HL,EditorFlags
    SET CALCULATING,[HL]
    SET DIGITS_WANTED,[HL]
    RES EDIT_LOWER,[HL]
    CALL SetUpperScreen
    CALL ShowCalculatorBanner
    LD A,CALCULATOR_MODE
    LD [EditorMode],A
    LD HL,0
    LD [EditedLine],HL
    CALL ListAroundLine
    LD BC,0
    LD A,B
    CALL ShowNewCursor
    LD A,CALCULATOR_MODE
    LD HL,CalculatorMenuRoutines
    LD DE,CalculatorMenu
    ;; Starts the editor in a mode.
    ;; In: A = the mode; HL = its menu's routines; DE = its menu
    Start:
    LD [EditorMode],A
    LD [MenuRoutines],HL
    LD [MenuText],DE
    JP ContinueEditor::ListProgram
.endproc

;; Gives the editor the upper screen.
.proc SetUpperScreen
    CALL SetUpperRows
    CALL SetUpperWindow
    JP SetUpperCursor
.endproc

;; Clears the screen, and shows the first menu.
.proc ShowMenuAgain
    LD B,0
    LD D,23
    CALL ClearLines
    JP ShowMainMenu::WithScreen
.endproc

;; For the upper screen: what goes to <CursorRow> and the variables after it, after the count.
UpperCursor:
    .byte 6
    .byte 0, 0, 0                       ; the cursor's row and columns
    .byte 4, 16, 20                     ; ScrollDownRow, ScrollUpRow, LastReadRow

;; The same for the lower screen.
LowerCursor:
    .byte 6
    .byte 0, 0, 0
    .byte 0, 1, 1

;; Sets the cursor and its limits for the lower screen.
.proc SetLowerCursor
    LD HL,LowerCursor
    LD DE,CursorRow
    JP CopyCounted
.endproc

;; Sets the cursor and its limits for the upper screen.
.proc SetUpperCursor
    LD HL,UpperCursor
    LD DE,CursorRow
    JP CopyCounted
.endproc
