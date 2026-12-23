; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Dialog Manager ($4148A8-$415587 and $40EECA-$40FBB5)
;;
;; A dialog (<DialogRecord>) is a window with a list of items (<ItemList>): controls, texts, texts to type in, icons,
;; pictures and items that the program draws. An alert is a dialog that the ROM makes, shows until a button is pressed,
;; and takes away. It has four stages, for the first time that it is shown in a row to the fourth and later ones.
;;
;; Most routines here make a <DialogCall> frame, and have the dialog in A4, the items' handle in A3, an item
;; (<DialogItem>) in A2 and its number less 1 in D3.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls and the layouts.

;; A type of resource, 'DLOG': a <DialogTemplate>.
DIALOG_RESOURCE = 'D' << 24 | 'L' << 16 | 'O' << 8 | 'G'

;; A type of resource, 'ALRT': an <AlertTemplate>.
ALERT_RESOURCE = 'A' << 24 | 'L' << 16 | 'R' << 8 | 'T'

;; A type of resource, 'DITL': an <ItemList>.
ITEMS_RESOURCE = 'D' << 24 | 'I' << 16 | 'T' << 8 | 'L'

;; A type of resource, 'CNTL': what <GetNewControlRoutine> makes a control from.
CONTROL_TEMPLATE_RESOURCE = 'C' << 24 | 'N' << 16 | 'T' << 8 | 'L'

;; A type of resource, 'ICON': an icon.
ICON_RESOURCE = 'I' << 24 | 'C' << 16 | 'O' << 8 | 'N'

;; A type of resource, 'PICT': a <Picture>.
PICTURE_RESOURCE = 'P' << 24 | 'I' << 16 | 'C' << 8 | 'T'

;; Where a 'CNTL' has the number of its definition procedure and its variation: a word.
CONTROL_TEMPLATE_DEFINITION = 16

;; What <GetNewDialog> makes a dialog from.
.enum DialogTemplate
    ;; The window's rectangle.
    ;; Also: dBounds (INSIDEMAC3)
    BOUNDS = 0
    ;; The window's kind, as for <NewWindow>: a word.
    ;; Also: dWindProc (INSIDEMAC3)
    KIND = 8
    ;; Whether to show it: a word whose high byte counts.
    ;; Also: dVisible (INSIDEMAC3)
    VISIBLE = 10
    ;; Whether it has a close box: a word whose high byte counts.
    ;; Also: dGoAway (INSIDEMAC3)
    GOES_AWAY = 12
    ;; The long for <WindowRecord::REFERENCE>.
    ;; Also: dRefCon (INSIDEMAC3)
    REFERENCE = 14
    ;; The number of the <ITEMS_RESOURCE>: a word.
    ;; Also: dItems (INSIDEMAC3)
    ITEMS = 18
    ;; The title, a string.
    ;; Also: dTitle (INSIDEMAC3)
    TITLE = 20
.endenum

;; What an alert is made from.
.enum AlertTemplate
    ;; The window's rectangle.
    ;; Also: aBounds (INSIDEMAC3)
    BOUNDS = 0
    ;; The number of the <ITEMS_RESOURCE>: a word.
    ;; Also: aItems (INSIDEMAC3)
    ITEMS = 8
    ;; Four bits for each stage, the first in the word's lowest: <ALERT_SOUNDS>, <ALERT_SHOWN_BIT> and over them the
    ;; default button's number less 1.
    ;; Also: aStages (INSIDEMAC3)
    STAGES = 10
.endenum

;; The bits of an alert's stage.
ALERT_STAGE = $0F

;; Of those, the bits for the number of its sound.
;; Also: volBits (INSIDEMAC3)
ALERT_SOUNDS = 3

;; Of those, the bit that is set if the alert's window is shown.
ALERT_SHOWN_BIT = 2

;; The last of an alert's stages, from 0.
LAST_STAGE = 3

;; The list of a dialog's items: how many there are less 1, a word, and then the items, each a <DialogItem>.
.enum ItemList
    ;; How many items there are less 1: a word.
    ;; Also: dlgMaxIndex (INSIDEMAC3)
    LAST = 0
    ;; The first item.
    FIRST = 2
.endenum

;; An item of a dialog. The next one follows its data, at an even address.
.enum DialogItem
    ;; Its handle, or for an item of the program's the address of the routine that draws it, or 0. The resource has 0.
    ;; Also: itmHndl (INSIDEMAC3)
    HANDLE = 0
    ;; Its rectangle, in the window's coordinates.
    ;; Also: itmRect (INSIDEMAC3)
    BOX = 4
    ;; What it is, a byte: <ItemType>, and <ITEM_DISABLED_BIT>.
    ;; Also: itmType (INSIDEMAC3)
    TYPE = 12
    ;; How many bytes of data follow: a byte.
    LENGTH = 13
    ;; The data: a text or a button's title, or the number of a resource, a word.
    DATA = 14
.endenum

;; What is added to the length of an item's data for the length of the item, before that is made even.
DIALOG_ITEM_BYTES = 15

;; What an item is. A control has its kind added.
.enum ItemType
    ;; One of the program's, which has a routine to draw it.
    ;; Also: userItem (INSIDEMAC3)
    PROGRAM = 0
    ;; A button, or with 1 added a check box, with 2 a round one, or with <RESOURCE_CONTROL> one from a resource.
    ;; Also: ctrlItem (INSIDEMAC3)
    CONTROL = 4
    ;; A text.
    ;; Also: statText (INSIDEMAC3)
    TEXT = 8
    ;; A text that the user can type in.
    ;; Also: editText (INSIDEMAC3)
    INPUT = 16
    ;; An icon.
    ;; Also: iconItem (INSIDEMAC3)
    ICON = 32
    ;; A picture.
    ;; Also: picItem (INSIDEMAC3)
    PICTURE = 64
.endenum

;; The bit of <ItemType::CONTROL>.
CONTROL_ITEM_BIT = 2

;; The bit of <ItemType::INPUT>.
INPUT_ITEM_BIT = 4

;; The bits of a control item's kind.
CONTROL_KINDS = 3

;; The kind for a control that is made from a <CONTROL_TEMPLATE_RESOURCE>.
;; Also: resCtrl (INSIDEMAC3)
RESOURCE_CONTROL = 3

;; Of an item's type: a click in it isn't reported.
ITEM_DISABLED_BIT = 7

;; What <DoForItems> does with each item.
.enum ItemAction
    ;; Keep what it is drawn from in memory.
    KEEP = -2
    ;; Let that be purged again.
    LET_GO = -1
    ;; Make its handle.
    MAKE = 0
    ;; Draw it.
    DRAW = 1
    ;; Free its text or its control.
    FREE = 2
    ;; Draw it if a region touches it.
    UPDATE = 3
.endenum

;; What <DialogRecord::TEXT_ITEM> is without such an item.
NO_TEXT_ITEM = -1

;; What <SelectItemText> takes for leaving the selection as it is.
KEEP_SELECTION = -2

;; What <TextRecord::START> and <TextRecord::END> are for all of a text: from character 0 to 32767.
SELECT_ALL = 32767

;; What <HideDItem> adds to an item's left and right, so that it is outside of the window.
HIDDEN_ITEM_DISTANCE = $4000

;; An item whose left is this or more is taken as hidden.
HIDDEN_ITEM_LEFT = $2000

;; How far an item for typing has its frame outside its rectangle.
INPUT_FRAME_DISTANCE = 3

;; How far the default button has its frame outside its rectangle.
DEFAULT_FRAME_DISTANCE = 4

;; What marks a place in a text for one of the strings of <ParamText>, before a digit from 0.
TEXT_MARK = '^'

;; How many ticks <StandardBeep> beeps.
BEEP_TICKS = 3

;; How many ticks it waits after each beep.
BEEP_WAIT_TICKS = 6

;; How many ticks <ReturnKeyFilter> shows a button as pressed.
PRESSED_TICKS = 8

;; The part of a button.
;; Also: inButton (INSIDEMAC3)
BUTTON_PART = 10

;; The window's kind for an alert, a plain box with a double frame.
ALERT_WINDOW = WindowShape::DIALOG

;; The events that <ModalDialogRoutine> waits for: 0 to 6, and <WINDOW_ACTIVATE>.
MODAL_EVENTS = $017F

;; An event for a key that is held.
;; Also: autoKeyEvt (INSIDEMAC3)
KEY_HELD = 5

;; What the Enter key gives.
ENTER_CHARACTER = 3

;; What the Return key gives.
RETURN_CHARACTER = 13

;; What the Tab key gives.
TAB_CHARACTER = 9

;; The event's modifiers' bit for a Shift key, in their high byte.
SHIFT_KEY_BIT = 1

;; The frame of most routines here, from A6. The parameters are those of the call.
.enum DialogCall
    LOCALS = -76
    ;; A copy of the event, an <EventRecord>.
    EVENT = -76
    ;; Where <GetDItemRoutine> puts what isn't needed.
    IGNORED = -60
    ;; The port that was in use.
    PORT = -44
    ;; The rectangle of the item that <GetDialogItem> gave last.
    BOX = -40
    ;; Where the mouse is, a point in the window's coordinates, or for <ModalDialogRoutine> the dialog.
    MOUSE = -28
    ;; The control that the mouse is in.
    CONTROL = -24
    ;; The window that the mouse is in.
    WINDOW = -20
    ;; The last of the parameters.
    PARAMETERS = 8
.endenum

;; The frame of <AlertRoutine>, from A6.
.enum AlertCall
    LOCALS = -76
    ;; Where <GetDItemRoutine> puts what isn't needed.
    IGNORED = -60
    ;; The port that was in use.
    PORT = -44
    ;; The default button's rectangle.
    BOX = -40
    ;; The routine that looks at each event, or 0.
    FILTER = 8
    ;; The alert's number: a word.
    NUMBER = 12
    ;; The result, a word: the number of the item that ended it, or -1 if it wasn't shown.
    RESULT = 14
.endenum

