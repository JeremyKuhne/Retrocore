; retrocore: style=strict

;; The screen for files: its menus and their keys.
;;
;; The four menus are the device, the operation, the name and the names of a disk's files, from the top. The up and down
;; arrows go from one to the next, and the others change a choice or move in the name.

;; Shows the file screen, for F4.
.proc ShowFileScreen
    LD SP,[StackLimit]
    CALL PauseMonitor
    CALL ClearRows
    LD A,3
    LD [Screen],A
    LD A,[Modes]
    AND MODE_CURSOR|MODE_POLY|MODE_SOLO
    OR MODE_FILE|MODE_STOPPED
    CALL SetModes
    LD A,SPRITE_POINTER
    LD [PointerSprite],A
    CALL StartDirectory
    CALL DrawFileScreen
    CALL PackTracks
    CALL ResumeMonitor
    WaitKey:
    CALL BlinkPointer
    CALL ShowKeys
    CALL CheckRequests
    CALL ReadComputerKeyEntry
    AND A
    JR Z,WaitKey
    CP 32
    JR NC,Type
    ADD A,A
    LD HL,FileKeys
    LD E,A
    RST FetchField
    EX DE,HL
    CALL JumpToRoutine
    JR WaitKey
    Type:
    CALL TypeCharacter
    JR WaitKey
.endproc

;; The routine of a key that does nothing.
.proc IgnoreFileKey
    RET
.endproc

;; The routines of the keys 0 to 31 on the file screen. The others are characters of the name.
FileKeys:
    .word IgnoreFileKey, ShowSoloScreen, ShowPolyScreen, ShowVoiceScreen
    .word IgnoreFileKey, IgnoreFileKey, IgnoreFileKey, AskToPrint
    .word DeleteCharacter, IgnoreFileKey, IgnoreFileKey, IgnoreFileKey
    .word IgnoreFileKey, DoFileKey, IgnoreFileKey, IgnoreFileKey
    .word IgnoreFileKey, IgnoreFileKey, IgnoreFileKey, IgnoreFileKey
    .word IgnoreFileKey, SwitchKeyMarks, IgnoreFileKey, IgnoreFileKey
    .word IgnoreFileKey, IgnoreFileKey, IgnoreFileKey, Exit
    .word RightKey, LeftKey, UpKey, DownKey

;; Draws the file screen in place of the settings.
.proc DrawFileScreen
    LD A,8
    LD [NameLength],A
    LD DE,PanelLayout
    CALL RunDrawingStep
    LD A,$55                            ; light blue
    CALL ClearRowBuffer

    ; Scroll until the names of the first line are its own again, as the menus are drawn at fixed places.
    NextScroll:
    LD HL,VIDEO_NAMES+3
    CALL ReadVideoByte
    CP 3
    JR Z,DrawMenus
    CALL ScrollUp
    JR NextScroll
    DrawMenus:
    LD A,$55
    CALL ClearRowBuffer
    CALL ScrollUp
    XOR A
    NextMenu:
    CALL DrawMenu
    CALL ScrollUp
    INC A
    CP 3
    JR C,NextMenu
    LD DE,MessageBoxTop
    CALL ScrollInRow
    LD DE,MessageBoxBottom
    CALL ScrollInRow
    LD A,$55
    CALL ClearRowBuffer
    LD DE,DirectoryLine
    CALL DrawRow
    LD B,DIRECTORY_COLUMN
    NextLine:
    PUSH BC
    CALL ScrollUp
    POP BC
    DJNZ NextLine
    XOR A
    CALL ShowMenu
    CALL MoveToMenu
    JP LightMenu
.endproc

;; Draws a line and scrolls it in at the bottom of the screen.
;; In: DE = its <RowDrawing> program
.proc ScrollInRow
    PUSH DE
    LD A,$55
    CALL ClearRowBuffer
    POP DE
    CALL DrawRow
    JP ScrollUp
.endproc

