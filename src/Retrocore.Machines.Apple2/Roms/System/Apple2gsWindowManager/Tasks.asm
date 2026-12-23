; retrocore: style=strict
;; <TaskMaster>, which gets an event and does what is to be done for it.

;; TaskMaster: gets the next event and does what the task record's mask has it do. The caller's result is the event
;; or what <FindWindow> found, or 0 if nothing is left to do.
;; In: A = the tool set's direct page
;; Out: A = 0, or an error, carry = set for an error
.proc TaskMaster
    ;; The tool set's direct page.
    ToolPage = $01

    ;; What was found, as <FOUND_CONTENT>, for when the result is 0.
    FoundPart = $03

    ;; The task mask: its low word.
    MaskLow = $05

    ;; Its high word.
    MaskHigh = $07

    ;; The pointer to the record of the window.
    TaskWindow = $09

    ;; The pointer to the tool set's own block.
    Globals = $0D

    ;; $FFFF for <TaskMasterDA>, whose caller has the event already.
    EventGiven = $11

    ;; The program's data bank.
    DataBank = $13

    ;; The program's direct page.
    ProgramPage = $14

    ;; The pointer to the task record: its low word.
    TaskLow = $1C

    ;; Its high word.
    TaskHigh = $1E

    ;; The mask of the events that the caller wants.
    EventMask = $20

    ;; The caller's result.
    Result = $22

    phd
    phb
    tcd
    pea 0

    ;; The flag that the caller has the event is on the stack.
    Start:
    pei (GlobalPointer + 2)
    pei (GlobalPointer)
    pha
    pha
    pha
    pha
    pea 0
    phd
    tsc
    tcd
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    bit EventGiven
    bpl GetEvent
    pei (EventGiven)
    bra GotEvent

    ;; Gives desk accessories their time, and gets the event.
    GetEvent:
    ldx #TOOL_SYSTEM_TASK
    jsl ToolDispatcher
    pha
    pei (EventMask)
    pei (TaskHigh)
    pei (TaskLow)
    ldx #TOOL_GET_NEXT_EVENT
    jsl ToolDispatcher

    ;; Keeps where the program's direct page and data bank are.
    GotEvent:
    jsl IncrementBusyVector
    ldy #GLOBALS_PROGRAM_PAGE
    lda ProgramPage
    sta [Globals],y
    ldy #GLOBALS_PROGRAM_BANK
    lda DataBank - 1
    sta [Globals],y
    lda [TaskLow]
    cmp #FOUND_CONTENT
    beq HasData
    ldy #TASK_MESSAGE
    lda [TaskLow],y
    tax
    iny
    iny
    lda [TaskLow],y
    ldy #TASK_DATA + 2
    sta [TaskLow],y
    dey
    dey
    txa
    sta [TaskLow],y

    ;; The event's message is in the task record's data too.
    HasData:
    ldy #TASK_MASK + 2
    lda [TaskLow],y
    sta MaskHigh
    and #TASK_RESERVED
    beq MaskIsRight
    pla
    stz Result
    ldy #ERROR_TASK_MASK
    brl End

    ;; No reserved bit is set.
    MaskIsRight:
    dey
    dey
    lda [TaskLow],y
    sta MaskLow
    pla
    bne DoEvent
    lda [TaskLow]
    bne DoMenu
    lda MaskHigh
    and #TASK_IDLE
    beq DoMenu
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    lda 3,s
    ora 1,s
    bne GiveIdle
    pla
    pla
    bra DoMenu

    ;; Nothing has happened: tells the front window's controls, which may have a caret that blinks.
    GiveIdle:
    ldx #TOOL_START_DRAWING
    jsl ToolDispatcher
    pha
    pea $FFFF
    lda #0
    pha
    pha
    pei (TaskHigh)
    pei (TaskLow)
    ldx #TOOL_SEND_EVENT_TO_CTL
    jsl ToolDispatcher
    pla
    lda #0
    pha
    pha
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher

    ;; Has the user take a menu item, if the mask allows it.
    DoMenu:
    ldx #0
    jsr TaskMenu
    brl StoreResult

    ;; There is an event. What is it?
    DoEvent:
    lda [TaskLow]
    cmp #EVENT_MOUSE_DOWN
    beq MouseDown
    cmp #EVENT_KEY
    beq KeyEvent
    cmp #EVENT_AUTO_KEY
    beq KeyEvent
    cmp #EVENT_ACTIVATE
    beq ActivateEvent
    cmp #EVENT_UPDATE
    beq Update
    tax
    brl StoreResult

    ;; A window is to be drawn.
    Update:
    tax
    lda MaskLow
    and #TASK_UPDATE
    bne DrawWindow
    brl StoreResult

    ;; Has the program's routine draw its content.
    DrawWindow:
    jsr LoadTaskWindow
    jsr DrawContent
    tax
    bne EndUpdate
    lda #EVENT_UPDATE
    sta FoundPart

    ;; Ends the call.
    EndUpdate:
    brl StoreResult

    ;; A window has become active, or no longer is.
    ActivateEvent:
    pha
    jsr RedrawControls
    plx
    brl StoreResult

    ;; A key.
    KeyEvent:
    pha
    pha
    pei (TaskHigh)
    pei (TaskLow)
    jsr PushFrontWindow
    ldx #TOOL_TASK_MASTER_KEY
    jsl ToolDispatcher
    brl GetResults

    ;; The mouse's button.
    MouseDown:
    pha
    lda TaskLow
    ldx TaskHigh
    jsr CountClick
    plx
    lda MaskLow
    and #TASK_FIND_WINDOW
    bne FindPart
    brl StoreResult

    ;; Where is the mouse?
    FindPart:
    pha
    ldx TaskHigh
    lda TaskLow
    clc
    adc #TASK_DATA
    bcc HasAddress
    inx

    ;; The pointer to the record's data is right.
    HasAddress:
    phx
    pha
    ldy #TASK_COLUMN
    lda [TaskLow],y
    pha
    dey
    dey
    lda [TaskLow],y
    pha
    ldx #TOOL_FIND_WINDOW
    jsl ToolDispatcher
    plx
    cpx #FOUND_MENU_BAR
    bne InWindow
    stx FoundPart
    jsr TaskMenu
    brl StoreResult

    ;; It is not in the menu bar.
    InWindow:
    jsr LoadTaskData
    bit EventGiven
    bpl CheckSystem
    txa
    and #$FFFF - WINDOW_SYSTEM
    bra DoPart

    ;; Is it in a desk accessory's window?
    CheckSystem:
    txa
    bpl DoPart
    lda MaskLow
    and #TASK_SYSTEM_CLICK
    bne SystemClick
    brl StoreResult

    ;; It is: gives it the click.
    SystemClick:
    pei (TaskHigh)
    pei (TaskLow)
    pei (TaskWindow + 2)
    pei (TaskWindow)
    phx
    ldx #TOOL_SYSTEM_CLICK
    jsl ToolDispatcher
    lda #FOUND_SYSTEM_CLICK
    sta FoundPart
    ldx #0
    bra StoreResult

    ;; Has the mask the bit for this part?
    DoPart:
    ; The part is an index of <TaskMasks>, with 0 for the content. Others before that one have no bit there.
    ldy #GLOBALS_FOUND
    sta [Globals],y
    ldx ToolPage
    sta l:Work,x
    sec
    sbc #FOUND_CONTENT
    bcs HasIndex
    lda #(FOUND_SPECIAL - FOUND_CONTENT)

    ;; A has the part from 0 on.
    HasIndex:
    asl a
    tax
    lda FIRMWARE_BANK + TaskMasks,x
    beq JustThePart
    bpl CheckMask

    ; A mask with bit 15 is an inverse one: the part is the program's if the bit is set.
    and MaskLow
    beq DoTask

    ;; The program does this.
    JustThePart:
    ldy #GLOBALS_FOUND
    lda [Globals],y
    bra HasPart

    ;; The part is the program's if its bit isn't set.
    CheckMask:
    and MaskLow
    beq JustThePart

    ;; Has the definition procedure do it.
    DoTask:
    jsr LoadTaskWindow
    phd
    ldx ToolPage
    lda TaskWindow
    sta l:WindowPointer,x
    lda TaskWindow + 2
    sta l:WindowPointer + 2,x
    ldx TaskLow
    ldy TaskHigh
    lda #FRAME_CALL_TASK
    pei (ToolPage)
    pld
    jsr SendCall
    pld

    ;; Is it a click in the content of the active window?
    HasPart:
    cmp #FOUND_CONTENT
    bne StorePart
    pha
    pha
    pei (TaskHigh)
    pei (TaskLow)
    ldx #TOOL_TASK_MASTER_CONTENT
    jsl ToolDispatcher

    ;; The two words that a call has given.
    GetResults:
    plx
    pla

    ;; X has what was found.
    StorePart:
    stx FoundPart
    tax

    ;; Stores the result, and with 0 what was found.
    StoreResult:
    stx Result
    txa
    bne NoError
    lda FoundPart
    ldy #TASK_DATA
    sta [TaskLow],y

    ;; There is no error.
    NoError:
    ldy #0

    ;; Puts the port back, and ends the call with the error in Y.
    End:
    sty ToolPage
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    ldy ToolPage
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    brl EndWithThreeAndError & $FFFF
.endproc