;; The frame of <GetNewDialog>, from A6.
.enum GetNewDialogCall
    LOCALS = -76
    ;; The window that it goes behind, or -1 for in front.
    BEHIND = 8
    ;; Where to put its record, or 0 for a new block.
    RECORD = 12
    ;; The dialog's number: a word.
    NUMBER = 16
    ;; The result: the dialog.
    RESULT = 18
.endenum

;; The frame of <NewDialogRoutine>, from A6. From <NewDialogCall::REFERENCE> to the result it is as for <NewWindow>.
.enum NewDialogCall
    LOCALS = -76
    ;; The items' handle.
    ITEMS = 8
    ;; The window's reference value, the last of the parameters that <NewWindow> gets too.
    REFERENCE = 12
    ;; Where to put its record, or 0 for a new block.
    RECORD = 34
    ;; The result: the dialog.
    RESULT = 38
.endenum

;; The frame of <ReturnKeyFilter>, from A6.
.enum FilterCall
    LOCALS = -76
    ;; Where to put the item's number, a word.
    ITEM = 8
    ;; The event.
    EVENT = 12
    ;; The dialog.
    DIALOG = 16
    ;; The result, a Boolean: a word, whose high byte says.
    RESULT = 20
.endenum

;; The frame of <DialogSelectRoutine>, from A6.
.enum DialogEventCall
    LOCALS = -76
    ;; The event's copy.
    EVENT_COPY = -76
    ;; Where to put the item's number, a word.
    ITEM = 8
    ;; Where to put the dialog.
    DIALOG = 12
    ;; The event.
    EVENT = 16
    ;; The result, a Boolean: a word, whose high byte says.
    RESULT = 20
.endenum

;; The frame of <GetDItemRoutine>, from A6.
.enum GetItemCall
    LOCALS = -76
    ;; Where to put the rectangle, or 0.
    BOX = 8
    ;; Where to put the handle.
    HANDLE = 12
    ;; Where to put the type, a word.
    TYPE = 16
    ;; The item's number: a word.
    NUMBER = 20
    ;; The dialog.
    DIALOG = 22
.endenum

;; The frame of <SetDItem>, from A6.
.enum SetItemCall
    LOCALS = -76
    ;; The address of the new rectangle.
    BOX = 8
    ;; The new handle, or the address of the program's routine.
    HANDLE = 12
    ;; The new type: a word.
    TYPE = 16
    ;; The item's number: a word.
    NUMBER = 18
    ;; The dialog.
    DIALOG = 20
.endenum

;; The frame of <SelIText>, from A6.
.enum SelectCall
    LOCALS = -76
    ;; Where the selection ends, a word, and after it where it starts, a word.
    SELECTION = 8
    ;; The item's number: a word.
    NUMBER = 12
    ;; The dialog.
    DIALOG = 14
.endenum

;; The frame of <HideDItem> and <ShowDItem>, from A6.
.enum HideCall
    LOCALS = -76
    ;; The item's number: a word.
    NUMBER = 8
    ;; The dialog.
    DIALOG = 10
.endenum

;; Where an alert has its icon.
AlertIconBox:
    .dbyt $000A, $0014, $002A, $0034

;; An empty string, an alert's title.
EmptyTitle:
    .byte $00, $00

;; Sets up the Dialog Manager: the InitDialogs trap.
;; In: 4(a7) = the routine for the system error alert's Resume button, or 0
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc InitDialogsRoutine
    bsr.w BeginDialogCall
    move.l [DialogCall::PARAMETERS,a6],[ResumeProc].w
    clr.w [ACount].w

    ; No alert was shown yet, no strings are set, and the font is the System's.
    st [ANumber].w
    lea [DABeeper].w,a0
    lea [StandardBeep,pc],a1
    move.l a1,[a0]+
    clr.l [a0]+
    clr.l [a0]+
    clr.l [a0]+
    clr.l [a0]+
    clr.w [DlgFont].w
    moveq #4,d0
    bra.w EndDialogCall
.endproc

;; Beeps as often as an alert's sound number says: what <DABeeper> usually has.
;; In: 4(a7) = the number, a word
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc StandardBeep
    movea.l [a7]+,a1
    move.w [a7]+,d2
    NextBeep:
    beq Done
    move.w #BEEP_TICKS,-[a7]
    Trap SysBeep
    movea.w #BEEP_WAIT_TICKS,a0
    Trap Delay
    subq.w #1,d2
    bra NextBeep
    Done:
    jmp [a1]
.endproc

;; Presses a dialog's default button for the Return and Enter keys: what <ModalDialogRoutine> uses if the program gives
;; it no routine of its own to look at the events.
;; In: 4(a7) = where to put the item's number, a word, 8(a7) = the event (<EventRecord>), 12(a7) = the dialog
;; Out: a7 = without the parameters, (a7) = whether it was pressed, a Boolean in the high byte of a word that the caller
;;   has made room for
;; Keeps: d3-d7, a2-a6
.proc ReturnKeyFilter
    bsr.w BeginDialogCall
    movea.l [FilterCall::DIALOG,a6],a4
    bsr.w UseDialog
    clr.w [FilterCall::RESULT,a6]
    movea.l [FilterCall::EVENT,a6],a0
    cmpi.w #KEY_DOWN,[a0]
    bne Done
    cmpi.b #ENTER_CHARACTER,[EventRecord::MESSAGE + 3,a0]
    beq IsReturn
    cmpi.b #RETURN_CHARACTER,[EventRecord::MESSAGE + 3,a0]
    bne Done
    IsReturn:
    move.w [DialogRecord::DEFAULT_ITEM,a4],d3
    movea.l [FilterCall::ITEM,a6],a1
    move.w d3,[a1]
    subq.w #1,d3
    bsr.w GetDialogItem

    ; A button is shown as pressed for a moment. If it is disabled, nothing happens.
    bsr.w GetHandleAndType
    andi.w #ItemType::CONTROL | CONTROL_KINDS,d0
    cmpi.w #ItemType::CONTROL,d0
    bne Pressed
    move.b [DialogItem::TYPE,a2],d0
    bmi Done

    ; The parameters of the second call go on the stack first.
    move.l a0,-[a7]
    clr.w -[a7]
    move.l a0,-[a7]
    move.w #BUTTON_PART,-[a7]
    Trap HiliteControl
    movea.w #PRESSED_TICKS,a0
    Trap Delay
    Trap HiliteControl
    Pressed:
    addq.b #1,[FilterCall::RESULT,a6]
    Done:
    bsr.w LeaveDialog
    moveq #4 + 4 + 4,d0
    bra.w EndDialogCall
.endproc

;; Shows an alert with the icon for a stop: the StopAlert trap. The parameters and the result are as for <AlertRoutine>.
;; Keeps: d3-d7, a2-a6
.proc StopAlert
    moveq #0,d0
    bra AlertRoutine::WithIcon
.endproc

;; Shows an alert with the icon for a note: the NoteAlert trap. The parameters and the result are as for <AlertRoutine>.
;; Keeps: d3-d7, a2-a6
.proc NoteAlert
    moveq #1,d0
    bra AlertRoutine::WithIcon
.endproc

;; Shows an alert with the icon for a warning: the CautionAlert trap. The parameters and the result are as for
;; <AlertRoutine>.
;; Keeps: d3-d7, a2-a6
.proc CautionAlert
    moveq #2,d0
    bra AlertRoutine::WithIcon
.endproc

;; Shows an alert, beeps, and waits until one of its items is chosen: the Alert trap.
;; In: 4(a7) = a routine that looks at each event, or 0 for <ReturnKeyFilter>, 8(a7) = the number of the
;;   <ALERT_RESOURCE>, a word
;; Out: a7 = without the parameters, (a7) = the item's number, or -1 if this stage of the alert isn't shown, a word that
;;   the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc AlertRoutine
    moveq #-1,d0

    ;; Does it with an icon.
    ;; In: d0 = the number of the <ICON_RESOURCE>, or -1 for none, a word
    WithIcon:
    bsr.w BeginDialogCall
    move.w d0,d3
    move.w [AlertCall::NUMBER,a6],d0
    bsr.w GetAlertTemplate

    ; Another alert than the last one starts with the first stage.
    move.w [ACount].w,d0
    move.w [AlertCall::NUMBER,a6],d1
    cmp.w [ANumber].w,d1
    beq StageKnown
    move.w d1,[ANumber].w
    moveq #0,d0
    StageKnown:
    move.w d0,[ACount].w
    move.w [AlertTemplate::STAGES,a1],d4
    NextStage:
    subq.w #1,d0
    blt StageBits
    lsr.w #4,d4
    bra NextStage
    StageBits:
    andi.w #ALERT_STAGE,d4
    move.l d4,d0
    andi.w #ALERT_SOUNDS,d0
    bsr.w MakeSound
    btst #ALERT_SHOWN_BIT,d4
    bne ShowIt
    move.w [MinusOne].w,[AlertCall::RESULT,a6]
    bra.w NextTime
    ShowIt:
    move.l #(1 << (WINDOW_ACTIVATE + 1)) - 1,d0
    Trap FlushEvents
    move.w [AlertTemplate::ITEMS,a1],d0
    bsr.w CopyItems
    movea.l [a2],a1

    ; The new dialog's place on the stack stays for <SetPort>.
    subq.w #4,a7
    clr.l -[a7]
    pea [a1]
    pea [EmptyTitle,pc]
    st -[a7]
    move.w #ALERT_WINDOW,-[a7]
    move.l [MinusOne].w,-[a7]
    clr.w -[a7]
    clr.l -[a7]
    move.l a0,-[a7]
    Trap NewDialog
    movea.l [a7],a4
    pea [AlertCall::PORT,a6]
    Trap GetPort
    Trap SetPort
    tst.w d3
    bmi IconDrawn
    subq.w #4,a7
    move.w d3,-[a7]
    Trap GetIcon
    move.l [a7]+,d0
    beq IconDrawn
    pea [AlertIconBox,pc]
    move.l d0,-[a7]
    Trap PlotIcon

    ; The highest bit of the stage is the default button's number less 1.
    IconDrawn:
    asr.w #3,d4
    addq.w #1,d4
    move.w d4,[DialogRecord::DEFAULT_ITEM,a4]

    ; A frame around that button.
    move.l a4,-[a7]
    move.w d4,-[a7]
    pea [AlertCall::IGNORED,a6]
    move.l [a7],-[a7]
    pea [AlertCall::BOX,a6]
    Trap GetDItem
    lea [AlertCall::BOX,a6],a0
    moveq #3,d0
    moveq #16,d1
    moveq #DEFAULT_FRAME_DISTANCE,d2
    bsr.w DrawBoxFrame
    move.l [AlertCall::FILTER,a6],-[a7]
    pea [AlertCall::RESULT,a6]
    Trap ModalDialog
    move.l [AlertCall::PORT,a6],-[a7]
    Trap SetPort
    move.l a4,-[a7]
    Trap DisposDialog
    NextTime:
    .if SE_ROM
    movea.l a2,a0
    Trap HUnlock
    .else
    bclr #LOCKED_BIT,[a2]
    .endif
    move.w [ACount].w,d1
    addq.w #1,d1
    cmpi.w #LAST_STAGE + 1,d1
    blt NewStage
    moveq #LAST_STAGE,d1
    NewStage:
    move.w d1,[ACount].w
    moveq #4 + 2,d0
    bra GetNewDialog::EndCall
