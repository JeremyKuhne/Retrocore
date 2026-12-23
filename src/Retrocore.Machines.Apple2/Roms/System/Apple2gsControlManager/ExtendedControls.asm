; retrocore: style=strict
;; The calls for extended controls: those that <NewControl2> makes from templates.

;; NewControl2: makes controls from one template, or from a list of them. The caller's result is the handle of the
;; control for a single template, and otherwise 0.
;;
;; The kinds of references are, from 0 on: a pointer, a handle or a resource with one template, a pointer to a list of
;; pointers, of handles or of resources, a handle of a list of each of those, and a resource with a list of resources.
;; Out: A = the error or 0, carry = set for an error
.proc NewControl2
    ;; The low word of the handle of a resource with a template.
    HandleLow = $01

    ;; Its high word.
    HandleHigh = $03

    ;; The reference to the next template, and then the pointer to it.
    TemplatePointer = $25

    ;; The reference to the template or the list, and then the pointer to it.
    Templates = $4E

    ;; The kind of the reference.
    Kind = $52

    ;; The pointer to the window.
    Owner = $54

    ;; The control's handle.
    Result = $58

    jsr BeginCall
    ldx Owner + 2
    lda Owner
    jsr SetWindowRecord
    lda #0
    ldy #GLOBALS_TEMPLATES

    ;; Clears what the tool set's block has for the call.
    ClearWord:
    sta [GlobalPointer],y
    iny
    iny
    cpy #GLOBALS_ERROR + 2
    bcc ClearWord
    stz Result
    stz Result + 2
    lda Kind
    asl a
    tax
    jmp (TemplateKinds,x)

    ;; The reference is a resource: loads it.
    FromResource:
    ldy #GLOBALS_TEMPLATES
    lda Templates
    sta [GlobalPointer],y
    iny
    iny
    lda Templates + 2
    sta [GlobalPointer],y
    pha
    pha
    lda Kind
    cmp #TEMPLATE_RESOURCE_LIST
    beq IsList
    pea RESOURCE_CONTROL_TEMPLATE
    bra Load

    ;; It is a list.
    IsList:
    pea RESOURCE_CONTROL_LIST

    ;; The type of the resource is on the stack.
    Load:
    pei (Templates + 2)
    pei (Templates)
    jsr LoadResourceHandle
    pla
    sta Templates
    pla
    sta Templates + 2

    ;; The reference is a handle: locks its block.
    FromHandle:
    ldy #GLOBALS_TEMPLATES_HANDLE
    lda Templates
    sta [GlobalPointer],y
    iny
    iny
    lda Templates + 2
    sta [GlobalPointer],y
    ldy #HANDLE_ATTRIBUTES
    lda [Templates],y
    ora #ATTRIBUTE_LOCKED
    sta [Templates],y
    dey
    dey
    lda [Templates],y
    tax
    lda [Templates]
    sta Templates
    stx Templates + 2

    ;; The pointer to the template or the list is there.
    FromPointer:
    ldy #0
    lda Kind
    asl a
    tax
    jmp (TemplateLists,x)

    ;; A list of pointers: makes the next control.
    NextPointer:
    jsr NextTemplate
    bcc MakeOne
    brl EndList

    ;; There is one.
    MakeOne:
    phy
    jsr MakeFromTemplate
    ldy #GLOBALS_ERROR
    lda [GlobalPointer],y
    ply
    cmp #0
    beq NextPointer
    bra EndList

    ;; A list of handles: makes the next control, with the template's block locked.
    NextHandle:
    jsr NextTemplate
    bcs EndList
    phy
    pei (TemplatePointer + 2)
    pei (TemplatePointer)
    jsr LockTemplate
    jsr MakeFromTemplate
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    ldy #GLOBALS_ERROR
    lda [GlobalPointer],y
    ply
    cmp #0
    bne EndList
    bra NextHandle

    ;; A list of resources: does so, and releases the resource after that.
    NextResource:
    jsr NextTemplate
    bcs EndList
    phy
    pea RESOURCE_CONTROL_TEMPLATE
    pei (TemplatePointer + 2)
    pei (TemplatePointer)
    pha
    pha
    pea RESOURCE_CONTROL_TEMPLATE
    pei (TemplatePointer + 2)
    pei (TemplatePointer)
    jsr LoadResourceHandle
    lda HandleLow,s
    sta TemplatePointer
    lda HandleHigh,s
    sta TemplatePointer + 2
    jsr LockTemplate
    jsr MakeFromTemplate
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    jsr ReleaseResource
    ldy #GLOBALS_ERROR
    lda [GlobalPointer],y
    ply
    cmp #0
    bne EndList
    bra NextResource

    ;; One template.
    Single:
    lda Templates
    sta TemplatePointer
    lda Templates + 2
    sta TemplatePointer + 2
    jsr MakeFromTemplate
    lda ControlHandle
    sta Result
    lda ControlHandle + 2
    sta Result + 2

    ;; Unlocks the block of the list, and releases its resource.
    EndList:
    ldy #GLOBALS_TEMPLATES_HANDLE + 1
    lda [GlobalPointer],y
    beq End
    ldy #GLOBALS_TEMPLATES_HANDLE + 2
    lda [GlobalPointer],y
    pha
    dey
    dey
    lda [GlobalPointer],y
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    ldy #GLOBALS_TEMPLATES
    lda [GlobalPointer],y
    bne IsResource
    iny
    iny
    lda [GlobalPointer],y
    beq End

    ;; It is a resource.
    IsResource:
    lda Kind
    cmp #TEMPLATE_RESOURCE_LIST
    beq ReleaseList
    pea RESOURCE_CONTROL_TEMPLATE
    bra Release

    ;; It is a list.
    ReleaseList:
    pea RESOURCE_CONTROL_LIST

    ;; The type of the resource is on the stack.
    Release:
    ldy #GLOBALS_TEMPLATES + 2
    lda [GlobalPointer],y
    pha
    dey
    dey
    lda [GlobalPointer],y
    pha
    jsr ReleaseResource

    ;; Ends the call with the last error.
    End:
    ldy #GLOBALS_ERROR
    lda [GlobalPointer],y
    tay
    brl EndWithFiveWords
