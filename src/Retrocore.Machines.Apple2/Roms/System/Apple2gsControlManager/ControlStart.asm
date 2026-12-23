; retrocore: style=strict
;; The Control Manager's table of functions and the calls for the tool set itself.

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
ControlFunctions:
    .dword (CtlStartUp - ControlFunctions) / 4
    .dword FIRMWARE_BANK + CtlBootInit - 1
    .dword FIRMWARE_BANK + CtlStartUp - 1
    .dword FIRMWARE_BANK + CtlShutDown - 1
    .dword FIRMWARE_BANK + CtlVersion - 1
    .dword FIRMWARE_BANK + CtlReset - 1
    .dword FIRMWARE_BANK + CtlStatus - 1
    .dword FIRMWARE_BANK + CtlBootInit - 1
    .dword FIRMWARE_BANK + CtlBootInit - 1
    .dword FIRMWARE_BANK + NewControl - 1
    .dword FIRMWARE_BANK + DisposeControl - 1
    .dword FIRMWARE_BANK + KillControls - 1
    .dword FIRMWARE_BANK + SetCtlTitle - 1
    .dword FIRMWARE_BANK + GetCtlTitle - 1
    .dword FIRMWARE_BANK + HideControl - 1
    .dword FIRMWARE_BANK + ShowControl - 1
    .dword FIRMWARE_BANK + DrawControls - 1
    .dword FIRMWARE_BANK + HiliteControl - 1
    .dword FIRMWARE_BANK + CtlNewRes - 1
    .dword FIRMWARE_BANK + FindControl - 1
    .dword FIRMWARE_BANK + TestControl - 1
    .dword FIRMWARE_BANK + TrackControl - 1
    .dword FIRMWARE_BANK + MoveControl - 1
    .dword FIRMWARE_BANK + DragControl - 1
    .dword FIRMWARE_BANK + SetCtlIcons - 1
    .dword FIRMWARE_BANK + SetCtlValue - 1
    .dword FIRMWARE_BANK + GetCtlValue - 1
    .dword FIRMWARE_BANK + SetCtlParams - 1
    .dword FIRMWARE_BANK + GetCtlParams - 1
    .dword DragRect - 1
    .dword FIRMWARE_BANK + GrowSize - 1
    .dword FIRMWARE_BANK + GetCtlDPage - 1
    .dword FIRMWARE_BANK + SetCtlAction - 1
    .dword FIRMWARE_BANK + GetCtlAction - 1
    .dword FIRMWARE_BANK + SetCtlRefCon - 1
    .dword FIRMWARE_BANK + GetCtlRefCon - 1
    .dword FIRMWARE_BANK + EraseControl - 1
    .dword FIRMWARE_BANK + DrawOneCtl - 1
    .dword FIRMWARE_BANK + FindTargetCtl - 1
    .dword FIRMWARE_BANK + MakeNextCtlTarget - 1
    .dword FIRMWARE_BANK + MakeThisCtlTarget - 1
    .dword FIRMWARE_BANK + SendEventToCtl - 1
    .dword FIRMWARE_BANK + GetCtlID - 1
    .dword FIRMWARE_BANK + SetCtlID - 1
    .dword FIRMWARE_BANK + CallCtlDefProc - 1
    .dword FIRMWARE_BANK + NotifyCtls - 1
    .dword FIRMWARE_BANK + GetCtlMoreFlags - 1
    .dword FIRMWARE_BANK + SetCtlMoreFlags - 1
    .dword FIRMWARE_BANK + GetCtlHandleFromID - 1
    .dword FIRMWARE_BANK + NewControl2 - 1
    .dword FIRMWARE_BANK + CMLoadResource - 1
    .dword FIRMWARE_BANK + CMReleaseResource - 1
    .dword FIRMWARE_BANK + SetCtlParamPtr - 1
    .dword FIRMWARE_BANK + GetCtlParamPtr - 1
    .dword FIRMWARE_BANK + TellWindowState - 1
    .dword FIRMWARE_BANK + InvalCtls - 1