.endproc

;; Gets a list of items, and makes a copy of it that a dialog can change.
;; In: d0 = the number of the <ITEMS_RESOURCE>, a word
;; Out: a0 = the copy's handle
.proc CopyItems
    subq.w #4,a7
    move.l #ITEMS_RESOURCE,-[a7]
    move.w d0,-[a7]
    Trap GetResource
    movea.l [a7]+,a0
    Trap HandToHand
    rts
.endproc

;; Calls the program's routine for an alert's sound.
;; In: d0 = the sound's number, a word
;; Keeps: d0-d7, a0-a7
.proc MakeSound
    movem.l d0-d2/a0-a2,-[a7]
    move.l [DABeeper].w,d1
    beq Done
    move.w d0,-[a7]
    movea.l d1,a0
    jsr [a0]
    Done:
    movem.l [a7]+,d0-d2/a0-a2
    rts
.endproc

;; Makes a dialog from a resource: the GetNewDialog trap.
;; In: 4(a7) = the window that it goes behind, or -1 for in front, 8(a7) = where to put its <DialogRecord>, or 0 for a
;;   new block, 12(a7) = the number of the <DIALOG_RESOURCE>, a word
;; Out: a7 = without the parameters, (a7) = the dialog, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetNewDialog
    bsr.w BeginDialogCall
    move.w [GetNewDialogCall::NUMBER,a6],d0
    bsr.w GetDialogTemplate
    subq.w #4,a7
    move.l [GetNewDialogCall::RECORD,a6],-[a7]
    move.l a1,-[a7]
    pea [DialogTemplate::TITLE,a1]
    addq.l #DialogTemplate::KIND,a1

    ; Whether it is visible, and its kind, together.
    move.l [a1]+,-[a7]
    move.l [GetNewDialogCall::BEHIND,a6],-[a7]
    move.w [a1]+,-[a7]
    move.l [a1]+,-[a7]
    move.w [a1]+,d0
    bsr CopyItems
    move.l a0,-[a7]
    Trap NewDialog
    .if SE_ROM
    movea.l a2,a0
    Trap HUnlock
    .else
    bclr #LOCKED_BIT,[a2]
    .endif
    move.l [a7]+,[GetNewDialogCall::RESULT,a6]
    moveq #4 + 4 + 2,d0
    EndCall:
    bra NewDialogRoutine::EndCall
.endproc

;; Makes a dialog: the NewDialog trap.
;; In: 4(a7) = the items' handle, 8(a7) = the reference value, 12(a7) = whether it has a close box, a Boolean, 14(a7) =
;;   the window that it goes behind, or -1 for in front, 18(a7) = the window's kind, a word, 20(a7) = whether to show
;;   it, a Boolean, 22(a7) = the title's address, 26(a7) = the rectangle's address, 30(a7) = where to put its
;;   <DialogRecord>, or 0 for a new block
;; Out: a7 = without the parameters, (a7) = the dialog, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc NewDialogRoutine
    bsr.w BeginDialogCall
    tst.l [NewDialogCall::RECORD,a6]
    bne RoomKnown
    move.l #DIALOG_RECORD_BYTES,d0
    Trap NewPtr
    move.l a0,[NewDialogCall::RECORD,a6]

    ; <NewWindow>'s parameters and the room for its result.
    RoomKnown:
    lea [NewDialogCall::REFERENCE,a6],a0
    moveq #NEW_WINDOW_BYTES + 4,d0
    suba.l d0,a7
    movea.l a7,a1
    Trap BlockMove
    Trap NewWindow
    movea.l [a7]+,a4
    move.l a4,[NewDialogCall::RESULT,a6]
    movea.l [NewDialogCall::ITEMS,a6],a3
    move.w #DIALOG_WINDOW,[WindowRecord::KIND,a4]
    move.l a3,[DialogRecord::ITEMS,a4]
    move.w [MinusOne].w,[DialogRecord::TEXT_ITEM,a4]
    move.w [DlgFont].w,[DrawingPort::FONT,a4]
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetPort
    move.l a4,-[a7]
    Trap SetPort
    move.w #1,[DialogRecord::DEFAULT_ITEM,a4]

    ; One <TextRecord> serves all items for typing. Its own text isn't needed.
    subq.w #4,a7
    pea [DrawingPort::RECTANGLE,a4]
    move.l [a7],-[a7]
    Trap TENew
    move.l [a7],[DialogRecord::TEXT,a4]
    movea.l [a7]+,a1
    movea.l [a1],a2
    movea.l [TextRecord::TEXT,a2],a0
    Trap DisposHandle
    Trap SetPort
    bsr.w UseDialog
    moveq #ItemAction::MAKE,d4
    bsr.w DoForItems
    bsr.w LeaveDialog
    moveq #NEW_WINDOW_BYTES + 4,d0
    EndCall:
    bra IsDialogEventRoutine::EndCall
.endproc

;; Finds the window that an event is for: that of the event itself, or else the one in front.
;; In: a2 = the event (<EventRecord>)
;; Out: a4 = the window, d3 = changed
.proc GetEventDialog
    move.w [a2],d3
    subq.w #WINDOW_UPDATE,d3
    beq InMessage
    subq.w #WINDOW_ACTIVATE - WINDOW_UPDATE,d3
    beq InMessage
    subq.w #4,a7
    Trap FrontWindow
    movea.l [a7]+,a4
    rts
    InMessage:
    movea.l [EventRecord::MESSAGE,a2],a4
    rts
.endproc

;; Finds if an event is for a dialog: the IsDialogEvent trap. A press of the mouse's button is only if it is in the
;; dialog's content.
;; In: 4(a7) = the event (<EventRecord>)
;; Out: a7 = without the parameter, (a7) = whether it is, a Boolean in the high byte of a word that the caller has made
;;   room for
;; Keeps: d3-d7, a2-a6
.proc IsDialogEventRoutine
    bsr.w BeginDialogCall
    clr.w [DialogCall::PARAMETERS + 4,a6]
    movea.l [DialogCall::PARAMETERS,a6],a2
    bsr GetEventDialog
    cmpi.w #DIALOG_WINDOW,[WindowRecord::KIND,a4]
    bne Done
    move.w [a2],d3
    subq.w #MOUSE_DOWN,d3
    bne IsForDialog
    subq.w #2,a7
    move.l [EventRecord::MOUSE,a2],-[a7]
    pea [DialogCall::WINDOW,a6]
    Trap FindWindow
    subq.w #WindowPart::CONTENT,[a7]+
    bne Done
    cmpa.l [DialogCall::WINDOW,a6],a4
    bne Done
    IsForDialog:
    addq.b #1,[DialogCall::PARAMETERS + 4,a6]
    Done:
    moveq #4,d0
    EndCall:
    bra DialogSelectRoutine::EndCall
.endproc

;; Handles an event for a dialog: the DialogSelect trap.
;; In: 4(a7) = where to put the item's number, a word, 8(a7) = where to put the dialog, 12(a7) = the event
;;   (<EventRecord>)
;; Out: a7 = without the parameters, (a7) = whether an item was chosen, a Boolean in the high byte of a word that the
;;   caller has made room for
;; Keeps: d3-d7, a2-a6
.proc DialogSelectRoutine
    bsr.w BeginDialogCall
    clr.w [DialogEventCall::RESULT,a6]
    movea.l [DialogEventCall::DIALOG,a6],a3
    clr.l [a3]
    movea.l [DialogEventCall::EVENT,a6],a2
    bsr GetEventDialog
    move.l a4,[a3]
    bsr.w UseDialog
    movea.l [DialogEventCall::EVENT,a6],a0
    lea [DialogEventCall::EVENT_COPY,a6],a1
    moveq #EventRecord::BUTTON + 1,d0
    Trap BlockMove
    bsr.w HandleEvent
    tst.w d3
    bmi Done
    addq.b #1,[DialogEventCall::RESULT,a6]
    Done:
    movea.l [DialogEventCall::ITEM,a6],a0
    move.w d3,[a0]
    bsr.w LeaveDialog
    moveq #4 + 4 + 4,d0
    EndCall:
    bra ModalDialogRoutine::EndCall
.endproc