.endproc

;; Where <NewControl2> goes on, by the kind of the reference.
TemplateKinds:
    .word NewControl2::FromPointer
    .word NewControl2::FromHandle
    .word NewControl2::FromResource
    .word NewControl2::FromPointer
    .word NewControl2::FromPointer
    .word NewControl2::FromPointer
    .word NewControl2::FromHandle
    .word NewControl2::FromHandle
    .word NewControl2::FromHandle
    .word NewControl2::FromResource

;; Where it goes once the pointer is there.
TemplateLists:
    .word NewControl2::Single
    .word NewControl2::Single
    .word NewControl2::Single
    .word NewControl2::NextPointer
    .word NewControl2::NextHandle
    .word NewControl2::NextResource
    .word NewControl2::NextPointer
    .word NewControl2::NextHandle
    .word NewControl2::NextResource
    .word NewControl2::NextResource

;; Takes the next reference of the list. A 0 ends it.
;; In: Y = its place in the list
;; Out: carry = set at the end of the list, Y = the place of the one after it
.proc NextTemplate
    lda [NewControl2::Templates],y
    sta NewControl2::TemplatePointer
    iny
    iny
    lda [NewControl2::Templates],y
    sta NewControl2::TemplatePointer + 2
    iny
    iny
    ora NewControl2::TemplatePointer
    beq AtEnd
    clc
    rts

    ;; The list ends here.
    AtEnd:
    sec
    rts
.endproc