;; CtlStartUp: makes the tool set's block, clears its direct page, and has the icons for the screen be used.
;;
;; For a tool set that is active already, the call doesn't come back, a bug of Apple's: it ends as a call that used
;; <BeginCall>, which it hasn't called there.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word. Both are 0 if it hasn't started.
;; Out: A = the error or 0, carry = set for an error
.proc CtlStartUp
    ;; The program's user ID, before <BeginCall>.
    UserOnStack = $09

    ;; The direct page for the tool set.
    Page = $4E

    ;; The program's user ID.
    ProgramUser = $50

    tax
    bne IsActive
    tyx
    beq Start

    ;; It is active.
    IsActive:
    brl Finish

    ;; It isn't: makes the block. Nothing looks at an error of <TOOL_NEW_HANDLE>.
    Start:
    lda UserOnStack,s
    tay
    lda #GLOBALS_SIZE
    jsr NewFixedBlock
    txy
    jsr BeginCall
    ldy #HANDLE_BLOCK + 2
    lda [GlobalPointer],y
    tay
    lda [GlobalPointer]
    sta GlobalPointer
    sty GlobalPointer + 2
    jsr StoreBlockPointer
    lda ProgramUser
    ldy #GLOBALS_USER
    sta [GlobalPointer],y
    lda Page
    ldy #GLOBALS_PAGE
    sta [GlobalPointer],y
    phd
    tcd
    ldx #254

    ;; Clears the next word of the direct page.
    ClearWord:
    stz 0,x
    dex
    dex
    bpl ClearWord
    pld
    jsr TakeScreen
    pha
    pha
    ldx #TOOL_GDR_PRIVATE
    jsl ToolDispatcher
    pla
    plx
    ldy #ERROR_NO_FRONT_WINDOW
    bcs End

    ; In ROM, storing the address of <DragRect> in the table of functions does nothing.
    sta FIRMWARE_BANK + ControlFunctions + 116
    txa
    sta FIRMWARE_BANK + ControlFunctions + 118
    lda #0
    pha
    pha
    ldx #TOOL_SET_CTL_PARAM_PTR
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_GET_CODE_RES_CONVERTER
    jsl ToolDispatcher
    pea RESOURCE_CONTROL_PROCEDURE
    pea CONVERTER_LOG_IN
    ldx #TOOL_RESOURCE_CONVERTER
    jsl ToolDispatcher
    bcc Finish

    ; After an error of the Tool Locator, the parameters are still on the stack.
    cmp #3
    bcs Finish
    pla
    pla
    pla
    pla
    bra Finish

    ;; Ends without an error.
    Finish:
    ldy #0

    ;; Ends the call.
    End:
    brl EndWithLong
.endproc

;; CtlStatus: puts a number that isn't 0 in the caller's result for an active tool set. It goes on in <CtlBootInit>.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
.proc CtlStatus
    ;; The caller's result.
    Result = $07

    tax
    bne Active
    tyx
    beq StoreResult

    ;; It is active.
    Active:
    lda #CONTROL_ACTIVE

    ;; Stores the result.
    StoreResult:
    sta Result,s
.endproc

;; CtlBootInit: does nothing. The functions that the tool set doesn't have come here too.
;; Out: A = 0, carry = clear
.proc CtlBootInit
    lda #0
    clc
    rtl
.endproc

;; CtlShutDown: does nothing. <WindShutDown> makes the call <CtlReset>, which frees the block.
;; Out: A = 0, carry = clear
.proc CtlShutDown
    lda #0
    clc
    rtl
.endproc

;; CtlReset: frees the tool set's block.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
;; Out: A = 0, carry = clear
.proc CtlReset
    tax
    bne Free
    tyx
    beq CtlShutDown

    ;; The tool set is active.
    Free:
    jsr BeginCall
    pha
    pha
    pei (GlobalPointer + 2)
    pei (GlobalPointer)
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    lda #0
    tay
    jsr StoreBlockPointer
    brl EndPlainly
.endproc

;; CtlVersion: puts the tool set's version in the caller's result.
;; Out: A = 0, carry = clear
.proc CtlVersion
    ;; The caller's result.
    Result = $07

    lda #TOOL_SET_VERSION
    sta Result,s
    lda #0
    clc
    rtl
.endproc

;; CtlNewRes: takes the icons for the screen's new resolution.
;; Out: A = 0, carry = clear
.proc CtlNewRes
    jsr BeginCall
    jsr TakeScreen
    ldy #0
    brl EndPlainly
.endproc