;; Handles events for the dialog in front until one of its items is chosen: the ModalDialog trap.
;; In: 4(a7) = where to put the item's number, a word, 8(a7) = a routine that looks at each event first, or 0 for
;;   <ReturnKeyFilter>
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc ModalDialogRoutine
    bsr.w BeginDialogCall
    NextEvent:
    Trap SystemTask
    subq.w #4,a7
    Trap FrontWindow
    movea.l [a7]+,a0
    tst.w [DialogRecord::TEXT_ITEM,a0]
    bmi CaretDrawn
    move.l [DialogRecord::TEXT,a0],-[a7]
    Trap TEIdle

    ; Room for <GetNextEvent>'s result, and in the same place the dialog for the routine, and for its result.
    CaretDrawn:
    subq.w #4 + 2,a7
    move.w #MODAL_EVENTS,-[a7]
    pea [DialogCall::EVENT,a6]
    Trap GetNextEvent
    move.l [DialogCall::PARAMETERS + 4,a6],d3
    bne FilterKnown
    lea [ReturnKeyFilter,pc],a0
    move.l a0,d3
    FilterKnown:
    Trap FrontWindow
    pea [DialogCall::EVENT,a6]
    move.l [DialogCall::PARAMETERS,a6],-[a7]
    movea.l d3,a0
    jsr [a0]
    tst.b [a7]+
    bne Done

    ; An event that the dialog doesn't get only beeps, if it is a press of the mouse's button.
    subq.w #2,a7
    pea [DialogCall::EVENT,a6]
    Trap IsDialogEvent
    tst.w [a7]+
    beq NotForDialog
    subq.w #2,a7
    pea [DialogCall::EVENT,a6]
    pea [DialogCall::MOUSE,a6]
    move.l [DialogCall::PARAMETERS,a6],-[a7]
    Trap DialogSelect
    tst.w [a7]+
    ble NextEvent
    Done:
    moveq #4 + 4,d0
    EndCall:
    bra EndDialogCall
    NotForDialog:
    move.w [DialogCall::EVENT,a6],d0
    subq.w #MOUSE_DOWN,d0
    bne NextEvent
    moveq #1,d0
    bsr.w MakeSound
    bra NextEvent
.endproc

;; Begins a call: makes its <DialogCall> frame.
;; In: (a7) = the return address of the call itself, under this routine's
;; Out: a6 = the frame, (a7) = registers that <EndDialogCall> restores
;; Keeps: d0-d7, a1-a5
.proc BeginDialogCall
    movea.l [a7]+,a0
    link a6,#DialogCall::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    jmp [a0]
.endproc

;; Ends a call that <BeginDialogCall> began, and returns to its caller.
;; In: d0 = how many bytes of parameters to take off the stack
;; Out: d3-d7 = as before the call, a2-a4 = as before the call
.proc EndDialogCall
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.l d0,a7
    jmp [a0]
.endproc

;; Draws a dialog's items: the DrawDialog trap.
;; In: 4(a7) = the dialog
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc DrawDialogRoutine
    bsr BeginDialogCall
    movea.l [DialogCall::PARAMETERS,a6],a4
    bsr UseDialog
    move.l a4,-[a7]
    Trap DrawControls
    moveq #ItemAction::DRAW,d4
    bsr.w DoForItems
    bsr.w LeaveDialog
    bra CloseDialogRoutine::DropLong
.endproc

;; Draws those of a dialog's items that a region touches: the UpdtDialog trap.
;; In: 4(a7) = the region's handle, 8(a7) = the dialog
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc UpdtDialog
    bsr BeginDialogCall
    movea.l [DialogCall::PARAMETERS + 4,a6],a4
    bsr UseDialog
    move.l a4,-[a7]
    move.l [DialogCall::PARAMETERS,a6],-[a7]
    Trap UpdtControl
    moveq #ItemAction::UPDATE,d4
    bsr.w DoForItems
    bsr.w LeaveDialog
    bra.w SetIText::DropTwoLongs
.endproc

;; Takes a dialog away, but leaves its record and its list of items: the CloseDialog trap.
;; In: 4(a7) = the dialog
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc CloseDialogRoutine
    bsr BeginDialogCall
    movea.l [DialogCall::PARAMETERS,a6],a4
    bsr UseDialog

    ; With nothing in its clipping region, nothing is drawn while the items go.
    move.l [DrawingPort::CLIP,a4],-[a7]
    Trap SetEmptyRgn
    moveq #ItemAction::FREE,d4
    bsr.w DoForItems
    bsr LeaveDialog
    movea.l [DialogRecord::TEXT,a4],a0
    movea.l [a0],a0
    movea.l [DialogRecord::TEXT,a4],a0
    Trap DisposHandle
    move.l a4,-[a7]
    Trap CloseWindow

    ;; Ends a call with 4 bytes of parameters.
    DropLong:
    moveq #4,d0
    EndCall:
    bra EndDialogCall
.endproc

;; Loads a dialog's list of items if it was purged, and locks it.
;; In: a4 = the dialog
;; Out: a3 = the list's handle
;; Keeps: d3-d7, a2, a4-a7
.proc LockItems
    movea.l [DialogRecord::ITEMS,a4],a3
    tst.l [a3]
    bne Loaded
    move.l a3,-[a7]
    Trap LoadResource
    Loaded:
    .if SE_ROM
    movea.l a3,a0
    Trap HLock
    .else
    bset #LOCKED_BIT,[a3]
    .endif
    rts
.endproc

;; Makes a dialog's port the one in use, locks its items, and selects the first item for typing if none was yet.
;; In: a4 = the dialog, a6 = <DialogCall>'s frame
;; Out: a3 = the items' handle, a2 = the item that text is typed in, or 0, DialogCall::PORT = the port that was in use,
;;   d3 = changed, d7 = changed
.proc UseDialog
    pea [DialogCall::PORT,a6]
    Trap GetPort
    move.l a4,-[a7]
    Trap SetPort
    bsr LockItems
    bsr FindTextItem
    beq Done
    bsr.w SelectItemText

    ; D1 isn't used.
    Done:
    moveq #$1A,d1
    rts
.endproc

;; Finds the item that text is typed in, or if there is none, the first one for typing that can be seen.
;; In: a4 = the dialog, a3 = the items' handle, a6 = <DialogCall>'s frame
;; Out: d3 = the item's number less 1, a word, a2 = the item, d2 = <KEEP_SELECTION>, or zero = set and a2 = 0 if there
;;   is none
.proc FindTextItem
    move.w [DialogRecord::TEXT_ITEM,a4],d3
    bmi Look
    bsr.w GetDialogItem
    bra Found
    Look:
    moveq #NO_TEXT_ITEM,d3
    Next:
    bsr.w GetNextDialogItem
    beq Done
    btst #INPUT_ITEM_BIT,[DialogItem::TYPE,a2]
    beq Next
    bsr.w IsItemInWindow
    beq Next
    Found:
    moveq #KEEP_SELECTION,d2
    Done:
    rts
.endproc

;; Undoes <UseDialog>: goes back to the port that was in use, and unlocks the items.
;; In: a3 = the items' handle, a6 = <DialogCall>'s frame
;; Keeps: d3-d7, a2-a7
.proc LeaveDialog
    move.l [DialogCall::PORT,a6],-[a7]
    Trap SetPort
    .if SE_ROM
    movea.l a3,a0
    Trap HUnlock
    .else
    bclr #LOCKED_BIT,[a3]
    .endif
    rts
.endproc

;; Takes a dialog away, and frees its list of items and its record: the DisposDialog trap.
;; In: 4(a7) = the dialog
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc DisposDialogRoutine
    movea.l [4,a7],a0
    move.l [DialogRecord::ITEMS,a0],-[a7]
    move.l a0,-[a7]
    Trap CloseDialog
    movea.l [a7]+,a0
    Trap DisposHandle
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    Trap DisposPtr
    jmp [a1]
.endproc

;; Gets a dialog's list of items.
;; In: a2 = the <DIALOG_RESOURCE>'s handle
;; Out: a2 = the list's handle
;; Keeps: d3-d7, a3-a7
.proc GetDialogItems
    movea.l [a2],a0
    move.w [DialogTemplate::ITEMS,a0],d0
    bra GetAlertItems::Get
.endproc

;; Gets an alert's list of items.
;; In: a2 = the <ALERT_RESOURCE>'s handle
;; Out: a2 = the list's handle
;; Keeps: d3-d7, a3-a7
.proc GetAlertItems
    movea.l [a2],a0
    move.w [AlertTemplate::ITEMS,a0],d0
    Get:
    subq.w #4,a7
    move.l #ITEMS_RESOURCE,-[a7]
    move.w d0,-[a7]
    CallGetResource:
    Trap GetResource
    movea.l [a7]+,a2
    rts
.endproc

;; Loads all that a dialog needs, and keeps it in memory: the CouldDialog trap.
;; In: 4(a7) = the number of the <DIALOG_RESOURCE>, a word
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc CouldDialog
    bsr.w BeginDialogCall
    lea [GetDialogTemplate,pc],a2
    lea [GetDialogItems,pc],a4
    bra CouldAlert::KeepAll
.endproc

;; Loads all that an alert needs, and keeps it in memory: the CouldAlert trap.
;; In: 4(a7) = the number of the <ALERT_RESOURCE>, a word
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc CouldAlert
    bsr.w BeginDialogCall
    lea [GetAlertTemplate,pc],a2
    lea [GetAlertItems,pc],a4
    KeepAll:
    move.w [DialogCall::PARAMETERS,a6],d0
    jsr [a2]
    beq FreeAlert::DropWord
    .if SE_ROM
    movea.l a2,a0
    Trap HUnlock
    Trap HNoPurge
    .else
    andi.b #(1 << PURGEABLE_BIT) - 1,[a2]
    .endif
    jsr [a4]
    .if SE_ROM
    movea.l a2,a0
    Trap HNoPurge
    .else
    bclr #PURGEABLE_BIT,[a2]
    .endif
    movea.l a2,a3
    moveq #ItemAction::KEEP,d4
    bsr DoForResources
    .if SE_ROM
    movea.l a2,a0
    Trap HNoPurge
    .else
    bclr #PURGEABLE_BIT,[a2]
    .endif
    bra FreeAlert::DropWord
.endproc

;; Gets an alert's resource and locks it.
;; In: d0 = its number, a word
;; Out: a2 = its handle, a1 = its address (<AlertTemplate>), zero = set if there is none
;; Keeps: d3-d7, a3-a7
.proc GetAlertTemplate
    movea.l #ALERT_RESOURCE,a0
    bra GetDialogTemplate::Get
.endproc