;; Locks the block of a template, and loads the pointer to it.
.proc LockTemplate
    ldy #HANDLE_ATTRIBUTES
    lda [NewControl2::TemplatePointer],y
    ora #ATTRIBUTE_LOCKED
    sta [NewControl2::TemplatePointer],y
    dey
    dey
    lda [NewControl2::TemplatePointer],y
    tax
    lda [NewControl2::TemplatePointer]
    sta NewControl2::TemplatePointer
    stx NewControl2::TemplatePointer + 2
    rts
.endproc

;; Makes a control from its template, puts it first in its window's list, and has its definition procedure initialize
;; it. The error goes to the tool set's block.
.proc MakeFromTemplate
    ;; The pointer to the template.
    TemplatePointer = $25

    ;; The pointer to the window.
    Owner = $54

    ldy #TEMPLATE_COUNT
    lda [TemplatePointer],y
    cmp #TEMPLATE_LEAST
    bcs IsLongEnough
    lda #ERROR_TOO_FEW_PARAMETERS
    ldy #GLOBALS_ERROR
    sta [GlobalPointer],y
    rts

    ;; Asks for the size of the control's record. The carry says that the definition procedure is a number.
    IsLongEnough:
    lda TemplatePointer
    sta Argument
    lda TemplatePointer + 2
    sta Argument + 2
    clc
    ldy #TEMPLATE_MORE_FLAGS
    lda [TemplatePointer],y
    and #$1000
    beq HasKind
    sec

    ;; The carry is right.
    HasKind:
    ldy #TEMPLATE_PROCEDURE + 2
    lda [TemplatePointer],y
    tax
    dey
    dey
    lda [TemplatePointer],y
    txy
    ldx #MESSAGE_RECORD_SIZE
    bcc AskAddress
    jsr CallNumber
    bra HasSize

    ;; The procedure has an address.
    AskAddress:
    jsr CallPointer

    ;; An extended control's record has 64 bytes or more.
    HasSize:
    cmp #RECORD_LEAST
    bcs MakeRecord
    lda #RECORD_LEAST

    ;; A has the size.
    MakeRecord:
    pha
    pha
    pha
    phx
    pha
    ldy #GLOBALS_USER
    lda [GlobalPointer],y
    pha
    pea 0
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    ldy #GLOBALS_ERROR
    sta [GlobalPointer],y
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    bcc ClearRecord
    brl Failed

    ;; Clears the record, from its end on. With an odd size, a single byte is first.
    ClearRecord:
    jsr LoadControl
    pla
    tay
    lsr a
    lda #0
    bcc ClearWord
    sep #%00100000
    .a8
    dey
    sta [ControlPointer],y
    rep #%00100000

    ;; The next word.
    ClearWord:
    .a16
    dey
    dey
    sta [ControlPointer],y
    bne ClearWord

    ; The window's first control is the next one now.
    ldy #WINDOW_RECORD_CONTROLS
    lda [WindowRecord],y
    sta [ControlPointer]
    lda ControlHandle
    sta [WindowRecord],y
    iny
    iny
    lda [WindowRecord],y
    tax
    lda ControlHandle + 2
    sta [WindowRecord],y
    ldy #CONTROL_NEXT + 2
    txa
    sta [ControlPointer],y
    iny
    iny
    lda Owner
    sta [ControlPointer],y
    iny
    iny
    lda Owner + 2
    sta [ControlPointer],y
    ldy #TEMPLATE_ID + 2
    lda [TemplatePointer],y
    tax
    dey
    dey
    lda [TemplatePointer],y
    ldy #CONTROL_ID
    sta [ControlPointer],y
    iny
    iny
    txa
    sta [ControlPointer],y
    ldy #TEMPLATE_RECTANGLE
    ldx #CONTROL_RECTANGLE

    ;; Copies the rectangle.
    CopyWord:
    lda [TemplatePointer],y
    iny
    iny
    phy
    txy
    sta [ControlPointer],y
    ply
    inx
    inx
    cpy #TEMPLATE_RECTANGLE + RECTANGLE_BYTES
    bcc CopyWord
    ldy #TEMPLATE_FLAGS
    lda [TemplatePointer],y
    ldy #CONTROL_FLAGS
    sta [ControlPointer],y
    ldy #TEMPLATE_MORE_FLAGS
    lda [TemplatePointer],y
    ldy #CONTROL_MORE_FLAGS
    sta [ControlPointer],y
    ldy #TEMPLATE_REFERENCE + 2
    lda [TemplatePointer],y
    tax
    dey
    dey
    lda [TemplatePointer],y
    ldy #CONTROL_REFERENCE
    sta [ControlPointer],y
    iny
    iny
    txa
    sta [ControlPointer],y
    ldy #TEMPLATE_PROCEDURE + 2
    lda [TemplatePointer],y
    tax
    dey
    dey
    lda [TemplatePointer],y
    ldy #CONTROL_PROCEDURE
    sta [ControlPointer],y
    iny
    iny
    txa
    ora #$8000
    sta [ControlPointer],y
    lda TemplatePointer
    ldy TemplatePointer + 2
    ldx #MESSAGE_INITIALIZE
    jsr SendArgument
    rts

    ;; There was no room: drops the size.
    Failed:
    pla
    rts
