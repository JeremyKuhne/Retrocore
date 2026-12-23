; retrocore: style=strict
;; How a message gets to a control's definition procedure, and the resources that controls use.

;; Sends a message with a long word.
;; In: X = the message, A = the low word, Y = the high word
.proc SendArgument
    sta Argument
    sty Argument + 2
.endproc

;; Sends a message to the control's definition procedure, through <ToolPatchVector>. The long word for it is in
;; <Argument>.
;; In: X = the message
;; Out: A = the low word of the result, X = its high word
.proc SendMessage
    phx
    ldx #0
    jml ToolPatchVector

    ;; The vector comes here.
    Start:
    jsr LoadControl
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl NotExtended

    ; For an extended control, the carry says that the procedure is a number.
    clc
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #CONTROL_PROCEDURE_NUMBER
    beq LoadProcedure
    sec

    ;; Loads the address or the number.
    LoadProcedure:
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    tax
    dey
    dey
    lda [ControlPointer],y
    txy
    plx
    bcs CallNumber
    bra CallPointer

    ;; One of the ROM's has 0 in the low three bytes of the address.
    NotExtended:
    plx
    ldy #CONTROL_PROCEDURE
    lda [ControlPointer],y
    bne CallProcedure
    iny
    lda [ControlPointer],y
    bne CallProcedure
    iny
    lda [ControlPointer],y
.endproc

;; Goes to one of the five old definition procedures of the ROM.
;; In: X = the message, A = the high word of the number: 2 for each kind, in the high byte
.proc GoToRomDefinition
    phx
    and #$7FFF
    xba
    tax
    pla
    jmp (RomDefinitions,x)
.endproc

;; The old definition procedures, which <SendMessage> goes to with the message in A.
RomDefinitions:
    .word ButtonDefinition
    .word CheckBoxDefinition
    .word RadioDefinition
    .word ScrollBarDefinition
    .word SizeBoxDefinition

;; Calls the definition procedure at the address in the control's record.
;; In: X = the message
.proc CallProcedure
    phx
    ldy #21
    lda [ControlPointer],y
    tax
    dey
    lda [ControlPointer],y
    ply
.endproc

;; Calls a definition procedure with the message, <Argument> and the control's handle, and loads the handle again
;; after that.
;; In: A = the two low bytes of the address, X = the two high ones, Y = the message
;; Out: A = the low word of the result, X = its high word
.proc CallDefinition
    pei (ControlHandle + 2)
    pei (ControlHandle)
    pha
    pha
    phy
    pei (Argument + 2)
    pei (Argument)
    pei (ControlHandle + 2)
    pei (ControlHandle)
    jsl FIRMWARE_BANK + CallAddress
    pla
    plx
    ply
    sty ControlHandle
    ply
    sty ControlHandle + 2
    rts
.endproc

;; Calls a definition procedure by its address.
;; In: A = the low word of the address, Y = its high word, X = the message
.proc CallPointer
    ;; Bits 8 to 23 of the address, for <CallAddress>.
    HighBytes = $02

    phx
    phy
    pha
    lda HighBytes,s
    tax
    pla
    ply
    ply
    bra CallDefinition
.endproc

;; Calls a definition procedure by its number: one of the ROM's, or a resource.
;; In: A = the low word of the number, Y = its high word, X = the message
.proc CallNumber
    ;; The low word of the number.
    NumberLow = $01

    ;; The bytes in its middle.
    NumberMiddle = $02

    ;; The kind, in the low byte.
    NumberKind = $04

    phx
    phy
    pha
    lda NumberLow,s
    bne CallResource
    lda NumberMiddle,s
    bne CallResource
    lda NumberKind,s
    and #ROM_KINDS

    ; The kind 14 passes this, a bug of Apple's: it goes to the address in the two bytes after the table.
    cmp #ROM_KINDS_END
    bcs CallResource
    asl a
    tax
    jmp (RomKinds,x)
.endproc