;; Gets a dialog's resource and locks it.
;; In: d0 = its number, a word
;; Out: a2 = its handle, a1 = its address (<DialogTemplate>), zero = set if there is none
;; Keeps: d3-d7, a3-a7
.proc GetDialogTemplate
    movea.l #DIALOG_RESOURCE,a0
    Get:
    subq.w #4,a7
    move.l a0,-[a7]
    move.w d0,-[a7]
    .if SE_ROM
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    .endif
    Trap GetResource
    movea.l [a7],a2
    .if SE_ROM
    movea.l a2,a0
    Trap HLock
    .else
    bset #LOCKED_BIT,[a2]
    .endif
    movea.l [a2],a1
    tst.l [a7]+
    rts
.endproc

;; Lets what <CouldDialog> loaded be purged again: the FreeDialog trap.
;; In: 4(a7) = the number of the <DIALOG_RESOURCE>, a word
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc FreeDialog
    bsr.w BeginDialogCall
    lea [GetDialogTemplate,pc],a2
    lea [GetDialogItems,pc],a4
    bra FreeAlert::LetAllGo
.endproc

;; Lets what <CouldAlert> loaded be purged again: the FreeAlert trap.
;; In: 4(a7) = the number of the <ALERT_RESOURCE>, a word
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc FreeAlert
    bsr.w BeginDialogCall
    lea [GetAlertTemplate,pc],a2
    lea [GetAlertItems,pc],a4
    LetAllGo:
    move.w [DialogCall::PARAMETERS,a6],d0
    jsr [a2]
    beq DropWord
    .if SE_ROM
    movea.l a2,a0
    Trap HUnlock
    .else
    bclr #LOCKED_BIT,[a2]
    .endif
    bsr.w KeepOrLetGo::LetPurge
    jsr [a4]
    bsr.w KeepOrLetGo::LetPurge
    movea.l a2,a3
    moveq #ItemAction::LET_GO,d4
    bsr DoForResources
    bsr.w KeepOrLetGo::LetPurge

    ;; Ends a call with 2 bytes of parameters.
    DropWord:
    moveq #2,d0
    EndCall:
    bra.w CloseDialogRoutine::EndCall
.endproc

;; Does the same for what each item is drawn from, and gets the window's definition procedure, number 0.
;; In: a3 = the items' handle, d4 = <ItemAction::KEEP> or <ItemAction::LET_GO>, a6 = <DialogCall>'s frame
;; Out: a2 = the definition procedure's handle
;; Keeps: d3-d7, a3-a7
.proc DoForResources
    .if SE_ROM
    movea.l a3,a0
    Trap HLock
    .else
    bset #LOCKED_BIT,[a3]
    .endif
    bsr.w DoForItems
    .if SE_ROM
    movea.l a3,a0
    Trap HUnlock
    .else
    bclr #LOCKED_BIT,[a3]
    .endif
    subq.w #4,a7
    move.l #WINDOW_RESOURCE,-[a7]
    clr.w -[a7]
    .if SE_ROM
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    .endif
    bra.w GetAlertItems::CallGetResource
.endproc

;; Sets the strings that texts in dialogs and alerts have for "^0" to "^3": the ParamText trap.
;; In: 4(a7) = the address of the string for "^3", or 0 to leave it, 8(a7) = that for "^2", 12(a7) = that for "^1",
;;   16(a7) = that for "^0"
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc ParamText
    lea [DAStrings + 4 * 4].w,a1
    moveq #3,d2
    NextString:
    move.l [4,a7],d1
    movea.l -[a1],a0
    beq Left
    move.l a0,d0
    beq NoneBefore
    Trap DisposHandle
    NoneBefore:
    movea.l d1,a0
    bsr.w MakeString
    move.l a0,[a1]

    ; The return address goes over the parameter.
    Left:
    move.l [a7]+,[a7]
    dbf d2,NextString
    rts
.endproc

;; Sets the routine for an alert's sounds: the ErrorSound trap.
;; In: 4(a7) = the routine's address, which gets the sound's number, a word on the stack, or 0 for no sound
;; Out: a7 = without the parameter
;; Keeps: d0-d7, a1-a6
.proc ErrorSound
    movea.l [a7]+,a0
    move.l [a7]+,[DABeeper].w
    jmp [a0]
.endproc

;; Gets an item's type, handle and rectangle: the GetDItem trap.
;; In: 4(a7) = where to put the rectangle, or 0, 8(a7) = where to put the handle, 12(a7) = where to put the type, a
;;   word, 16(a7) = the item's number, a word, 18(a7) = the dialog
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc GetDItemRoutine
    bsr.w BeginDialogCall
    movea.l [GetItemCall::DIALOG,a6],a4
    bsr.w UseDialog
    move.w [GetItemCall::NUMBER,a6],d3
    subq.w #1,d3
    bsr.w GetDialogItem
    beq Done
    move.l [GetItemCall::BOX,a6],d0
    beq BoxGiven
    lea [DialogItem::BOX,a2],a0
    movea.l d0,a1
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    BoxGiven:
    movea.l [GetItemCall::TYPE,a6],a0
    moveq #0,d0
    move.b [DialogItem::TYPE,a2],d0
    move.w d0,[a0]
    move.l [a2],d5
    movea.l [GetItemCall::HANDLE,a6],a0
    move.l d5,[a0]
    Done:
    bsr.w LeaveDialog
    moveq #4 + 4 + 4 + 2 + 4,d0
    EndCall:
    bra.w FreeAlert::EndCall
.endproc

;; Changes an item's type, handle and rectangle: the SetDItem trap. It isn't drawn.
;; In: 4(a7) = the rectangle's address, 8(a7) = the handle, or the address of the program's routine, 12(a7) = the type,
;;   a word, 14(a7) = the item's number, a word, 16(a7) = the dialog
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetDItem
    bsr.w BeginDialogCall
    movea.l [SetItemCall::DIALOG,a6],a4
    bsr.w UseDialog
    move.w [SetItemCall::NUMBER,a6],d3
    subq.w #1,d3
    bsr.w GetDialogItem
    beq Done
    movea.l [SetItemCall::BOX,a6],a0
    lea [DialogItem::BOX,a2],a1
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [SetItemCall::HANDLE,a6],[a2]
    move.b [SetItemCall::TYPE + 1,a6],[DialogItem::TYPE,a2]
    Done:
    bsr.w LeaveDialog
    moveq #4 + 4 + 2 + 2 + 4,d0
    EndCall:
    bra GetDItemRoutine::EndCall
.endproc

;; Copies an item's text to a string, or as much of it as 255 characters: the GetIText trap.
;; In: 4(a7) = where to put it, 8(a7) = the item's handle, from <GetDItemRoutine>
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc GetIText
    moveq #0,d1
    subq.b #1,d1
    bsr.w BeginDialogCall
    movea.l [DialogCall::PARAMETERS,a6],a1
    movea.l [DialogCall::PARAMETERS + 4,a6],a0
    Trap GetHandleSize
    cmp.l d1,d0
    ble LengthKnown
    move.l d1,d0
    LengthKnown:
    move.b d0,[a1]+
    movea.l [a0],a0
    Trap BlockMove
    bra SetIText::DropTwoLongs
.endproc

;; Changes an item's text, and draws it if its dialog is shown: the SetIText trap.
;; In: 4(a7) = the string's address, 8(a7) = the item's handle, from <GetDItemRoutine>
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetIText
    bsr.w BeginDialogCall
    movea.l [DialogCall::PARAMETERS,a6],a0
    moveq #0,d0
    move.b [a0]+,d0
    movea.l [DialogCall::PARAMETERS + 4,a6],a1
    move.l a1,d6
    Trap PtrToXHand

    ; Looks for the item in all dialogs.
    movea.l [WindowList].w,a4
    NextWindow:
    cmpi.w #DIALOG_WINDOW,[WindowRecord::KIND,a4]
    bne NotDialog
    bsr.w UseDialog
    moveq #-1,d3
    Next:
    bsr.w GetNextDialogItem
    beq Leave
    cmp.l [a2],d6
    bne Next
    cmp.w [DialogRecord::TEXT_ITEM,a4],d3
    bne LinesFound
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TECalText
    LinesFound:
    tst.b [WindowRecord::VISIBLE,a4]
    beq Leave
    pea [DialogCall::BOX,a6]
    move.l [a7],-[a7]
    Trap EraseRect
    bsr.w DrawItem
    Trap ValidRect
    Leave:
    bsr.w LeaveDialog
    NotDialog:
    movea.l [WindowRecord::NEXT,a4],a4
    move.l a4,d0
    bne NextWindow

    ;; Ends a call with 8 bytes of parameters.
    DropTwoLongs:
    moveq #4 + 4,d0
    EndCall:
    bra.w SetDItem::EndCall
.endproc

;; Selects some of an item's text, and has it typed in: the SelIText trap.
;; In: 4(a7) = where the selection ends, a word, 6(a7) = where it starts, a word, 8(a7) = the item's number, a word,
;;   10(a7) = the dialog
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SelIText
    bsr.w BeginDialogCall
    movea.l [SelectCall::DIALOG,a6],a4
    bsr.w UseDialog
    move.w [SelectCall::NUMBER,a6],d3
    subq.w #1,d3
    bsr.w GetDialogItem
    move.l [SelectCall::SELECTION,a6],d2
    swap d2
    bsr.w SelectText
    bsr.w LeaveDialog
    moveq #2 + 2 + 2 + 4,d0
    bra SetIText::EndCall
.endproc

;; Pushes the rectangle that an item is drawn in with its frame, if it has one.
;; In: a2 = the item, d3 = its number less 1, a word, a4 = the dialog
;; Out: (a7) = the rectangle, 8 bytes that the caller hasn't made room for, d1 = changed
;; Keeps: d3-d6, a2-a6
.proc PushDrawnBox
    moveq #-INPUT_FRAME_DISTANCE,d7
    move.b [DialogItem::TYPE,a2],d1
    btst #INPUT_ITEM_BIT,d1
    bne DistanceKnown
    moveq #-DEFAULT_FRAME_DISTANCE,d7
    move.w [DialogRecord::DEFAULT_ITEM,a4],d0
    subq.w #1,d0
    cmp.w d0,d3
    beq DistanceKnown
    moveq #0,d7
    DistanceKnown:
    movea.l [a7]+,a0
    move.l [DialogItem::BOX + Rectangle::BOTTOM,a2],-[a7]
    move.l [DialogItem::BOX,a2],-[a7]
    move.l a0,-[a7]
    pea [4,a7]
    move.w d7,-[a7]
    move.w d7,-[a7]
    Trap InsetRect
    rts