;; The bit of the task mask for each part from <FOUND_CONTENT> on, or 0 for none.
TaskMasks:
    .word TASK_CONTENT, TASK_DRAG, TASK_GROW, TASK_CLOSE, TASK_ZOOM, TASK_INFO, 0, 0, TASK_SCROLL

;; TaskMasterContent: follows the mouse in the controls of a window's content. Only <TaskMaster> calls it.
;; Out: A = 0, carry = clear
.proc TaskMasterContent
    ;; The pointer to the task record.
    Task = $0D

    ;; The first word of the caller's result: what was found, if the second one is 0.
    FoundPart = $11

    ;; The second word: <FOUND_CONTROL>, <FOUND_CONTENT> or 0.
    Result = $13

    ;; The return addresses, which move over the parameter.
    ReturnMiddle = $09

    ;; Their last word.
    ReturnHigh = $0B

    ;; Their first word.
    ReturnLow = $07

    ;; The high word of the pointer.
    AboveTask = $0F

    pha
    pha
    phd
    tsc
    tcd
    lda #FOUND_CONTENT
    sta Result
    stz FoundPart
    ldy #TASK_MASK + 2
    lda [Task],y
    and #TASK_CONTROLS
    bne CheckFront
    brl End

    ;; The mask has the bit. Is the window the first one?
    CheckFront:
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    pla
    plx
    ldy #TASK_DATA
    cmp [Task],y
    bne NotThis
    txa
    iny
    iny
    cmp [Task],y
    beq IsFront

    ;; It isn't: the click is the program's.
    NotThis:
    brl End

    ;; It is.
    IsFront:
    ldy #TASK_CONTROL
    lda #0

    ;; Clears the control's handle, parts and number.
    ClearWord:
    sta [Task],y
    iny
    iny
    cpy #TASK_CLICK_LINE
    bcc ClearWord
    jsr PushTaskData
    ldx #TOOL_START_DRAWING
    jsl ToolDispatcher
    pha
    lda Task
    clc
    adc #TASK_CONTROL
    tax
    lda AboveTask
    adc #0
    pha
    phx
    ldy #TASK_COLUMN
    lda [Task],y
    pha
    dey
    dey
    lda [Task],y
    pha
    jsr PushTaskData
    ldx #TOOL_FIND_CONTROL
    jsl ToolDispatcher
    pla
    ldy #TASK_PART
    sta [Task],y
    tay
    bne HasControl
    brl NoControl

    ;; The mouse is in a control.
    HasControl:
    pha
    pha
    ldy #TASK_CONTROL + 2
    lda [Task],y
    pha
    dey
    dey
    lda [Task],y
    pha
    ldx #TOOL_GET_CTL_ID
    jsl ToolDispatcher
    pla
    plx
    bcs Track
    ldy #TASK_CONTROL_ID
    sta [Task],y
    iny
    iny
    txa
    sta [Task],y

    ;; Follows it.
    Track:
    pha
    ldy #TASK_COLUMN
    lda [Task],y
    pha
    dey
    dey
    lda [Task],y
    pha
    pea $FFFF
    pea $FFFF
    jsr PushTaskControl
    ldx #TOOL_TRACK_CONTROL
    jsl ToolDispatcher
    ldy #TASK_PART
    lda [Task],y
    cmp #PART_ARROW
    bcc CheckTracked
    cmp #PART_REPEAT_END
    bcs CheckTracked
    pla
    bra WasTracked

    ;; Was the button released in the control?
    CheckTracked:
    pla
    beq NotTracked

    ;; It was, or it is a part that repeats: stores the part, and changes a check box or a radio button.
    WasTracked:
    ldy #TASK_PART + 2
    sta [Task],y
    jsr PushTaskControl
    pla
    plx
    jsr ChangeCheck
    lda #FOUND_CONTROL
    ldx #0
    bra StoreResult

    ;; It is in none.
    NoControl:
    lda #FOUND_CONTENT
    ldx #0
    bra StoreResult

    ;; It was released elsewhere.
    NotTracked:
    lda #0
    ldx #FOUND_CONTENT

    ;; Stores the two words.
    StoreResult:
    sta Result
    stx FoundPart
    lda #0
    pha
    pha
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher

    ;; Moves the return addresses, and returns.
    End:
    lda ReturnHigh
    sta AboveTask
    lda ReturnMiddle
    sta Task
    lda ReturnLow
    sta ReturnHigh
    pld
    pla
    pla
    pla
    pla
    lda #0
    clc
    rtl