;; Where <CallNumber> goes on, by the kind: the old ones have an even number, and those for extended controls only an
;; odd one. The kinds 10 to 12 aren't the ROM's.
RomKinds:
    .word CallOldKind
    .word CallStaticText
    .word CallOldKind
    .word CallLineEdit
    .word CallOldKind
    .word CallTextEdit
    .word CallOldKind
    .word CallPopUp
    .word CallOldKind
    .word CallList
    .word CallResource
    .word CallResource
    .word CallResource
    .word CallPicture

;; Calls a definition procedure that is a resource, and releases it after that.
.proc CallResource
    ;; The two high bytes of the pointer to the code.
    ProcedureHigh = $02

    ;; The low word of the result.
    ResultLow = $07

    ;; Its high word.
    ResultHigh = $09

    plx
    pla
    and #$7FFF
    ply
    pha
    pha
    pea RESOURCE_CONTROL_PROCEDURE
    pha
    phx
    phy
    pha
    pha
    pea RESOURCE_CONTROL_PROCEDURE
    pha
    phx
    jsr LoadResourcePointer
    lda ProcedureHigh,s
    tax
    pla
    ply
    ply
    jsr CallDefinition
    sta ResultLow,s
    txa
    sta ResultHigh,s
    jsr ReleaseResource
    pla
    plx
    rts
.endproc

;; Goes to one of the old definition procedures.
.proc CallOldKind
    pla
    pla
    plx
    brl GoToRomDefinition
.endproc

;; Calls <StaticTextDefinition>.
.proc CallStaticText
    ldx #(FIRMWARE_BANK + StaticTextDefinition) >> 8
    lda #StaticTextDefinition & $FFFF
    bra CallPicture::Call
.endproc

;; Calls <PictureControlDefinition>.
.proc CallPicture
    ldx #(FIRMWARE_BANK + PictureControlDefinition) >> 8
    lda #PictureControlDefinition & $FFFF

    ;; The message is on the stack, after the number.
    Call:
    ply
    ply
    ply
    brl CallDefinition
.endproc

;; Calls the List Manager's definition procedure.
.proc CallList
    pha
    pha
    ldx #TOOL_GET_LIST_DEF_PROC
    jsl ToolDispatcher
    bra CallLineEdit::Call
.endproc

;; Calls the Menu Manager's definition procedure.
.proc CallPopUp
    pha
    pha
    ldx #TOOL_GET_POP_UP_DEF_PROC
    jsl ToolDispatcher
    bra CallLineEdit::Call
.endproc

;; Calls TextEdit's definition procedure.
.proc CallTextEdit
    pha
    pha
    ldx #TOOL_TE_GET_DEF_PROC
    jsl ToolDispatcher
    bra CallLineEdit::Call
.endproc

;; Calls LineEdit's definition procedure.
.proc CallLineEdit
    pha
    pha
    ldx #TOOL_GET_LE_DEF_PROC
    jsl ToolDispatcher

    ;; The address of the procedure is on the stack.
    Call:
    lda 2,s
    tax
    lda 1,s
    ply
    ply
    ply
    ply
    ply
    brl CallDefinition
.endproc

;; CMLoadResource: loads a resource, and puts its handle in the caller's result. If that fails, the system stops with
;; a message.
;; Out: A = 0, carry = clear
.proc CMLoadResource
    ;; The resource's number.
    ResourceNumber = $09

    ;; Its type.
    ResourceType = $0D

    ;; Its handle.
    Result = $0F

    phd
    tsc
    tcd
    pha
    pha
    pei (ResourceType)
    pei (ResourceNumber + 2)
    pei (ResourceNumber)
    jsr LoadResourceHandle
    pla
    sta Result
    pla
    sta Result + 2
    pld
    ldx #0
    ldy #6
    jml ToStrip
.endproc