.endproc

;; Hides an item, by moving it far to the right: the HideDItem trap.
;; In: 4(a7) = the item's number, a word, 6(a7) = the dialog
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc HideDItem
    bsr.w BeginDialogCall
    movea.l [HideCall::DIALOG,a6],a4
    bsr.w UseDialog
    move.w [HideCall::NUMBER,a6],d3
    subq.w #1,d3
    bsr.w GetDialogItem
    beq Done
    move.w [DialogItem::BOX + Rectangle::LEFT,a2],d0
    cmpi.w #HIDDEN_ITEM_LEFT,d0
    blt HideIt
    Done:
    bsr.w LeaveDialog
    moveq #2 + 4,d0
    bra.w SetIText::EndCall
    HideIt:
    bsr PushDrawnBox

    ; Nothing is typed in it any more.
    cmp.w [DialogRecord::TEXT_ITEM,a4],d3
    bne NotTyped
    moveq #NO_TEXT_ITEM,d3
    bsr.w SelectText
    NotTyped:
    move.l a7,-[a7]
    Trap EraseRect
    addi.w #HIDDEN_ITEM_DISTANCE,[DialogItem::BOX + Rectangle::LEFT,a2]
    addi.w #HIDDEN_ITEM_DISTANCE,[DialogItem::BOX + Rectangle::RIGHT,a2]
    bsr UseAnyText
    beq DrawLater
    move.l [a2],-[a7]
    move.l [DialogItem::BOX,a2],-[a7]
    Trap MoveControl

    ;; Has the place drawn again later.
    ;; In: (a7) = the rectangle from <PushDrawnBox>
    DrawLater:
    move.l a7,-[a7]
    Trap InvalRect
    addq.w #2 * 4,a7
    End:
    bra Done
.endproc

;; Shows an item that <HideDItem> hid: the ShowDItem trap.
;; In: 4(a7) = the item's number, a word, 6(a7) = the dialog
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc ShowDItem
    bsr.w BeginDialogCall
    movea.l [HideCall::DIALOG,a6],a4
    bsr.w UseDialog
    move.w [HideCall::NUMBER,a6],d3
    subq.w #1,d3
    bsr.w GetDialogItem
    beq HideDItem::End
    move.w [DialogItem::BOX + Rectangle::LEFT,a2],d0
    cmpi.w #HIDDEN_ITEM_LEFT,d0
    blt HideDItem::End
    subi.w #HIDDEN_ITEM_DISTANCE,[DialogItem::BOX + Rectangle::LEFT,a2]
    subi.w #HIDDEN_ITEM_DISTANCE,[DialogItem::BOX + Rectangle::RIGHT,a2]
    bsr.w PushDrawnBox
    bsr UseAnyText
    beq Moved

    ; A control is moved while it is hidden, so that it isn't drawn twice.
    movea.l [a2],a0
    movea.l [a0],a1
    move.b [ControlRecord::VISIBLE,a1],-[a7]
    clr.b [ControlRecord::VISIBLE,a1]
    move.l a0,-[a7]
    move.l [DialogItem::BOX,a2],-[a7]
    Trap MoveControl
    movea.l [a2],a0
    movea.l [a0],a1
    move.b [a7]+,[ControlRecord::VISIBLE,a1]
    Moved:
    bra HideDItem::DrawLater
.endproc

;; Has text typed in the first item for it if there is none now, and tells if an item is a control.
;; In: a2 = the item, a4 = the dialog, a3 = the items' handle, a6 = <DialogCall>'s frame
;; Out: d1 = the item's type, a byte, zero = clear if it is a control
.proc UseAnyText
    tst.w [DialogRecord::TEXT_ITEM,a4]
    bpl TextKnown
    move.l a2,-[a7]
    bsr.w FindTextItem
    beq Restore
    moveq #0,d2
    bsr.w SelectText
    Restore:
    movea.l [a7]+,a2
    TextKnown:
    move.b [DialogItem::TYPE,a2],d1
    btst #CONTROL_ITEM_BIT,d1
    rts
.endproc

;; Finds which item of a dialog a point is in: the FindDItem trap. Of items that are over each other, the first counts.
;; In: 4(a7) = the point, in the window's coordinates, 8(a7) = the dialog
;; Out: a7 = without the parameters, (a7) = the item's number less 1, or -1 for none, a word that the caller has made
;;   room for
;; Keeps: d3-d7, a2-a6
.proc FindDItem
    bsr.w BeginDialogCall
    movea.l [DialogCall::PARAMETERS + 4,a6],a4
    bsr.w LockItems
    moveq #-1,d3
    move.w d3,[DialogCall::PARAMETERS + 8,a6]
    Next:
    bsr.w GetNextDialogItem
    beq Done
    subq.w #2,a7
    move.l [DialogCall::PARAMETERS,a6],-[a7]
    pea [DialogCall::BOX,a6]
    Trap PtInRect
    tst.b [a7]+
    beq Next
    move.w d3,[DialogCall::PARAMETERS + 8,a6]
    Done:
    .if SE_ROM
    movea.l a3,a0
    Trap HUnlock
    .else
    bclr #LOCKED_BIT,[a3]
    .endif
    bra.w SetIText::DropTwoLongs
.endproc

;; Does something for each of a dialog's items.
;; In: d4 = one of <ItemAction>, a word, a3 = the items' handle, a4 = the dialog, a6 = <DialogCall>'s frame
;; Keeps: d0-d7, a0-a7
.proc DoForItems
    movem.l d0-d7/a0-a4,-[a7]
    moveq #-1,d3
    Next:
    bsr.w GetNextDialogItem
    bne DoForItem
    movem.l [a7]+,d0-d7/a0-a4
    rts
.endproc

;; Gets an item's handle and type.
;; In: a2 = the item
;; Out: a0 = the handle, d0 = the type, a byte, and the flags for it
;; Keeps: d1-d7, a1-a7
.proc GetHandleAndType
    movea.l [a2],a0
    move.b [DialogItem::TYPE,a2],d0
    rts
.endproc

;; Does what D4 says for an item, and returns to <DoForItems::Next>.
DoForItem:
    bsr GetHandleAndType
    pea [DoForItems::Next,pc]
    cmpi.w #ItemAction::FREE,d4
    bgt.w UpdateItem
    beq.w FreeItem
    tst.w d4
    beq MakeItem
    bgt.w DrawItem

    ; To keep or let go: finds the resource that it is drawn from. The rotation puts <ItemType::PICTURE> in the carry
    ; flag and <ItemType::ICON> in the sign.
    btst #CONTROL_ITEM_BIT,d0
    bne ControlResource
    roxr.w #7,d0
    bmi IconResource
    bcs PictureResource
    rts

ControlResource:
    andi.w #CONTROL_KINDS,d0
    cmpi.w #RESOURCE_CONTROL,d0
    bne DefinitionResource

    ; A control's template, and then its definition procedure. The number for that isn't divided by 16, as it is where
    ; the control is made, and that of a check box is 1, which is for scroll bars.
    pea [TemplateKept,pc]
    move.l #CONTROL_TEMPLATE_RESOURCE,d1
    bra KeepOrLetGo

TemplateKept:
    movea.l [a2],a1
    move.w [CONTROL_TEMPLATE_DEFINITION,a1],d0

DefinitionResource:
    move.l #CONTROL_RESOURCE,d1
    bra KeepOrLetGo::WithNumber

IconResource:
    move.l #ICON_RESOURCE,d1
    bra KeepOrLetGo

PictureResource:
    move.l #PICTURE_RESOURCE,d1

;; Loads a resource and says if it can be purged.
;; In: d1 = the type, a2 = the item, whose data is the number, d4 = <ItemAction::KEEP> or <ItemAction::LET_GO>, a word
;; Out: a2 = the resource's handle
.proc KeepOrLetGo
    move.w [DialogItem::DATA,a2],d0

    ;; Does so for one by its number.
    ;; In: d0 = the number, a word
    WithNumber:
    subq.w #4,a7
    move.l d1,-[a7]
    move.w d0,-[a7]
    Trap GetResource
    movea.l [a7]+,a2
    cmpi.w #ItemAction::LET_GO,d4
    beq LetPurge
    .if SE_ROM
    movea.l a2,a0
    Trap HNoPurge
    .else
    bclr #PURGEABLE_BIT,[a2]
    .endif
    rts

    ;; Lets a resource be purged if its attributes say so.
    ;; In: a2 = its handle
    LetPurge:
    subq.w #2,a7
    move.l a2,-[a7]
    Trap GetResAttrs
    move.w [a7]+,d0
    btst #ENTRY_PURGEABLE_BIT,d0
    beq Done
    .if SE_ROM
    movea.l a2,a0
    Trap HPurge
    .else
    bset #PURGEABLE_BIT,[a2]
    .endif
    Done:
    rts
.endproc