.endproc

;; FindTargetCtl: puts the handle of the control of the first window that gets the keys in the caller's result, or 0.
;; Out: A = the error or 0, carry = set for an error
.proc FindTargetCtl
    ;; The control's handle.
    Result = $4E

    jsr BeginCall
    stz Result
    stz Result + 2
    jsr FindFrontTarget
    bcs End
    lda ControlHandle
    sta Result
    lda ControlHandle + 2
    sta Result + 2

    ;; Ends the call.
    End:
    brl EndPlainly
.endproc

;; MakeNextCtlTarget: has the next control that can get the keys do so. The caller's result is its handle, or 0.
;; Out: A = the error or 0, carry = set for an error
.proc MakeNextCtlTarget
    ;; Not 0 once the search has started again at the first control.
    HasWrapped = $2D

    ;; The control's handle.
    Result = $4E

    jsr BeginCall
    stz HasWrapped
    stz Result
    stz Result + 2
    jsr FindFrontTarget
    bcc HasTarget
    pea 0
    pea 0
    bra AtEnd

    ;; This control had the keys until now.
    HasTarget:
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #$FFFF - CONTROL_IS_TARGET
    sta [ControlPointer],y

    ;; Goes on with the next one.
    NextControl:
    jsr LoadNextExtended
    bcs AtEnd

    ;; Can this one get the keys, and is it visible?
    CheckControl:
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #$4000
    beq NextControl
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    bit #$0080
    bne NextControl
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    ora #$8000
    sta [ControlPointer],y
    lda ControlHandle
    sta Result
    lda ControlHandle + 2
    sta Result + 2
    jsr ChangeTarget
    ldy #0

    ;; Drops the old one, and ends the call.
    End:
    pla
    pla
    brl EndPlainly

    ;; There is no next one: starts with the first, once.
    AtEnd:
    lda HasWrapped
    bne NoneFound
    dec HasWrapped
    jsr LoadFirstExtended
    bcc CheckControl
    bra End

    ;; No control can get the keys.
    NoneFound:
    ldy #ERROR_NO_NEXT_TARGET
    bra End
.endproc

;; Tells a control that it gets the keys now, and the one before that it doesn't any more.
;;
;; The caller pushes the handle of the one before, or 0, and takes it away itself. The handle of the new one is in
;; <ControlHandle>.
.proc ChangeTarget
    ;; The low word of the handle of the one before.
    OldLow = $03

    ;; Its high word.
    OldHigh = $05

    lda ControlHandle
    cmp OldLow,s
    bne IsOther
    lda ControlHandle + 2
    cmp OldHigh,s
    beq Exit

    ;; It is another control.
    IsOther:
    lda OldHigh,s
    tax
    lda OldLow,s
    bne TellOld
    cpx #0
    beq TellNew

    ;; There was one.
    TellOld:
    jsr TellTarget

    ;; Tells the new one.
    TellNew:
    ldx ControlHandle + 2
    lda ControlHandle
    jsr TellTarget

    ;; Returns.
    Exit:
    rts
