; retrocore: style=strict
;; The Dialog Manager's table of functions, and the calls that start and end it.

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
DialogFunctions:
    .dword (DialogBootInit - DialogFunctions) / 4
    .dword FIRMWARE_BANK + DialogBootInit - 1
    .dword FIRMWARE_BANK + DialogStartUp - 1
    .dword FIRMWARE_BANK + DialogShutDown - 1
    .dword FIRMWARE_BANK + DialogVersion - 1
    .dword FIRMWARE_BANK + DialogReset - 1
    .dword FIRMWARE_BANK + DialogStatus - 1
    .dword FIRMWARE_BANK + ErrorSound - 1
    .dword FIRMWARE_BANK + SetDAFont - 1
    .dword FIRMWARE_BANK + ErrorSound - 1
    .dword FIRMWARE_BANK + NewModalDialog - 1
    .dword FIRMWARE_BANK + NewModelessDialog - 1
    .dword FIRMWARE_BANK + CloseDialog - 1
    .dword FIRMWARE_BANK + NewDItem - 1
    .dword FIRMWARE_BANK + RemoveDItem - 1
    .dword FIRMWARE_BANK + ModalDialog - 1
    .dword FIRMWARE_BANK + IsDialogEvent - 1
    .dword FIRMWARE_BANK + DialogSelect - 1
    .dword FIRMWARE_BANK + DlgCut - 1
    .dword FIRMWARE_BANK + DlgCopy - 1
    .dword FIRMWARE_BANK + DlgPaste - 1
    .dword FIRMWARE_BANK + DlgDelete - 1
    .dword FIRMWARE_BANK + DrawDialog - 1
    .dword FIRMWARE_BANK + Alert - 1
    .dword FIRMWARE_BANK + StopAlert - 1
    .dword FIRMWARE_BANK + NoteAlert - 1
    .dword FIRMWARE_BANK + CautionAlert - 1
    .dword FIRMWARE_BANK + ParamText - 1
    .dword FIRMWARE_BANK + SetDAFont - 1
    .dword FIRMWARE_BANK + AdoptControl - 1
    .dword FIRMWARE_BANK + GetControlDItem - 1
    .dword FIRMWARE_BANK + GetIText - 1
    .dword FIRMWARE_BANK + SetIText - 1
    .dword FIRMWARE_BANK + SelectIText - 1
    .dword FIRMWARE_BANK + HideDItem - 1
    .dword FIRMWARE_BANK + ShowDItem - 1
    .dword FIRMWARE_BANK + FindDItem - 1
    .dword FIRMWARE_BANK + UpdateDialog - 1
    .dword FIRMWARE_BANK + GetDItemType - 1
    .dword FIRMWARE_BANK + SetDItemType - 1
    .dword FIRMWARE_BANK + GetDItemBox - 1
    .dword FIRMWARE_BANK + SetDItemBox - 1
    .dword FIRMWARE_BANK + GetFirstDItem - 1
    .dword FIRMWARE_BANK + GetNextDItem - 1
    .dword FIRMWARE_BANK + ModalDialog2 - 1
    .dword FIRMWARE_BANK + DialogReserved - 1
    .dword FIRMWARE_BANK + GetDItemValue - 1
    .dword FIRMWARE_BANK + SetDItemValue - 1
    .dword FIRMWARE_BANK + DialogReserved - 1
    .dword FIRMWARE_BANK + DialogReserved - 1
    .dword FIRMWARE_BANK + GetNewModalDialog - 1
    .dword FIRMWARE_BANK + GetNewDItem - 1
    .dword FIRMWARE_BANK + GetAlertStage - 1
    .dword FIRMWARE_BANK + ResetAlertStage - 1
    .dword FIRMWARE_BANK + DefaultFilter - 1
    .dword FIRMWARE_BANK + GetDefButton - 1
    .dword FIRMWARE_BANK + SetDefButton - 1
    .dword FIRMWARE_BANK + DisableDItem - 1
    .dword FIRMWARE_BANK + EnableDItem - 1