;; Makes an item's control or text, or gets its icon or picture, unless it has a handle already.
;; In: a0 = its handle, d0 = its type, a byte, a2 = the item, a4 = the dialog, a6 = <DialogCall>'s frame with the item's
;;   rectangle
.proc MakeItem
    move.l a0,d1
    beq NoHandle
    rts
    NoHandle:
    btst #CONTROL_ITEM_BIT,d0
    bne Control

    ; The rotation puts <ItemType::INPUT> in the carry flag and <ItemType::TEXT> in the sign.
    roxr.w #5,d0
    bcs Text
    bmi Text

    ; Two more, and it is <ItemType::PICTURE> and <ItemType::ICON>.
    roxr.w #2,d0
    bmi Icon
    bcs Picture
    rts
    Text:
    lea [DialogItem::LENGTH,a2],a0
    moveq #0,d0
    move.b [a0]+,d0
    Trap PtrToHand
    move.l a0,-[a7]
    bra KeepHandle
    Icon:
    move.l #ICON_RESOURCE,d0
    bra GetIt
    Picture:
    move.l #PICTURE_RESOURCE,d0
    GetIt:
    subq.w #4,a7
    move.l d0,-[a7]
    move.w [DialogItem::DATA,a2],-[a7]
    Trap GetResource
    bra KeepHandle
    Control:
    andi.w #CONTROL_KINDS,d0
    cmpi.w #RESOURCE_CONTROL,d0
    bne Button

    ; One from a resource goes where the item's rectangle is.
    subq.w #4,a7
    move.w [DialogItem::DATA,a2],-[a7]
    move.l a4,-[a7]
    Trap GetNewControl
    move.l [a7],-[a7]
    move.l [DialogItem::BOX,a2],-[a7]
    Trap MoveControl
    bra ControlMade

    ; A button or a check box, from 0 to 1, whose title is the item's data.
    Button:
    subq.w #4,a7
    move.l a4,-[a7]
    pea [DialogCall::BOX,a6]
    pea [DialogItem::LENGTH,a2]
    st -[a7]
    clr.l -[a7]
    move.w #1,-[a7]
    move.w d0,-[a7]
    clr.l -[a7]
    Trap NewControl
    ControlMade:
    pea [DialogCall::BOX,a6]
    Trap ValidRect
    KeepHandle:
    move.l [a7]+,[a2]
    rts
.endproc

;; Draws an item if it touches a region.
;; In: a2 = the item, DialogCall::PARAMETERS = the region's handle, a4 = the dialog, d3 = the item's number less 1, a
;;   word, a6 = <DialogCall>'s frame with the item's rectangle
.proc UpdateItem
    move.l [DialogItem::BOX + Rectangle::BOTTOM,a2],-[a7]
    move.l [DialogItem::BOX,a2],-[a7]
    move.l a7,-[a7]
    move.l #-DEFAULT_FRAME_DISTANCE << 16 | -DEFAULT_FRAME_DISTANCE & $FFFF,-[a7]
    Trap InsetRect
    subq.w #2,a7
    pea [2,a7]
    move.l [DialogCall::PARAMETERS,a6],-[a7]
    Trap RectInRgn
    tst.b [a7]+
    addq.w #8,a7
    bne DrawItem::Draw
    rts
.endproc

;; Draws an item, unless it is a control or outside of the window. The routine of an item of the program's own is called
;; in any case.
;; In: a2 = the item, a4 = the dialog, d3 = the item's number less 1, a word, a6 = <DialogCall>'s frame with the item's
;;   rectangle
.proc DrawItem
    bsr.w GetHandleAndType
    andi.b #~(1 << ITEM_DISABLED_BIT) & $FF,d0
    beq Program
    bsr.w IsItemInWindow::WithFrame
    beq Done
    Draw:
    bsr.w GetHandleAndType
    btst #CONTROL_ITEM_BIT,d0
    bne Return

    ; As in <MakeItem>: the text's two kinds, and then pictures and icons.
    roxr.w #5,d0
    bcs Text
    bmi Text
    roxr.w #2,d0
    bmi Icon
    bcs Picture
    Program:
    move.l [a2],d0
    beq Done

    ; The program's routine gets the dialog and the item's number.
    move.l a4,-[a7]
    move.w d3,-[a7]
    addq.w #1,[a7]
    movea.l d0,a0
    jsr [a0]
    Done:
    rts
    Icon:
    pea [DialogCall::BOX,a6]
    move.l [a2],-[a7]
    move.l [a7],-[a7]
    Trap LoadResource
    Trap PlotIcon
    rts
    Picture:
    move.l [a2],-[a7]
    move.l [a7],-[a7]
    Trap LoadResource
    pea [DialogCall::BOX,a6]
    Trap DrawPicture
    Return:
    rts

    ; D6 isn't 0 for a text that isn't for typing.
    Text:
    smi d6
    cmp.w [DialogRecord::TEXT_ITEM,a4],d3
    bne FillIn
    pea [DialogCall::BOX,a6]
    move.l [a7],-[a7]
    Trap EraseRect
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TEUpdate
    DrawFrame:
    tst.b d6
    bne FrameDrawn

    ; An item for typing has a frame.
    lea [DialogCall::BOX,a6],a0
    moveq #1,d0
    moveq #1,d1
    moveq #INPUT_FRAME_DISTANCE,d2
    bsr.w DrawBoxFrame
    FrameDrawn:
    rts

    ; A copy of the text, in which each mark becomes its string.
    FillIn:
    movem.l d2-d6/a2-a4,-[a7]
    movea.l [a2],a0
    Trap HandToHand
    movea.l a0,a2
    moveq #0,d3

    ; From the same place, so marks in a string that was put in are looked at too.
    LookAgain:
    movea.l a2,a0
    Trap GetHandleSize
    movea.l [a0],a4
    adda.l d3,a4
    move.l d0,d5
    sub.l d3,d5
    bra CheckEnd
    NextCharacter:
    cmpi.b #TEXT_MARK,[a4]+
    beq IsMark
    NotMark:
    addq.w #1,d3
    CheckEnd:
    dbf d5,NextCharacter
    .if SE_ROM
    movea.l a2,a0
    Trap HLock
    .else
    bset #LOCKED_BIT,[a2]
    .endif
    move.l [a2],-[a7]
    movea.l a2,a0
    Trap GetHandleSize
    move.l d0,-[a7]
    pea [DialogCall::BOX,a6]
    clr.w -[a7]
    Trap TextBox
    movea.l a2,a0
    Trap DisposHandle
    movem.l [a7]+,d2-d6/a2-a4
    bra DrawFrame

    ; The digit after it says which of <DAStrings>.
    IsMark:
    lea [DABeeper].w,a3
    move.b #'0' - 1,d6
    NextDigit:
    addq.l #4,a3
    addq.w #1,d6
    cmpi.b #'4',d6
    beq NotMark
    cmp.b [a4],d6
    bne NextDigit
    moveq #0,d0
    move.l [a3],d4
    beq Replace
    movea.l d4,a0
    .if SE_ROM
    Trap HLock
    .else
    bset #LOCKED_BIT,[a0]
    .endif
    movea.l [a0],a0
    move.b [a0]+,d0
    Replace:
    subq.w #4,a7
    move.l a2,-[a7]
    move.l d3,-[a7]
    clr.l -[a7]
    move.l #2,-[a7]
    move.l a0,-[a7]
    move.l d0,-[a7]
    Trap Munger
    move.l [a7]+,d0
    tst.l d4
    beq LookAgain
    movea.l d4,a0
    Trap HUnlock
    bra LookAgain
.endproc

;; Frees an item's text. A control goes with the window.
;; In: a0 = the item's handle, d0 = its type, a byte, a2 = the item
.proc FreeItem
    ror.w #3,d0

    ; The rotations put <ItemType::CONTROL>, and then <ItemType::INPUT> in the carry flag, with <ItemType::TEXT> in the
    ; sign.
    bcs.w DrawItem::Return
    roxr.w #2,d0
    bcs Text
    bmi Text
    ForgetHandle:
    clr.l [a2]
    rts
    Text:
    Trap DisposHandle
    bra ForgetHandle

    ;; Would free a control. Nothing calls this.
    Control:
    move.l a0,-[a7]
    Trap DisposControl
    bra ForgetHandle
.endproc

;; Shows or hides the selection of a dialog that becomes active or no longer is.
;; In: a4 = the dialog in use, a6 = <DialogCall>'s frame with the event
;; Out: d3 = -1
.proc ActivateDialog
    movea.l [DialogCall::EVENT + EventRecord::MESSAGE,a6],a0
    tst.w [DialogRecord::TEXT_ITEM,a0]
    bmi HandleEvent::NoItem
    move.l [DialogRecord::TEXT,a0],-[a7]
    move.l a0,-[a7]
    Trap SetPort
    btst #0,[DialogCall::EVENT + EventRecord::BUTTON,a6]
    beq Deactivate
    Trap TEActivate
    bra Done
    Deactivate:
    Trap TEDeactivate
    Done:
    move.l a4,-[a7]
    Trap SetPort
    bra HandleEvent::NoItem
.endproc