.endproc

;; Sends a control <MESSAGE_CHANGE_TARGET>, with <ControlHandle> as it was after that.
;; In: A = the low word of its handle, X = its high word
.proc TellTarget
    pei (ControlHandle + 2)
    pei (ControlHandle)
    stx ControlHandle + 2
    sta ControlHandle
    lda #0
    tay
    ldx #MESSAGE_CHANGE_TARGET
    jsr SendArgument
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    rts
.endproc

;; MakeThisCtlTarget: has a control get the keys.
;; Out: A = the error or 0, carry = set for an error
.proc MakeThisCtlTarget
    jsr BeginCall
    lda Subject
    sta ControlHandle
    lda Subject + 2
    sta ControlHandle + 2
    jsr LoadControl
    ldy #CONTROL_OWNER + 2
    lda [ControlPointer],y
    tax
    dey
    dey
    lda [ControlPointer],y
    jsr LoadGivenWindow
    jsr FindTarget
    bcc HasTarget
    pea 0
    pea 0
    bra CheckControl

    ;; Another control of the window had them until now.
    HasTarget:
    pei (ControlHandle + 2)
    pei (ControlHandle)
    jsr LoadControl
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #$FFFF - CONTROL_IS_TARGET
    sta [ControlPointer],y

    ;; Is the control visible, and one that can get them? The one before has lost them even if it isn't.
    CheckControl:
    lda Subject
    sta ControlHandle
    lda Subject + 2
    sta ControlHandle + 2
    jsr LoadControl
    jsr TestExtended
    bcs NotExtended
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    bit #$0080
    bne Refused
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #$4000
    beq Refused
    lda [ControlPointer],y
    ora #$8000
    sta [ControlPointer],y
    jsr ChangeTarget
    ldy #0

    ;; Drops the handle of the one before, and ends the call.
    End:
    pla
    pla
    brl EndWithLong

    ;; It isn't an extended control.
    NotExtended:
    ldy #ERROR_NOT_EXTENDED
    bra End

    ;; It can't get the keys.
    Refused:
    ldy #ERROR_CANNOT_BE_TARGET
    bra End
.endproc

;; SendEventToCtl: offers an event to the control that gets the keys, or to all controls of the window that want
;; events. The one that takes it goes in the task record, and what its definition procedure gives in the caller's
;; result.
;; Out: A = the error or 0, carry = set for an error
.proc SendEventToCtl
    ;; The pointer to the task record.
    Event = $4E

    ;; The pointer to the window, or 0 for the first one.
    Window = $52

    ;; Not 0 for only the control that gets the keys.
    TargetOnly = $56

    ;; What the definition procedure gives.
    Result = $58

    jsr BeginCall
    stz Result
    lda Window
    ldx Window + 2
    jsr LoadGivenWindow
    bcs End
    lda TargetOnly
    bne OfferTarget
    jsr LoadFirstExtended
    bcs End

    ;; Does this one want events?
    CheckControl:
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #$4000
    bne NextControl
    lda [ControlPointer],y
    and #$2000
    beq NextControl
    jsr OfferEvent
    lda Result
    bne Taken

    ;; Goes on with the next one.
    NextControl:
    jsr LoadNextExtended
    bcc CheckControl

    ;; Offers it to the control that gets the keys. If there is none, that isn't an error.
    OfferTarget:
    jsr FindTarget
    bcs NoError
    jsr OfferEvent
    lda Result
    beq NoError

    ;; The control took it.
    Taken:
    ldy #TASK_CONTROL
    lda ControlHandle
    sta [Event],y
    iny
    iny
    lda ControlHandle + 2
    sta [Event],y
    lda Result
    ldy #TASK_RESULT
    sta [Event],y
    ldy #CONTROL_ID
    lda [ControlPointer],y
    ldy #TASK_CONTROL_ID
    sta [Event],y
    ldy #CONTROL_ID + 2
    lda [ControlPointer],y
    ldy #TASK_CONTROL_ID + 2
    sta [Event],y

    ;; There is no error.
    NoError:
    ldy #0

    ;; Ends the call.
    End:
    brl EndWithFiveWords