.endproc

;; Pushes the long word <TASK_DATA> of the task record, under the return address: the pointer to the window.
.proc PushTaskData
    plx
    ldy #TASK_DATA + 2
    bra PushTaskControl::Push
.endproc

;; Pushes the handle of the control in the task record, under the return address.
.proc PushTaskControl
    plx
    ldy #TASK_CONTROL + 2

    ;; Pushes the long word whose high word is at Y.
    Push:
    lda [TaskMasterContent::Task],y
    pha
    dey
    dey
    lda [TaskMasterContent::Task],y
    pha
    phx
    rts
.endproc

;; TaskMasterKey: looks for a menu item with the key, and gives the key to a control if there is none. Only
;; <TaskMaster> calls it, and its direct page is the caller's.
;; Out: A = 0, carry = clear
.proc TaskMasterKey
    ;; <TaskMaster>'s variables.
    CallerPage = $01

    ;; The return addresses, which move over the parameters.
    ReturnLow = $03

    ;; The next word of them.
    ReturnMiddle = $05

    ;; Their last word.
    ReturnHigh = $07

    ;; The pointer to the first window.
    FrontWindow = $09

    ;; The pointer to the task record.
    Task = $0D

    ;; The first word of the caller's result: what was found, if the second one is 0.
    FoundPart = $11

    ;; The second word: the event, <FOUND_CONTROL>, what was found for a menu item, or 0.
    Result = $13

    phd
    tsc
    tcd
    ldy #0
    lda [Task],y
    sta FoundPart
    sta Result
    ldx CallerPage
    lda l:TaskMaster::EventGiven,x
    bne NotInMenu
    ldy #TASK_MASK
    lda [Task],y
    and #TASK_MENU_KEY
    beq NotInMenu
    pei (Task + 2)
    pei (Task)
    lda #0
    pha
    pha
    ldx #TOOL_MENU_KEY
    jsl ToolDispatcher

    ; The next call uses <TaskMaster>'s variables. What it doesn't find leaves <EVENT_KEY> as the result, also for a key
    ; that repeats.
    phd
    lda CallerPage
    tcd
    ldx #EVENT_KEY
    stx TaskMaster::FoundPart
    jsr TaskMenu::DoItem
    lda TaskMaster::FoundPart
    pld
    stx Result
    cpx #EVENT_KEY
    beq NotInMenu
    sta FoundPart
    bra End

    ;; No menu item has the key.
    NotInMenu:
    ; The flag of <TaskMaster> is $FFFF for a desk accessory's own event.
    ldy #4
    lda [FrontWindow],y
    ldx CallerPage
    eor l:TaskMaster::EventGiven,x
    and #$8000
    beq CheckControls
    brl End

    ;; Are controls to get it?
    CheckControls:
    lda l:TaskMaster::MaskHigh,x
    and #TASK_CONTROL_KEY
    beq End
    ldy #TASK_CONTROL
    lda #0

    ;; Clears the control's handle, parts and number.
    ClearWord:
    sta [Task],y
    iny
    iny
    cpy #TASK_CLICK_LINE
    bcc ClearWord
    lda FrontWindow
    ora FrontWindow + 2
    beq End
    pei (FrontWindow + 2)
    pei (FrontWindow)
    ldx #TOOL_START_DRAWING
    jsl ToolDispatcher
    pha
    pea 0
    pei (FrontWindow + 2)
    pei (FrontWindow)
    pei (Task + 2)
    pei (Task)
    ldx #TOOL_SEND_EVENT_TO_CTL
    jsl ToolDispatcher
    pla
    beq PutOriginBack
    lda #FOUND_CONTROL
    sta Result
    ldy #TASK_DATA
    lda FrontWindow
    sta [Task],y
    ldy #TASK_DATA + 2
    lda FrontWindow + 2
    sta [Task],y
    ldy #TASK_CONTROL + 2
    lda [Task],y
    tax
    dey
    dey
    lda [Task],y
    jsr ChangeCheck

    ;; Has the port's origin be its first place.
    PutOriginBack:
    lda #0
    pha
    pha
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher

    ;; Moves the return addresses, and returns.
    End:
    lda ReturnHigh
    sta Task + 2
    lda ReturnMiddle
    sta Task
    lda ReturnLow
    sta FrontWindow + 2
    pld
    pla
    pla
    pla
    pla
    lda #0
    clc
    rtl