; retrocore: ignore=keeps:A -- the OR A leaves it as it is
;; Takes a menu and its choice for the keys.
;; In: A = the <FileMenuKind>
;; Out: carry = set if it has no list of choices
;; Keeps: A
.proc SelectMenu
    PUSH AF
    LD [FileMenuNumber],A
    LD H,.sizeof(FileMenu)
    CALL MultiplyByte
    LD DE,FileMenus
    ADD HL,DE
    LD [MenuAddress],HL
    PUSH HL
    LD A,[HL]
    LD [MenuPointer],A
    INC HL
    LD A,[HL]
    LD [MenuPointer+1],A
    INC HL                              ; HL is the address of <FileMenu::CHOICE>
    LD A,[HL]
    LD HL,FileChoices
    ADD A,L
    LD L,A
    JR NC,GotChoice
    INC H
    GotChoice:
    LD [ChoiceAddress],HL
    POP HL
    LD A,FileMenu::BOX
    ADD A,L
    LD L,A
    JR NC,GotBox
    INC H
    GotBox:
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,MenuBox
    EX DE,HL
    LD BC,.sizeof(FileMenu::BOX)*3
    LDIR
    POP AF
    ;; Takes the menu's choice only.
    TakeChoice:
    PUSH AF
    LD A,[FileMenuNumber]
    LD HL,MenuChoices
    CALL ReadTableWord
    LD E,C
    LD D,B
    LD A,D
    OR A
    JR NZ,HasChoices
    CP E
    JR NZ,HasChoices
    POP AF
    EX DE,HL
    LD [ChoiceText],HL
    SCF
    RET
    HasChoices:
    EX DE,HL
    LD DE,[ChoiceAddress]               ; the choice's address
    LD A,[DE]
    ADD A,A
    CALL ReadTableWord
    LD [ChoiceText],BC

    ; After the text's address is that of a routine that does what the choice needs.
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    CALL JumpToRoutine
    POP AF
    OR A
    RET
.endproc

;; The choices of each <FileMenuKind>, 0 for none.
MenuChoices:
    .word DeviceChoices, OperationChoices
    .word $0000, $0000

;; The devices: the program that shows each and the routine that takes it.
DeviceChoices:
    .word CassetteText, ChooseCassette
    .word CartridgeText, ChooseCartridge
    .word DiskText, ChooseDisk

;; The operations, in the order of <FileOperation>.
OperationChoices:
    .word LoadText, ChooseLoad
    .word SaveText, ChooseSave
    .word LoadVoicesText, ChooseLoadVoices
    .word KillText, ChooseKill
    .word FilesText, ChooseFiles

;; Takes a cassette as the device.
.proc ChooseCassette
    LD A,FileDevice::CASSETTE
    JR ChooseDisk::SetDevice
.endproc

;; Takes the data cartridge.
.proc ChooseCartridge
    LD A,FileDevice::CARTRIDGE
    JR ChooseDisk::SetDevice
.endproc

;; Takes a disk.
.proc ChooseDisk
    LD A,FileDevice::DISK
    SetDevice:
    LD [Request+FileRequest::DEVICE],A
    JR ShowExtension
.endproc

;; Takes the operation that loads tracks.
.proc ChooseLoad
    LD A,FileAction::READ
    JR ChooseSave::SetAction
.endproc

;; Takes the one that saves them.
.proc ChooseSave
    LD A,FileAction::WRITE
    SetAction:
    LD [Request],A
    LD HL,[RecordMemory]
    LD [Request+FileRequest::BUFFER],HL
    LD HL,[RecordMemorySize]
    LD [Request+FileRequest::SIZE],HL
    JR ChooseLoadVoices::SetRoutine
.endproc

;; Takes the one that loads voices.
.proc ChooseLoadVoices
    LD A,FileAction::READ_VOICES
    LD [Request],A
    SetRoutine:
    LD HL,TransferFile
    LD [FileRoutine],HL
    JR ShowExtension
.endproc

;; Takes the one that deletes a file.
.proc ChooseKill
    LD HL,KillFile
    LD [FileRoutine],HL
    JR ShowExtension