.endproc

;; Offers the event to a control.
;; Out: A = not 0 if it takes it
.proc OfferEvent
    lda SendEventToCtl::Event
    ldy SendEventToCtl::Event + 2
    ldx #MESSAGE_HANDLE_EVENT
    jsr SendArgument
    sta SendEventToCtl::Result
    rts
.endproc

;; GetCtlHandleFromID: finds the control with a number.
;; Out: A = the error or 0, carry = set for an error
.proc GetCtlHandleFromID
    ;; The number.
    Number = $4E

    ;; The pointer to the window, or 0 for the first one.
    Window = $52

    ;; The control's handle.
    Result = $56

    jsr BeginCall
    stz Result
    stz Result + 2
    lda Window
    ldx Window + 2
    jsr LoadGivenWindow
    bcs End
    jsr LoadFirstExtended
    bcs End

    ;; Is it this one's?
    CheckControl:
    ldy #CONTROL_ID
    lda [ControlPointer],y
    cmp Number
    bne NextControl
    iny
    iny
    lda [ControlPointer],y
    cmp Number + 2
    bne NextControl
    lda ControlHandle
    sta Result
    lda ControlHandle + 2
    sta Result + 2
    ldy #0

    ;; Ends the call.
    End:
    brl EndWithTwoLongs

    ;; Goes on with the next one.
    NextControl:
    jsr LoadNextExtended
    bcc CheckControl
    ldy #ERROR_NO_SUCH_ID
    bra End
.endproc

;; SetCtlID: stores a control's number.
;;
;; <SetCtlRefCon::StoreLong> stores it.
;; Out: A = the error or 0, carry = set for an error
.proc SetCtlID
    jsr BeginCall
    jsr LoadSubject
    ldy #ERROR_NO_CONTROL
    bcs End
    jsr TestExtended
    bcs End
    ldy #CONTROL_ID
    brl SetCtlRefCon::StoreLong
    ldy #0

    ;; Ends the call.
    End:
    brl EndWithTwoLongs
.endproc

;; GetCtlID: puts a control's number in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc GetCtlID
    jsr BeginCall
    jsr LoadSubject
    ldy #ERROR_NO_CONTROL
    bcs GetCtlMoreFlags::End
    jsr TestExtended
    bcs GetCtlMoreFlags::End
    ldy #CONTROL_ID
    brl GetCtlRefCon::LoadLong
.endproc

;; GetCtlMoreFlags: puts the flags that only extended controls have in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc GetCtlMoreFlags
    ;; The flags.
    Result = $52

    jsr BeginCall
    jsr LoadSubject
    ldy #ERROR_NO_CONTROL
    bcs End
    jsr TestExtended
    bcs End
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    sta Result
    ldy #0

    ;; Ends the call.
    End:
    brl EndWithLong
.endproc

;; SetCtlMoreFlags: stores the flags that only extended controls have.
;; Out: A = the error or 0, carry = set for an error
.proc SetCtlMoreFlags
    ;; The flags.
    NewFlags = $52

    jsr BeginCall
    jsr LoadSubject
    ldy #ERROR_NO_CONTROL
    bcs End
    jsr TestExtended
    bcs End
    ldy #CONTROL_MORE_FLAGS
    lda NewFlags
    sta [ControlPointer],y
    ldy #0

    ;; Ends the call.
    End:
    brl EndWithThreeWords