.endproc

;; TaskMasterDA: does what the task record's mask has it do for an event that a desk accessory has got, as
;; <TaskMaster>.
;; In: A = the tool set's direct page
;; Out: A = 0, or an error, carry = set for an error
.proc TaskMasterDA
    phd
    phb
    tcd
    pea $FFFF
    brl TaskMaster::Start
.endproc

;; Loads the task record's data, the pointer to a window, to the variable for the window.
.proc LoadTaskData
    ldy #TASK_DATA
    lda [TaskMaster::TaskLow],y
    sta TaskMaster::TaskWindow
    iny
    iny
    lda [TaskMaster::TaskLow],y
    sta TaskMaster::TaskWindow + 2
    rts
.endproc

;; Has the program's routine draw a window's content, between <BeginUpdate> and <EndUpdate>. The routine gets the
;; program's direct page and data bank.
;; Out: A = 0, or <EVENT_UPDATE> if the window has no routine
.proc DrawContent
    ldx #EVENT_UPDATE
    ldy #WINDOW_CONTENT_DRAW
    lda [TaskMaster::TaskWindow],y
    iny
    ora [TaskMaster::TaskWindow],y
    beq Exit
    jsr PushTaskWindow
    ldx #TOOL_BEGIN_UPDATE
    jsl ToolDispatcher
    jsr PushTaskWindow
    ldx #TOOL_START_DRAWING
    jsl ToolDispatcher
    ldy #WINDOW_CONTENT_DRAW + 1
    lda [TaskMaster::TaskWindow],y
    tax
    dey
    lda [TaskMaster::TaskWindow],y
    phd
    phb
    pei (TaskMaster::DataBank - 1)
    plb
    plb
    pei (TaskMaster::ProgramPage)
    pld
    jsl FIRMWARE_BANK + CallRoutine
    plb
    pld
    jsr ResetOrigin
    jsr PushTaskWindow
    ldx #TOOL_END_UPDATE
    jsl ToolDispatcher
    ldx #0

    ;; Gives the result.
    Exit:
    txa
    rts