;; CMReleaseResource: has the block of a resource be purged when there is no room. If that fails, the system stops
;; with a message.
;; Out: A = 0, carry = clear
.proc CMReleaseResource
    ;; The resource's number.
    ResourceNumber = $09

    ;; Its type.
    ResourceType = $0D

    phd
    tsc
    tcd
    pei (ResourceType)
    pei (ResourceNumber + 2)
    pei (ResourceNumber)
    jsr ReleaseResource
    pld
    ldx #0
    ldy #6
    jml ToStrip
.endproc

;; Loads a resource.
;;
;; The caller pushes a long result, the type and the number, and the routine takes the last two away.
.proc LoadResourceHandle
    ;; The resource's number.
    ResourceNumber = $05

    ;; Its type.
    ResourceType = $09

    ;; Its handle.
    Result = $0B

    phd
    tsc
    tcd
    pha
    pha
    pei (ResourceType)
    pei (ResourceNumber + 2)
    pei (ResourceNumber)
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    bcs ResourceFailed
    pla
    sta Result
    pla
    sta Result + 2

    ;; Takes the parameters away.
    End:
    pld
    plx
    pla
    pla
    pla
    phx
    rts
.endproc

;; Loads a resource as <LoadResourceHandle> does, but gives the pointer to its block.
.proc LoadResourcePointer
    ;; The resource's number.
    ResourceNumber = $05

    ;; Its type.
    ResourceType = $09

    ;; Its handle, then the pointer.
    Result = $0B

    phd
    tsc
    tcd
    pha
    pha
    pei (ResourceType)
    pei (ResourceNumber + 2)
    pei (ResourceNumber)
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    bcs ResourceFailed
    pla
    sta Result
    pla
    sta Result + 2
    ldy #2
    lda [Result],y
    tax
    lda [Result]
    sta Result
    stx Result + 2
    bra LoadResourceHandle::End
.endproc

;; Stops the system with a message that has the type and the number of the resource, and the error.
;; In: A = the error
.proc ResourceFailed
    ;; The error.
    Error = $0B

    sta Error
    pea FIRMWARE_BANK >> 16
    pea FailureMessage & $FFFF
    pea 0
    pea FAILURE_TEXT
    lda FIRMWARE_BANK + FailureMessage
    and #$00FF
    pea 0
    pha
    ldx #TOOL_BLOCK_MOVE
    jsl ToolDispatcher
    lda LoadResourceHandle::ResourceNumber
    jsr MakeDigits
    sta l:FAILURE_TEXT + $37
    txa
    sta l:FAILURE_TEXT + $39
    lda LoadResourceHandle::ResourceNumber + 2
    jsr MakeDigits
    sta l:FAILURE_TEXT + $33
    txa
    sta l:FAILURE_TEXT + $35
    lda LoadResourceHandle::ResourceType
    jsr MakeDigits
    sta l:FAILURE_TEXT + $28
    txa
    sta l:FAILURE_TEXT + $2A
    pei (Error)
    pea 0
    pea FAILURE_TEXT
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher
.endproc

;; The message for a resource that can't be loaded, with its length before it.
FailureMessage:
    .byte $44, "Could not load/unload resource.", $0D
    .byte "  Type=    .", $0D
    .byte "  ID=        .", $0D
    .byte "  Error="

;; Makes the four hexadecimal digits of a word.
;; In: A = the word
;; Out: A = the first two digits, X = the last two
.proc MakeDigits
    pha
    pha
    pha
    ldx #TOOL_HEX_IT
    jsl ToolDispatcher
    pla
    plx
    rts
.endproc

;; Releases a resource.
;;
;; The caller pushes the type and the number, and the routine takes them away.
.proc ReleaseResource
    phd
    tsc
    tcd
    pea 3
    pei (LoadResourceHandle::ResourceType)
    pei (LoadResourceHandle::ResourceNumber + 2)
    pei (LoadResourceHandle::ResourceNumber)
    ldx #TOOL_RELEASE_RESOURCE
    jsl ToolDispatcher
    bcc End
    jmp ResourceFailed

    ;; Takes the parameters away.
    End:
    pld
    plx
    pla
    pla
    pla
    phx
    rts
.endproc