.endproc

;; NotifyCtls: sends a message to all extended controls of a window that have one of some flags. An error isn't given.
;; Out: A = 0, carry = clear
.proc NotifyCtls
    ;; The pointer to the window, or 0 for the first one.
    Window = $4E

    ;; The long word for the message.
    MessageArgument = $52

    ;; The message.
    Message = $56

    ;; The flags, as <GetCtlMoreFlags> gives them.
    FlagMask = $58

    jsr BeginCall
    lda Window
    ldx Window + 2
    jsr LoadGivenWindow
    bcs End
    jsr LoadFirstExtended
    bcs End
    jsr LoadVisibleBox
    jsr KeepDrawingState
    jsr PrepareDrawing

    ;; Has this one such a flag?
    CheckControl:
    jsr LoadMoreFlags
    and FlagMask
    beq NextControl
    lda MessageArgument
    ldy MessageArgument + 2
    ldx Message
    jsr SendArgument

    ;; Goes on with the next one.
    NextControl:
    jsr LoadNextExtended
    bcc CheckControl
    jsr RestoreDrawingState

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithThreeLongs
.endproc

;; Is the control an extended one?
;; Out: carry = clear if it is, Y = 0 or the error
.proc TestExtended
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl Refuse
    ldy #0

    ;; Has the carry be right for Y.
    End:
    cpy #1
    rts

    ;; It isn't.
    Refuse:
    ldy #ERROR_NOT_EXTENDED
    bra End
.endproc

;; Loads the window's first extended control.
;; Out: carry = set without one, Y = 0 or the error
.proc LoadFirstExtended
    jsr LoadFirstControl
    beq LoadNextExtended::NoControls
    jsr TestExtended
    bcc LoadNextExtended::Found
.endproc

;; Loads the next one.
;; Out: carry = set without one, Y = 0 or the error
.proc LoadNextExtended
    jsr LoadNextControl
    beq NoneLeft
    jsr TestExtended
    bcs LoadNextExtended

    ;; There is one.
    Found:
    ldy #0
    rts

    ;; There is none.
    NoneLeft:
    ldy #ERROR_NO_EXTENDED
    sec
    rts

    ;; The window has no controls.
    NoControls:
    ldy #ERROR_NO_CONTROL
    sec
    rts
.endproc

;; Loads the pointer to the record of a window, or of the first one.
;; In: A = the low word of the pointer to the window or 0, X = its high word
;; Out: carry = set if there is no window, Y = the error then
.proc LoadGivenWindow
    txy
    bne LoadFrontWindow::HasWindow
    tay
    bne LoadFrontWindow::HasWindow
.endproc

;; Loads the pointer to the record of the first window.
;; Out: carry = set if there is no window, Y = the error then
.proc LoadFrontWindow
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    pla
    plx
    bne HasWindow
    tay
    beq NoWindow

    ;; The pointer is in A and X.
    HasWindow:
    jsr SetWindowRecord
    clc
    rts

    ;; There is no window.
    NoWindow:
    ldy #ERROR_NO_FRONT_WINDOW
    sec
    rts
.endproc

;; Loads the control of the first window that gets the keys.
;; Out: carry = set without one, Y = 0 or the error
.proc FindFrontTarget
    jsr LoadFrontWindow
    bcs FindTarget::End
.endproc

;; Loads the control of the window that gets the keys.
;; Out: carry = set without one, Y = 0 or the error
.proc FindTarget
    jsr LoadFirstExtended
    bcs End

    ;; Is it this one?
    CheckControl:
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #$8000
    beq NextControl
    ldy #0

    ;; Has the carry be right for Y.
    End:
    cpy #1
    rts

    ;; Goes on with the next one.
    NextControl:
    jsr LoadNextExtended
    bcc CheckControl
    ldy #ERROR_NO_TARGET
    bra End
.endproc