.endproc

;; Takes the one that shows a disk's files.
.proc ChooseFiles
    LD HL,ShowFiles
    LD [FileRoutine],HL
    JR ShowExtension::Clear
.endproc

;; Gives the name the extension of the task: for tracks or voices on a disk.
.proc ShowExtension
    CALL FindTask
    RET C
    CP FileTask::LOAD_DISK
    JR C,Clear
    CP FileTask::VOICES_DISK
    JR Z,Voices
    LD HL,TrackExtension
    JR Copy
    Voices:
    LD HL,UserVoiceExtension
    Copy:
    LD DE,TypedName+8
    LD A,'.'
    LD [DE],A
    INC DE
    LD BC,3
    LDIR
    RET
    Clear:
    LD DE,TypedName+8
    LD A,' '
    LD B,4
    NextCharacter:
    LD [DE],A
    INC DE
    DJNZ NextCharacter
    RET
.endproc

;; Puts the box and the pointer at a name of the directory.
;; In: D, E = its Y and X, from <FindNamePlace>
.proc SetDirectoryBox
    LD HL,MenuBox+2
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD A,E
    ADD A,80
    DEC A
    LD [HL],A
    INC HL
    LD A,D
    ADD A,6
    LD [HL],A
    LD A,E
    SUB 12
    LD E,A
    LD [MenuPointer],DE
    RET
.endproc

;; Moves the pointer to the menu.
.proc MoveToMenu
    LD A,[PointerSprite]
    LD BC,[MenuPointer]
    JP MoveSprite
.endproc

;; Moves the cursor to its place in the name.
;; Keeps: DE, HL
.proc MoveNameCursor
    LD A,[FileChoices+2]
    ADD A,A
    ADD A,A
    ADD A,A
    LD BC,24<<8|120
    ADD A,C
    LD C,A
    LD A,B
    ADD A,7
    LD B,A
    LD A,[PointerSprite]
    CALL MoveSprite
    JP ShowSprite
.endproc

;; Puts a character in the name, if the pointer is there.
;; In: A = the character
.proc TypeCharacter
    LD C,A
    LD A,[FileMenuNumber]
    CP FileMenuKind::NAME
    RET NZ
    LD A,C
    CP ' '
    JR Z,Put
    CP '0'
    RET C
    CP '9'+1
    JR C,Put
    CP 'A'
    JR C,Put
    CP 'Z'+1
    RET NC
    Put:
    LD HL,FileChoices+2
    LD A,[HL]
    PUSH AF
    LD B,A
    INC B
    LD A,[NameLength]
    DEC A
    CP B
    JR NC,GotNext
    DEC B
    GotNext:
    LD [HL],B
    POP AF
    CALL DeleteCharacter::PutCharacter
    JP MoveNameCursor
.endproc

;; Deletes a character of the name, for BS.
.proc DeleteCharacter
    LD A,[FileMenuNumber]
    CP FileMenuKind::NAME
    RET NZ
    LD HL,TypedName
    LD A,[FileChoices+2]
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H

    ; At the last place, a character there goes first.
    GotAddress:
    LD B,[HL]
    LD A,[NameLength]
    DEC A
    LD HL,FileChoices+2
    CP [HL]
    JR Z,LastPlace
    LD A,[HL]
    SUB 1
    RET C
    LD [HL],A
    JR Clear
    LastPlace:
    LD A,B
    CP ' '
    JR NZ,Clear
    DEC [HL]
    Clear:
    CALL MoveNameCursor
    LD A,[HL]
    LD C,' '
    ;; Writes a character of the name.
    ;; In: A = its place; C = the character
    PutCharacter:
    LD B,A
    LD HL,TypedName
    PUSH HL
    ADD A,L
    LD L,A
    JR NC,GotAddress2
    INC H
    GotAddress2:
    LD [HL],C
    LD A,B
    LD BC,24<<8|120
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,C
    LD C,A
    ADD A,7
    LD E,A
    LD A,B
    ADD A,7
    LD D,A
    LD A,$1B                            ; black on light yellow
    SCF
    CALL ColorBox
    POP HL
    LD A,$1B
    JR ShowName::DrawTypedName