;; DialogBootInit: does nothing.
;; Out: A = 0, carry = clear
.proc DialogBootInit
    lda #0
    clc
    rtl
.endproc

;; DialogStartUp: takes the Control Manager's direct page, and makes the block for windows' parameters.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error
.proc DialogStartUp
    ;; The program's user ID, in the direct page on the stack.
    ProgramUser = $06

    tax
    tsc
    sec
    sbc #0
    tcs
    phd
    inc a
    tcd
    lda ProgramUser
    pha
    cpx #0

    ; The tool set is active already. The caller never gets this error, a bug of Apple's: the user ID is still on the
    ; stack, so <EndWithWord> takes other words for the return address.
    beq Start
    lda #ERROR_STARTED
    ldx #0
    jmp EndWithWord

    ;; The tool set is not active yet.
    Start:
    pha
    ldx #TOOL_GET_CTL_D_PAGE
    jsl ToolDispatcher
    pld
    pea 0
    pea DIALOG_TOOL_SET
    pea 0
    phd
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    pla
    sta PageUser
    lda #DIALOG_ACTIVE
    sta PageInUse
    lda #0
    ldx #PAGE_WORDS_END

    ;; Clears a word of the page.
    ClearWord:
    sta PageFont,x
    dex
    dex
    bpl ClearWord
    pha
    pha
    pea 0
    pea BLOCK_BYTES
    pei (PageUser)
    pea 0
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    pla
    sta PageBlockHandle
    pla
    sta PageBlockHandle + 2
    lda [PageBlockHandle]
    sta PageBlock
    ldy #2
    lda [PageBlockHandle],y
    sta PageBlock + 2
    lda PageBlock
    clc
    adc #WINDOW_PARAMETERS_BYTES
    sta PageIconPlace
    lda PageBlock + 2
    adc #0
    sta PageIconPlace + 2
    lda #0
    ldx #0
    jmp EndWithWord
.endproc

;; ErrorSound: stores the pointer to the program's routine that beeps for alerts, or 0 for the usual beep.
;; In: A = the direct page
;; Out: A = 0, carry = clear
.proc ErrorSound
    ldy #PageSound
    jmp SetPageLong
.endproc

;; SetDAFont: stores the handle of the font for dialogs, or 0.
;; In: A = the direct page
;; Out: A = 0, carry = clear
.proc SetDAFont
    ldy #PageFont
    jmp SetPageLong
.endproc

;; DialogVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
.proc DialogVersion
    ;; The version.
    Result = $07

    lda #$0300
    sta Result,s
    lda #0
    clc
    rtl
.endproc

;; DialogShutDown: disposes of the block for windows' parameters.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error
.proc DialogShutDown
    cmp #0
    bne Stop
    lda #ERROR_NOT_STARTED
    sec
    rtl

    ;; The tool set is active.
    Stop:
    phd
    tcd
    stz PageInUse
    pei (PageBlockHandle + 2)
    pei (PageBlockHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pea 0
    pea DIALOG_TOOL_SET
    pea 0
    pea 0
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    pld
    lda #0
    clc
    rtl
.endproc

;; DialogReset: shuts the tool set down if it is active.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
.proc DialogReset
    cmp #0
    beq Exit
    ldx #TOOL_DIALOG_SHUT_DOWN
    jsl ToolDispatcher

    ;; Ends without an error.
    Exit:
    lda #0
    clc
    rtl
.endproc

;; DialogStatus: puts $FFFF for true in the caller's result if the tool set is active, and 0 otherwise.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
.proc DialogStatus
    ;; Not 0 if the tool set is active.
    Result = $07

    cmp #0
    bne Active

    ;; Stores the result.
    Store:
    sta Result,s
    lda #0
    clc
    rtl

    ;; It is active.
    Active:
    lda #$FFFF
    bra Store
.endproc