.endproc

;; Pushes the pointer to the window in the task record's data, under the return address.
.proc PushTaskWindow
    plx
    ldy #TASK_DATA + 2
    lda [TaskMaster::TaskLow],y
    pha
    dey
    dey
    lda [TaskMaster::TaskLow],y
    pha
    phx
    rts
.endproc

;; Has the user take a menu item, and does what is to be done for it.
;; Out: X = 0 for an item that is done, or what was found, as <FOUND_MENU_BAR>
.proc TaskMenu
    lda TaskMaster::MaskLow
    and #TASK_MENU_SELECT
    bne Select

    ;; Returns with X as it is.
    Nothing:
    rts

    ;; Has the user take an item.
    Select:
    pei (TaskMaster::TaskHigh)
    pei (TaskMaster::TaskLow)
    lda #0
    pha
    pha
    ldx #TOOL_MENU_SELECT
    jsl ToolDispatcher
    ldx #0

    ;; <TaskMasterKey> comes here too. The record's data has the item.
    DoItem:
    ldy #TASK_DATA
    lda [TaskMaster::TaskLow],y
    bne HasItem
    lda TaskMaster::MaskLow
    and #TASK_INACTIVE
    beq Nothing
    iny
    iny
    lda [TaskMaster::TaskLow],y
    beq Nothing
    ldx #FOUND_INACTIVE_ITEM
    rts

    ;; It is one. Whose is it, by its number?
    HasItem:
    ldx #FOUND_MENU_BAR
    cmp #ITEM_PROGRAM
    bcs AskControls
    cmp #ITEM_UNDO
    bcs Special
    brl Accessory

    ;; One of the special ones, which are for a desk accessory if its window is the first one.
    Special:
    lda TaskMaster::MaskLow
    and #TASK_SPECIAL
    beq JustSpecial
    pha
    jsr PushFrontWindow
    ldx #TOOL_GET_SYS_W_FLAG
    jsl ToolDispatcher
    pla
    bne ForAccessory
    brl NoAccessory

    ;; It is. Is it Close?
    ForAccessory:
    ldy #TASK_DATA
    lda [TaskMaster::TaskLow],y
    cmp #ITEM_CLOSE
    bne Edit
    jsr PushFrontWindow
    ldx #TOOL_CLOSE_NDA_BY_WIN_PTR
    jsl ToolDispatcher
    lda #FOUND_CLOSED
    brl Done

    ;; One of the Edit menu.
    Edit:
    pha
    sec
    sbc #(ITEM_UNDO - 1)
    pha
    ldx #TOOL_SYSTEM_EDIT
    jsl ToolDispatcher
    lda #FOUND_EDITED
    plx
    bne Done

    ;; The program does it.
    JustSpecial:
    ldx #FOUND_SPECIAL
    rts

    ;; Does a control take the item? The record's kind is the part's number for that.
    AskControls:
    ldy #TASK_MASK + 2
    lda [TaskMaster::TaskLow],y
    and #TASK_CONTROL_MENU
    beq Exit
    phx
    lda [TaskMaster::TaskLow]
    pha
    txa
    sta [TaskMaster::TaskLow]
    pha
    pea $FFFF
    pea 0
    pea 0
    pei (TaskMaster::TaskHigh)
    pei (TaskMaster::TaskLow)
    ldx #TOOL_SEND_EVENT_TO_CTL
    jsl ToolDispatcher
    pla
    beq NotTaken
    pla
    sta [TaskMaster::TaskLow]
    pla
    lda #FOUND_CONTROL_MENU
    bra Done

    ;; None does.
    NotTaken:
    pla
    sta [TaskMaster::TaskLow]
    plx

    ;; Returns.
    Exit:
    rts

    ;; The first window is the program's.
    NoAccessory:
    ldx #FOUND_SPECIAL
    bra AskControls

    ;; An item with a desk accessory's number: opens it.
    Accessory:
    ldx #FOUND_DESK_ACCESSORY
    lda TaskMaster::MaskLow
    and #TASK_OPEN_ACCESSORY
    beq AccessoryExit
    pha
    ldy #TASK_DATA
    lda [TaskMaster::TaskLow],y
    pha
    ldx #TOOL_OPEN_NDA
    jsl ToolDispatcher
    pla
    lda #FOUND_DESK_ACCESSORY

    ;; Stores what was done, and has the menu's title not be highlighted any more.
    Done:
    sta TaskMaster::FoundPart
    pea 0
    ldy #TASK_DATA + 2
    lda [TaskMaster::TaskLow],y
    pha
    ldx #TOOL_HILITE_MENU
    jsl ToolDispatcher
    ldx #0

    ;; Returns.
    AccessoryExit:
    rts