.endproc

;; Shows the name, in the colors of the pointer's menu if that is the name or the directory.
.proc ShowName
    LD A,[FileMenuNumber]
    CP FileMenuKind::NAME
    JR NC,Lit
    LD DE,ClearNameBox
    LD A,$F4                            ; white on dark blue
    JR Draw
    Lit:
    LD DE,LitNameBox
    LD A,$1B
    Draw:
    PUSH AF
    CALL RunDrawingStep
    POP AF
    LD HL,TypedName
    ;; In: A = the color; HL = <TypedName>'s address
    DrawTypedName:
    PUSH AF
    LD B,12
    LD A,[FileChoices]
    CP DISK_CHOICE
    JR Z,GotLength
    LD B,8
    GotLength:
    LD DE,24<<8|120
    LD C,8
    POP AF
    JP DrawText
.endproc

;; Shows the pointer in place of the name's cursor.
;; Keeps: AF
.proc UsePointer
    PUSH AF
    LD A,SPRITE_CURSOR
    CALL HideSprite
    LD A,SPRITE_POINTER
    LD [PointerSprite],A
    POP AF
    RET
.endproc

;; Shows the name's cursor in place of the pointer.
;; Keeps: AF
.proc UseCursor
    PUSH AF
    LD A,SPRITE_POINTER
    CALL HideSprite
    LD A,SPRITE_CURSOR
    LD [PointerSprite],A
    CALL MoveNameCursor
    POP AF
    RET
.endproc

;; Draws the line of a menu that has a title in <PatternBuffer>.
;; In: A = the <FileMenuKind>
;; Out: carry = set for the name, and for the directory, which has no title
;; Keeps: A
.proc DrawMenu
    CP FileMenuKind::DIRECTORY
    CCF
    RET C
    CALL SelectMenu
    ;; Draws the line of the menu that <SelectMenu> took.
    DrawSelected:
    PUSH AF
    LD A,$55
    CALL ClearRowBuffer
    LD HL,[MenuAddress]
    LD A,FileMenu::TITLE
    ADD A,L
    LD L,A
    JR NC,GotTitle
    INC H
    GotTitle:
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR A
    JR NZ,HasTitle
    CP E
    JR Z,Return
    HasTitle:
    INC HL
    PUSH HL
    NextProgram:
    CALL DrawRow
    CP $FF
    JR Z,NextProgram
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR A
    JR NZ,Show
    CP E
    JR Z,Return
    Show:
    EX DE,HL
    CALL JumpToRoutine
    Return:
    POP AF
    RET
.endproc

; retrocore: ignore=keeps:A -- the OR A in TakeChoice leaves it as it is
;; Takes the menu's choice and draws its line again.
;; Keeps: A
.proc ShowNewChoice
    CALL SelectMenu::TakeChoice
    JR ShowMenu::Draw
.endproc

;; Takes a menu and draws its line again.
;; In: A = the <FileMenuKind>
;; Keeps: A
.proc ShowMenu
    CALL SelectMenu
    Draw:
    PUSH AF
    LD A,[MenuPointer+1]
    LD B,A
    LD C,$18
    CALL FindPoint
    EX DE,HL
    LD DE,[PatternBuffer]
    LD B,27
    PUSH HL
    CALL ReadCells
    POP HL
    PUSH BC
    PUSH DE
    PUSH HL
    CALL DrawMenu::DrawSelected
    POP HL
    POP DE
    POP BC
    CALL WriteCells
    POP AF
    RET
.endproc

;; Finds the place of a name of the directory on the screen.
;; In: A = its number, 1 to <DIRECTORY_NAMES>
;; Out: D, E = its Y and X
;; Keeps: AF, BC, HL
.proc FindNamePlace
    PUSH AF
    LD DE,48<<8|44
    CP DIRECTORY_COLUMN+1
    JR C,FirstColumn
    SUB DIRECTORY_COLUMN+1
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,D
    LD D,A
    LD A,104
    ADD A,E
    LD E,A
    JR Return
    FirstColumn:
    DEC A
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,D
    LD D,A
    Return:
    POP AF
    RET