;; Handles an event for a dialog.
;; In: a4 = the dialog in use, a3 = the items' handle, a6 = <DialogCall>'s frame with the event, a2 = the item that text
;;   is typed in, if there is one
;; Out: d3 = the number of the item that it is for, a word, or -1 for none or a disabled one
.proc HandleEvent
    move.w [DialogCall::EVENT,a6],d0
    subq.w #MOUSE_DOWN,d0
    beq.w Mouse
    subq.w #KEY_DOWN - MOUSE_DOWN,d0
    beq Key
    subq.w #KEY_HELD - KEY_DOWN,d0
    beq Key
    subq.w #WINDOW_UPDATE - KEY_HELD,d0
    beq Update
    subq.w #WINDOW_ACTIVATE - WINDOW_UPDATE,d0
    beq ActivateDialog
    tst.w [DialogRecord::TEXT_ITEM,a4]
    bmi NoItem
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TEIdle
    NoItem:
    moveq #-1,d3
    rts
    Update:
    move.l a4,-[a7]
    move.l [a7],-[a7]
    move.l [a7],-[a7]
    Trap BeginUpdate
    Trap DrawDialog
    Trap EndUpdate
    bra NoItem
    Key:
    move.b [DialogCall::EVENT + EventRecord::MESSAGE + 3,a6],d1
    cmpi.b #TAB_CHARACTER,d1
    beq Tab
    move.w [DialogRecord::TEXT_ITEM,a4],d3
    bmi NoItem
    move.w d1,-[a7]
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TEKey
    bra Chosen

    ; To the next item for typing that can be seen, going on from the first after the last.
    Tab:
    clr.w d5
    move.w [DialogRecord::TEXT_ITEM,a4],d3
    bsr.w GetDialogItem
    NextTextItem:
    bsr.w GetNextDialogItem
    beq AfterLast
    cmp.w [DialogRecord::TEXT_ITEM,a4],d3
    beq NoItem
    btst #INPUT_ITEM_BIT,[DialogItem::TYPE,a2]
    beq NextTextItem
    bsr.w IsItemInWindow
    beq NextTextItem
    move.l #SELECT_ALL,d2
    bsr.w SelectText
    Chosen:
    bra ChosenHere
    AfterLast:
    tst.w d5
    bmi NoItem
    moveq #-1,d5
    moveq #-1,d3
    tst.w [DialogRecord::TEXT_ITEM,a4]
    bpl NextTextItem
    NoItemHere:
    bra NoItem
    Mouse:
    move.l [DialogCall::EVENT + EventRecord::MOUSE,a6],[DialogCall::MOUSE,a6]
    pea [DialogCall::MOUSE,a6]
    Trap GlobalToLocal
    moveq #-1,d3
    NextItem:
    bsr.w GetNextDialogItem
    beq NoItemHere
    subq.w #2,a7
    move.l [DialogCall::MOUSE,a6],-[a7]
    pea [DialogCall::BOX,a6]
    Trap PtInRect
    tst.b [a7]+
    beq NextItem
    btst #CONTROL_ITEM_BIT,[DialogItem::TYPE,a2]
    beq NotControl

    ; A control counts if the button is let go in it too.
    subq.w #2,a7
    move.l [DialogCall::MOUSE,a6],-[a7]
    move.l a4,-[a7]
    pea [DialogCall::CONTROL,a6]
    Trap FindControl
    move.w [a7]+,d0
    beq NoItemHere
    subq.w #2,a7
    move.l [DialogCall::CONTROL,a6],-[a7]
    move.l [DialogCall::MOUSE,a6],-[a7]
    move.l [MinusOne].w,-[a7]
    Trap TrackControl
    tst.w [a7]+
    beq NoItemHere
    ChosenHere:
    bra GiveItem
    NotControl:
    btst #INPUT_ITEM_BIT,[DialogItem::TYPE,a2]
    beq GiveItem

    ; In an item for typing, text is typed from now on, and the click selects.
    cmp.w [DialogRecord::TEXT_ITEM,a4],d3
    beq IsTyped
    moveq #0,d2
    bsr SelectText
    IsTyped:
    tst.w [DialogRecord::TEXT_ITEM,a4]
    bmi GiveItem
    move.l [DialogCall::MOUSE,a6],-[a7]
    btst #SHIFT_KEY_BIT,[DialogCall::EVENT + EventRecord::MODIFIERS,a6]
    sne -[a7]
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TEClick
    GiveItem:
    btst #ITEM_DISABLED_BIT,[DialogItem::TYPE,a2]
    bne.w NoItemHere
    addq.w #1,d3
    rts
.endproc

;; Ends the typing in an item, and begins it in another.
;; In: d3 = the new item's number less 1, a word, or -1 for none, a2 = the item, d2 = the selection
;;   (<TextRecord::START>), a4 = the dialog, a6 = <DialogCall>'s frame with the item's rectangle
;; Keeps: d3-d7, a2-a7
.proc SelectText
    tst.w [DialogRecord::TEXT_ITEM,a4]
    bmi Begin

    ; First scrolls the old text back to its start.
    movea.l [DialogRecord::TEXT,a4],a0
    movea.l [a0],a0
    move.l [TextRecord::VIEW,a0],-[a7]
    move.l [a0],-[a7]
    pea [4,a7]
    Trap SubPt
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TEScroll
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TEDeactivate
    Begin:
    bsr SelectItemText::Always
    tst.w [DialogRecord::TEXT_ITEM,a4]
    bmi Done
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TEActivate
    Done:
    rts
.endproc

;; Makes an item the one that text is typed in, unless it is already.
;; In: d3 = its number less 1, a word, a2 = the item, d2 = the selection (<TextRecord::START>), or <KEEP_SELECTION>,
;;   a4 = the dialog, a6 = <DialogCall>'s frame with the item's rectangle
;; Keeps: d2-d7, a2-a7
.proc SelectItemText
    cmp.w [DialogRecord::TEXT_ITEM,a4],d3
    beq Done

    ;; Makes it that one even then.
    Always:
    move.l [a2],d0
    ble Done
    move.w d3,[DialogRecord::TEXT_ITEM,a4]
    bmi Done
    movea.l [DialogRecord::TEXT,a4],a0
    movea.l [a0],a1
    move.l d0,[TextRecord::TEXT,a1]
    moveq #KEEP_SELECTION,d0
    cmp.l d0,d2
    beq SelectionSet
    move.l d2,[TextRecord::START,a1]
    SelectionSet:
    lea [a1],a0
    move.l [DialogCall::BOX,a6],[a0]+
    move.l [DialogCall::BOX + Rectangle::BOTTOM,a6],[a0]+
    move.l [DialogCall::BOX,a6],[a0]+
    move.l [DialogCall::BOX + Rectangle::BOTTOM,a6],[a0]+

    ; No click yet that another could make a double one.
    st [TextRecord::CLICK_PLACE,a1]

    ; If the rectangle is at most 2 higher than a line, the lines are made twice as wide as it, so that a longer text
    ; can be typed than what can be seen.
    lea [a1],a0
    moveq #2,d0
    add.w [a0]+,d0
    add.w [TextRecord::LINE_HEIGHT,a1],d0
    move.w [a0]+,d1
    cmp.w [a0]+,d0
    blt LinesSet
    sub.w [a0],d1
    sub.w d1,[a0]
    LinesSet:
    st -[a7]
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TEAutoView
    move.l [DialogRecord::TEXT,a4],-[a7]
    Trap TECalText
    Done:
    rts
.endproc

;; Finds if an item's rectangle touches the window's.
;; In: a2 = the item, a4 = the dialog
;; Out: d0 = whether it does, a Boolean in the low byte, and the zero flag for it
;; Keeps: d3-d7, a2-a7
.proc IsItemInWindow
    moveq #0,d0
    bra WithDistance

    ;; Finds if it does with a frame around it.
    WithFrame:
    move.l #-DEFAULT_FRAME_DISTANCE << 16 | -DEFAULT_FRAME_DISTANCE & $FFFF,d0
    WithDistance:
    move.l [DialogItem::BOX + Rectangle::BOTTOM,a2],-[a7]
    move.l [DialogItem::BOX,a2],-[a7]
    move.l a7,-[a7]
    move.l d0,-[a7]
    Trap InsetRect
    clr.w -[a7]
    pea [2,a7]
    pea [DrawingPort::RECTANGLE,a4]
    pea [$000A,a7]
    Trap SectRect
    move.b [a7]+,d0
    addq.w #8,a7
    rts
.endproc

;; Draws a frame around a rectangle.
;; In: a0 = the rectangle, d0 = how thick the frame is, d1 = the height and width of the corners' ovals, d2 = how far
;;   outside the frame is, words
;; Keeps: d3-d7, a2-a7
.proc DrawBoxFrame
    ; The parameters of all four calls, those of the last one first.
    move.l a0,-[a7]
    move.w d2,-[a7]
    move.w d2,-[a7]
    move.l a0,-[a7]
    move.w d1,-[a7]
    move.w d1,-[a7]
    move.l a0,-[a7]
    neg.w d2
    move.w d2,-[a7]
    move.w d2,-[a7]
    move.w d0,-[a7]
    move.w d0,-[a7]
    Trap PenSize
    Trap InsetRect
    Trap FrameRoundRect
    Trap InsetRect
    rts
.endproc

;; Copies a string to a new block.
;; In: a0 = the string
;; Out: a0 = the copy's handle, d0 = changed
;; Keeps: d1-d7, a1-a7
.proc MakeString
    movem.l d0-d2/a1-a2,-[a7]
    move.l a0,-[a7]
    Trap NewString
    movea.l [a7]+,a0
    movem.l [a7]+,d1-d2/a1-a2
    rts
.endproc

;; Finds the item after another one.
;; In: d3 = the last one's number less 1, a word, or -1 for the first, d7 = where the last one is in the list, as this
;;   routine leaves it, a3 = the items' handle, a6 = <DialogCall>'s frame
;; Out: d3 = the new number, d7 = where the item is, and the rest as for <GetDialogItem>
.proc GetNextDialogItem
    addq.w #1,d3
    beq GetDialogItem
    move.l d2,-[a7]
    moveq #1,d0
    bra GetDialogItem::Find
.endproc

;; Finds an item.
;; In: d3 = its number less 1, a word, a3 = the items' handle, a6 = <DialogCall>'s frame
;; Out: a2 = the item, or 0 if there is none, zero = set if there is none, d7 = where it is, for <GetNextDialogItem>,
;;   DialogCall::BOX = its rectangle
;; Keeps: d2-d6, a3-a7
.proc GetDialogItem
    move.l d2,-[a7]
    moveq #0,d7
    move.w d3,d0
    blt None
    Find:
    moveq #0,d2
    move.l a3,d1
    beq None
    movea.l [a3],a2
    move.w [a2]+,d1
    cmp.w d3,d1
    bge CheckSkip
    None:
    suba.l a2,a2
    bra Done
    Skip:
    move.b [DialogItem::LENGTH,a2,d7.w],d2
    add.w d2,d7
    addi.w #DIALOG_ITEM_BYTES,d7
    andi.w #~1 & $FFFF,d7
    CheckSkip:
    dbf d0,Skip
    adda.w d7,a2
    bsr CopyBox
    Done:
    move.l [a7]+,d2
    move.l a2,d0
    rts
.endproc

;; Copies an item's rectangle to the frame.
;; In: a2 = the item, a6 = <DialogCall>'s frame
;; Out: DialogCall::BOX = the rectangle
;; Keeps: d0-d7, a2-a7
.proc CopyBox
    lea [DialogItem::BOX,a2],a0
    lea [DialogCall::BOX,a6],a1
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    rts
.endproc