.endproc

;; Pushes the pointer to the first window, under the return address.
.proc PushFrontWindow
    plx
    pha
    pha
    phx
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    pla
    plx
    sta 3,s
    txa
    sta 5,s
    rts
.endproc

;; Draws a window's controls anew, if the task mask has <TASK_REDRAW>, and its frame doesn't have
;; <FRAME_CONTROLS_INDEPENDENT>.
.proc RedrawControls
    lda TaskMaster::MaskLow
    and #TASK_REDRAW
    beq Exit
    jsr LoadTaskWindow
    ldy #WINDOW_FRAME
    lda [TaskMaster::TaskWindow],y
    and #FRAME_CONTROLS_INDEPENDENT
    bne Exit
    jsr LoadTaskData
    ldy #TASK_MODIFIERS
    lda [TaskMaster::TaskLow],y
    and #1
    pha
    pei (TaskMaster::TaskWindow + 2)
    pei (TaskMaster::TaskWindow)
    ldx #TOOL_TELL_WINDOW_STATE
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Loads the pointer to the record of the window in the task record's data, or 0.
.proc LoadTaskWindow
    stz TaskMaster::TaskWindow
    stz TaskMaster::TaskWindow + 2
    ldy #TASK_DATA + 2
    lda [TaskMaster::TaskLow],y
    dey
    dey
    tax
    beq Exit
    lda [TaskMaster::TaskLow],y
    sec
    sbc #WINDOW_POINTER_PORT
    sta TaskMaster::TaskWindow
    bcs StoreHigh
    dex

    ;; Stores the high word.
    StoreHigh:
    stx TaskMaster::TaskWindow + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Changes the value of a check box that the user has clicked, and has a radio button be the one that is on.