.endproc

;; Shows a name of the directory as the chosen one. Nothing in the ROM calls it.
.proc ShowChosenName
    CALL FindDirectoryName
    EX DE,HL
    LD A,$1B
    JR Draw
    ;; Shows a name of the directory.
    ;; In: DE = its address; DirectoryPlace = its number
    ;; Out: D, E = its Y and X on the screen
    ShowDirectoryName:
    LD A,$F4
    Draw:
    PUSH DE
    PUSH AF
    LD A,[DirectoryPlace]
    CALL FindNamePlace
    POP AF
    LD BC,12<<8|6
    POP HL
    PUSH DE
    CALL DrawText
    POP DE
    RET
.endproc

;; Clears the message.
.proc ClearMessage
    LD DE,ClearMessageBox
    JP RunDrawingStep
.endproc

;; Shows a message in place of the last.
;; In: A = the <FileMessage>
.proc ShowMessage
    CP FileMessage::COUNT
    RET NC
    PUSH AF
    CALL ClearMessage
    POP AF
    ADD A,A
    LD HL,FileMessages
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H
    GotAddress:
    LD E,[HL]
    INC HL
    LD D,[HL]
    JP RunDrawingStep
.endproc

;; Gives the box of the menu that the pointer comes to a light color.
;; Keeps: AF
.proc LightMenu
    PUSH AF
    LD HL,MenuBox+1
    LD A,[HL]
    LD [MenuBoxColor],A
    LD [HL],$1B
    JR DimMenu::Draw
.endproc

;; Does it again after the box was drawn.
;; Keeps: AF
.proc LightMenuAgain
    PUSH AF
    LD HL,MenuBox+1
    LD [HL],$1B
    JR DimMenu::Draw
.endproc

;; Gives the box of the menu that the pointer leaves its own color.
;; Keeps: AF
.proc DimMenu
    PUSH AF
    LD HL,MenuBox+1
    LD A,[MenuBoxColor]
    LD [HL],A
    Draw:
    DEC HL
    EX DE,HL
    CALL RunDrawingStep
    POP AF
    RET
.endproc

;; Finds what the chosen operation is with the chosen device.
;; Out: A = the <FileTask>, carry = set if it isn't possible; B = the device's choice, C = the <FileOperation>
;; Keeps: DE, HL
.proc FindTask
    LD A,[FileChoices]
    LD B,A
    LD A,[FileChoices+1]
    LD C,A
    PUSH HL
    LD HL,FileTasks
    LD A,C
    ADD A,A
    ADD A,A
    ADD A,B
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H
    GotAddress:
    LD A,[HL]
    LD H,A
    CP 1
    LD A,H
    POP HL
    RET
.endproc

;; The <FileTask> of each <FileOperation> with a cassette, the data cartridge and a disk.
FileTasks:
    .byte FileTask::LOAD_TAPE, FileTask::NONE, FileTask::LOAD_DISK, 0
    .byte FileTask::SAVE_TAPE, FileTask::NONE, FileTask::SAVE_DISK, 0
    .byte FileTask::VOICES_TAPE, FileTask::VOICES_CARTRIDGE, FileTask::VOICES_DISK, 0
    .byte FileTask::NONE, FileTask::NONE, FileTask::KILL, 0
    .byte FileTask::NONE, FileTask::NONE, FileTask::FILES, 0

;; Takes the menu's next choice that is possible, and after the last the first.
.proc NextChoice
    LD HL,[MenuAddress]
    LD A,FileMenu::LAST_CHOICE
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H
    GotAddress:
    LD A,[HL]
    LD HL,[ChoiceAddress]
    INC [HL]
    CP [HL]
    JR NC,Check
    LD [HL],0
    Check:
    CALL FindTask
    JR C,NextChoice
    LD A,[HL]
    JP ShowNewChoice
.endproc

;; Takes the choice before, and before the first the last.
.proc PreviousChoice
    LD HL,[MenuAddress]
    LD A,FileMenu::LAST_CHOICE
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H
    GotAddress:
    LD A,[HL]
    LD HL,[ChoiceAddress]
    DEC [HL]
    JP P,Check
    LD [HL],A
    Check:
    CALL FindTask
    JR C,PreviousChoice
    LD A,[HL]
    JP ShowNewChoice
.endproc

;; Takes the next choice, moves right in the name or to the next column of the directory, for the right arrow.
.proc RightKey
    LD A,[FileMenuNumber]
    CP FileMenuKind::NAME
    JR NC,NotChoices
    PUSH AF
    CALL NextChoice
    POP AF
    JP LeftKey::ShowChanged
    NotChoices:
    JR NZ,Directory
    LD HL,FileChoices+2
    LD B,[HL]
    INC B
    LD A,[NameLength]
    DEC A
    CP B
    RET C
    LD [HL],B
    JP MoveNameCursor
    Directory:
    LD HL,FileChoices+FileMenuKind::DIRECTORY
    LD A,[HL]
    ADD A,DIRECTORY_COLUMN
    CP DIRECTORY_NAMES+1
    RET NC
    JP UpKey::PointAtName
.endproc

;; Takes the choice before, or moves left, for the left arrow.
.proc LeftKey
    LD A,[FileMenuNumber]
    CP FileMenuKind::NAME
    JR NC,NotChoices
    PUSH AF
    CALL PreviousChoice
    POP AF
    ShowChanged:
    CALL ShowName
    CALL LightMenuAgain
    JP UpKey::Done
    NotChoices:
    JR NZ,Directory
    LD HL,FileChoices+2
    LD A,[HL]
    CP 1
    RET C
    DEC [HL]
    JP MoveNameCursor
    Directory:
    LD HL,FileChoices+FileMenuKind::DIRECTORY
    LD A,[HL]
    SUB DIRECTORY_COLUMN
    RET C
    RET Z
    JP UpKey::PointAtName
.endproc

;; Goes to the menu above, or to the name above in the directory, for the up arrow.
.proc UpKey
    LD HL,[MenuAddress]
    LD A,FileMenu::ABOVE
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H
    GotAddress:
    LD A,[HL]
    CP $FF
    RET Z
    CP FileMenuKind::DIRECTORY
    JR NC,Directory
    ;; Goes to a menu.
    ;; In: A = the <FileMenuKind>, but not the directory
    GoTo:
    CP FileMenuKind::NAME
    JR NC,GoToName
    GoToChoices:
    CALL DimMenu
    CALL ShowMenu
    CALL UsePointer
    XOR A
    LD [FileChoices+3],A
    JP MovePointer
    GoToName:
    CALL DimMenu
    CALL ShowMenu
    CALL UseCursor
    XOR A
    LD [FileChoices+3],A
    JP Light

    ; From the top of a column, go to the name.
    Directory:
    LD HL,FileChoices+3
    PUSH HL
    LD L,[HL]
    LD A,DIRECTORY_COLUMN
    CALL Divide
    LD A,H
    POP HL
    CP 1
    JR NZ,NameAbove
    LD A,FileMenuKind::NAME
    JR GoTo
    NameAbove:
    LD A,[HL]
    SUB 1
    ;; Goes to a name of the directory, which becomes the file's name.
    ;; In: A = its number; HL = the address of the directory's choice
    PointAtName:
    LD [HL],A
    CALL DimMenu
    LD A,FileMenuKind::DIRECTORY
    CALL SelectMenu
    CALL UsePointer
    LD A,[FileChoices+3]
    LD [DirectoryPlace],A
    PUSH AF
    CALL TakeDirectoryName
    CALL ShowName
    POP AF
    CALL FindNamePlace
    CALL SetDirectoryBox
    MovePointer:
    CALL MoveToMenu
    Light:
    CALL LightMenu
    Done:
    JP ClearMessage