;; In: A = the low word of the control's handle, X = its high word
.proc ChangeCheck
    ;; The control's handle.
    ControlHandle = $03

    ;; The pointer to its record.
    ControlPointer = $07

    phx
    pha
    phx
    pha
    phd
    tsc
    tcd
    lda [ControlHandle]
    tax
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    stx ControlPointer
    ldy #CONTROL_PROCEDURE
    lda [ControlPointer],y
    bne Exit
    iny
    iny
    lda [ControlPointer],y
    and #$7FFF
    cmp #CONTROL_CHECK_BOX_KIND
    bne CheckRadio
    pha
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_GET_CTL_VALUE
    jsl ToolDispatcher
    pla
    beq SetOn
    pea 0
    bra SetValue

    ;; Is it a radio button?
    CheckRadio:
    cmp #CONTROL_RADIO_KIND
    bne Exit

    ;; It gets the value 1.
    SetOn:
    pea 1

    ;; Sets the value that is on the stack.
    SetValue:
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    pld
    pla
    pla
    pla
    pla
    rts
.endproc

;; Counts a click: 1 more than before, if it comes soon enough after the last one and near its place, and otherwise 1.
;; In: A = the low word of the pointer to the task record, X = its high word
.proc CountClick
    ;; The pointer to the task record.
    Task = $03

    phx
    pha
    phd
    tsc
    tcd
    ldy #TASK_MASK + 2
    lda [Task],y
    and #TASK_MULTIPLE_CLICKS
    beq Exit

    ; The time between the two, of which the high word must be 0.
    ldy #TASK_CLICK_COUNT
    lda [Task],y
    beq First
    ldy #TASK_TIME
    lda [Task],y
    sec
    ldy #TASK_CLICK_TIME
    sbc [Task],y
    tax
    ldy #TASK_TIME + 2
    lda [Task],y
    ldy #TASK_CLICK_TIME + 2
    sbc [Task],y
    bne First
    phx
    pha
    pha
    ldx #TOOL_GET_DBL_TIME
    jsl ToolDispatcher
    pla
    plx
    cmp 1,s
    pla
    bcc First

    ; It may be 4 lines above to 2 below the last one, and 7 columns to the left to 3 to the right.
    ldy #TASK_CLICK_LINE
    lda [Task],y
    sec
    ldy #TASK_LINE
    sbc [Task],y
    clc
    adc #2
    cmp #7
    bcs First
    ldy #TASK_CLICK_COLUMN
    lda [Task],y
    sec
    ldy #TASK_COLUMN
    sbc [Task],y
    clc
    adc #3
    cmp #11
    bcs First
    ldy #TASK_CLICK_COUNT
    lda [Task],y
    inc a
    bra StoreCount

    ;; It is the first click.
    First:
    lda #1
    ldy #TASK_CLICK_COUNT

    ;; Stores the count, the time and the place.
    StoreCount:
    sta [Task],y
    ldy #TASK_TIME
    ldx #TASK_CLICK_TIME + 2
    jsr CopyTaskLong
    ldy #TASK_LINE
    ldx #TASK_CLICK_COLUMN
    jsr CopyTaskLong

    ;; Returns.
    Exit:
    pld
    plx
    plx
    rts
.endproc

;; Copies a long word of the task record.
;; In: Y = its place, X = the place for it, plus 2
.proc CopyTaskLong
    lda [CountClick::Task],y
    pha
    iny
    iny
    lda [CountClick::Task],y
    txy
    sta [CountClick::Task],y
    dey
    dey
    pla
    sta [CountClick::Task],y
    rts
.endproc