.endproc

;; Goes to the menu below, or to the name below in the directory, for the down arrow.
.proc DownKey
    LD HL,[MenuAddress]
    LD A,FileMenu::BELOW
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H
    GotAddress:
    LD A,[HL]
    CP $FF
    RET Z
    CP FileMenuKind::DIRECTORY
    JR NC,Directory
    CP FileMenuKind::NAME
    JR C,UpKey::GoToChoices
    LD A,[FileChoices+1]
    CP FileOperation::FILES             ; it takes no name
    RET Z
    LD A,FileMenuKind::NAME
    JP UpKey::GoToName
    Directory:
    LD A,[EntryType]
    BIT ENTRY_DISK_BIT,A
    RET Z
    LD A,[FileChoices]
    CP DISK_CHOICE
    RET NZ
    LD A,[FileChoices+1]
    CP FileOperation::SAVE
    RET Z
    CALL UsePointer
    LD HL,FileChoices+3
    LD A,[HL]
    CP DIRECTORY_COLUMN
    RET Z
    CP DIRECTORY_NAMES
    RET NC
    INC A
    JP UpKey::PointAtName
.endproc

;; Does the operation, for RETURN.
.proc DoFileKey
    LD HL,[FileRoutine]
    LD A,H
    OR A
    JR NZ,Check
    CP L
    JP Z,NothingToDo
    Check:
    CALL FindTask
    JP C,NothingToDo
    CP FileTask::FILES
    JP NC,Do
    PUSH AF
    PUSH BC

    ; Move the characters of the name together, without the spaces between.
    LD HL,TypedName
    LD E,L
    LD D,H
    LD B,8
    NextCharacter:
    LD A,[HL]
    CP ' '
    JR NZ,NotSpace
    INC HL
    JR Moved
    NotSpace:
    LD [HL],' '
    INC HL
    LD [DE],A
    INC DE
    Moved:
    DJNZ NextCharacter
    CALL ShowName
    POP BC
    POP AF
    CP FileTask::VOICES_DISK
    JR NC,DiskName
    CP FileTask::SAVE_DISK
    JR NC,CheckName
    CP FileTask::LOAD_DISK
    JR NC,DiskName
    CP FileTask::VOICES_CARTRIDGE
    JR NC,Do
    CP FileTask::VOICES_TAPE
    JR NC,Do
    CP FileTask::SAVE_TAPE
    JR C,TapeName

    ; To save, the name must start with a letter, and the memory must have a <TrackFile>, which can be empty.
    CheckName:
    LD A,[TypedName]
    CP 'A'
    JR C,BadName
    CP 'Z'+1
    JR NC,BadName
    PUSH BC
    CALL CheckTrackFile
    LD [Request+FileRequest::SIZE],HL
    POP BC
    JR C,BadType
    LD A,B
    CP DISK_CHOICE
    JR Z,DiskName

    ; A file of tracks on a cassette has its name before the tracks, and a fixed name for the cassette.
    TapeName:
    LD HL,[RecordMemory]
    LD A,TrackFile::NAME
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H
    GotAddress:
    EX DE,HL
    LD HL,TypedName
    LD BC,8
    LDIR
    LD HL,TapeTrackName
    LD DE,Request+FileRequest::NAME
    LD BC,11
    LDIR
    JR Do
    DiskName:
    LD HL,TypedName
    LD DE,Request+FileRequest::NAME
    LD BC,8
    LDIR
    INC HL                              ; skips the point
    LD DE,Request+FileRequest::EXTENSION
    LD BC,3
    LDIR
    Do:
    LD HL,[FileRoutine]
    JP JumpToRoutine
    BadName:
    LD A,FileMessage::BAD_NAME
    ; Each LD HL,nn skips the next two bytes.
    .byte $21
    NothingToDo:
    LD A,FileMessage::NOTHING
    .byte $21
    BadType:
    LD A,FileMessage::BAD_TYPE
    JP ShowMessage
.endproc
