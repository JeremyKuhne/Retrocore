; retrocore: style=strict
;; The start of the Toolbox, and the dispatcher that goes to a tool set's function ($0000-$012E).

.if ROM_VERSION = 3
;; The entries that the rest of the ROM, and programs, call in this bank. They keep their places.
ToolboxEntries:
    jml FIRMWARE_BANK + StartRomTools
    jml InstallMemoryPeeker
    jml FIRMWARE_BANK + ShowAccessories
    jml PrepareNetwork
    jml ResetNetwork
    jml SendMicroCommand
    jml FIRMWARE_BANK + PlayCreditsSound
.endif

;; Starts the Toolbox: sets its vectors, the Tool Locator's tables, and boots the tool sets that are in the ROM. The
;; firmware calls it as the machine starts. Far: a jsl calls it.
;; Out: carry = set when the Toolbox did not start, A = 8 bits wide, X = 8 bits wide
.proc StartRomTools
    rep #%00110000
    ldx #DISPATCHER_VECTORS_SIZE - 2

    ;; Copies the vectors to <ToolDispatcher> and those after it.
    CopyVector:
    lda FIRMWARE_BANK + DispatcherVectors,x
    sta ToolDispatcher,x
    dex
    dex
    bpl CopyVector
    lda #RomToolSets
    sta SystemTools
    lda #FIRMWARE_BANK >> 16
    sta SystemTools + 2
.if ROM_VERSION = 0
    lda #EmptyWorkAreas
    sta SystemWorkAreas
    lda #FIRMWARE_BANK >> 16
.endif
    sta SystemWorkAreas + 2
    lda #NoUserTools
    sta UserTools
    lda #FIRMWARE_BANK >> 16
    sta UserTools + 2
.if ROM_VERSION != 0
    ldx #RETURN_VECTORS_SIZE - 2

    ;; Copies the code of <ToBusyStrip> and <ToStrip>.
    CopyReturn:
    lda FIRMWARE_BANK + ReturnVectors,x
    sta ToBusyStrip,x
    dex
    dex
    bpl CopyReturn
.endif
.if ROM_VERSION = 3
    lda FIRMWARE_BANK + PatchVector
    sta ToolPatchVector
    lda FIRMWARE_BANK + PatchVector + 2
    sta ToolPatchVector + 2
    jsl SetSystemStackEntry
.endif
    ldx #TOOL_TL_BOOT_INIT
    jsl ToolDispatcher
.if ROM_VERSION != 0
    bcs Return
    jsl RomToolsVector
    clc
.endif

    ;; Returns with carry.
    Return:
    sep #%00110000
    .a8
    .i8
    rtl
.endproc
.a16
.i16

;; What <ToolDispatcher>, <ToolDispatcherFromGlue>, <UserToolDispatcher> and <UserToolDispatcherFromGlue> get at the
;; start.
DispatcherVectors:
    jml FIRMWARE_BANK + DispatchTool
    jml FIRMWARE_BANK + DispatchToolFromGlue
    jml FIRMWARE_BANK + DispatchUserTool
    jml FIRMWARE_BANK + DispatchUserToolFromGlue

.if ROM_VERSION != 0
;; What <ToBusyStrip> and <ToStrip> get at the start: the second has the jump alone.
ReturnVectors:
    jsl DecrementBusyVector
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + EndBusyCall::ReturnToCaller

;; What <ToolPatchVector> gets at the start.
PatchVector:
    jml FIRMWARE_BANK + PatchedRoutines
.else
    jml ToolReturnWithError
.endif

.endif

;; Goes to a function of a user's tool set, from code that was called with a jsl itself: a second return address is on
;; the stack already.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
.proc DispatchUserToolFromGlue
.if ROM_VERSION = 3
    ; A byte for the bank of the function's address. The function gets only the caller's address.
    phb
.else
.if ROM_VERSION = 0
    clc
    xce
    rep #%00110000
    bcs Refuse
.else
    rep #%00110000
.endif
    tsc
    sec
    sbc #DISPATCH_FRAME - 3
    tcs
    phd
    tcd
.endif
    bra DispatchUserTool::LoadTables
.if ROM_VERSION = 0

    ;; It was called in emulation mode.
    Refuse:
    jmp RefuseEmulation
.endif
.endproc

;; Goes to a function of a user's tool set.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
;; Entry:
;;   LoadTables = takes the user's tables, for code that was called with a jsl itself
.proc DispatchUserTool
.if ROM_VERSION = 3
    ; The address of <DispatchTool::Return>, less one: its bank, and its low word with a byte for the function's bank
    ; below it.
    pea (FIRMWARE_BANK + DispatchTool::Return - 1) >> 8
    pea ((DispatchTool::Return - 1) & $FF) << 8
.else
.if ROM_VERSION = 0
    clc
    xce
    rep #%00110000
    bcs Refuse
.else
    rep #%00110000
.endif
    tsc
    sec
    sbc #DISPATCH_FRAME
    tcs
    phd
    tcd
    lda #DispatchTool::Return - 1
    sta DispatchTool::ReturnAddress
    lda #(FIRMWARE_BANK + DispatchTool::Return - 1) >> 8
    sta DispatchTool::ReturnAddress + 1
.endif

    ;; Takes the user's tables.
    LoadTables:
.if ROM_VERSION = 3
    rep #%00110000
    lda UserTools
    pha
    lda UserTools + 1
    sta 2,s
    lda UserWorkAreas + 2
    pha
    lda UserWorkAreas
    pha
    tsc
    phd
    tcd
.else
    lda UserTools
    sta DispatchTool::Functions
    lda UserTools + 1
    sta DispatchTool::Functions + 1
    lda UserWorkAreas
    sta DispatchTool::WorkArea
    lda UserWorkAreas + 2
    sta DispatchTool::WorkArea + 2
.endif
.if ROM_VERSION = 0
    jmp DispatchTool::FindFunction

    ;; It was called in emulation mode.
    Refuse:
    jmp RefuseEmulation
.else
    bra DispatchTool::FindFunction
.endif
.endproc

;; Goes to a function of a system tool set, from code that was called with a jsl itself: a second return address is on
;; the stack already.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
.proc DispatchToolFromGlue
.if ROM_VERSION = 3
    ; A byte for the bank of the function's address. The function gets only the caller's address.
    phb
.else
.if ROM_VERSION = 0
    clc
    xce
    rep #%00110000
    bcs Refuse
.else
    rep #%00110000
.endif
    tsc
    sec
    sbc #DISPATCH_FRAME - 3
    tcs
    phd
    tcd
.endif
    bra DispatchTool::LoadTables
.if ROM_VERSION = 0

    ;; It was called in emulation mode.
    Refuse:
    jmp RefuseEmulation
.endif
.endproc

;; Goes to a function of a system tool set. The function gets two return addresses on the stack,
;; <DispatchTool::Return>'s and the caller's, and the caller's parameters are above them.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
;; Entry:
;;   LoadTables = takes the system's tables, for code that was called with a jsl itself
;;   FindFunction = finds the function in the tables that <DispatchTool::Functions> and <DispatchTool::WorkArea> have
.proc DispatchTool
    ;; The work area pointer table, and then the tool set's work area.
    WorkArea = $01

    ;; The tool pointer table, then the tool set's function pointer table, and then the function's address less one,
    ;; for the rtl.
    Functions = $05

.if ROM_VERSION = 3
    ; The address of <Return>, less one, as in <DispatchUserTool>.
    pea (FIRMWARE_BANK + Return - 1) >> 8
    pea ((Return - 1) & $FF) << 8
.else
    ;; The address of <Return>, less one, for the rtl of the function. The entries for glue do not have it.
    ReturnAddress = $08

.if ROM_VERSION = 0
    clc
    xce
    rep #%00110000
    bcs Refuse
.else
    rep #%00110000
.endif
    tsc
    sec
    sbc #DISPATCH_FRAME
    tcs
    phd
    tcd
    lda #Return - 1
    sta ReturnAddress
    lda #(FIRMWARE_BANK + Return - 1) >> 8
    sta ReturnAddress + 1
.endif

    ;; Takes the system's tables.
    LoadTables:
.if ROM_VERSION = 3
    rep #%00110000
    lda SystemTools
    pha
    lda SystemTools + 1
    sta 2,s
    lda SystemWorkAreas + 2
    pha
    lda SystemWorkAreas
    pha
    tsc
    phd
    tcd
.else
    lda SystemTools
    sta Functions
    lda SystemTools + 1
    sta Functions + 1
    lda SystemWorkAreas
    sta WorkArea
    lda SystemWorkAreas + 2
    sta WorkArea + 2
.endif

    ;; Finds the tool set, and then the function.
    FindFunction:
    txa

    ; The number, which the function gets back in X.
    pha
    and #$00FF
    beq NoToolSet
    cmp [Functions]
    bcs NoToolSet
    asl a
    asl a
    tay
    lda [WorkArea],y
    tax
    iny
    iny
    lda [WorkArea],y
    sta WorkArea + 2
    stx WorkArea
    dey
    lda [Functions],y
    tax
    dey
    lda [Functions],y
    sta Functions
    stx Functions + 1
    lda 2,s
    and #$00FF
    beq NoFunction
    cmp [Functions]
    bcs NoFunction
    asl a
    asl a
    tay
    lda [Functions],y
    tax
    iny
    lda [Functions],y
    sta Functions + 1
    stx Functions

    ; A and Y get the work area, and the rtl goes to the function.
    plx
    pld
    pla
    ply
    rtl
.if ROM_VERSION = 0

    ;; It was called in emulation mode.
    Refuse:
    jmp RefuseEmulation
.endif

    ;; There is no such tool set.
    NoToolSet:
    ldx #ERROR_NO_TOOL_SET
    bra Fail

    ;; The set has no such function.
    NoFunction:
    ldx #ERROR_NO_FUNCTION

    ;; Returns to the program with the error in X. Its parameters stay on the stack.
    Fail:
    pla
    pld
    tsc
    clc
    adc #DISPATCH_FRAME
    tcs
    txa
    sec

    ;; Returns to the program. A function comes back here.
    Return:
    rtl
.endproc
.if ROM_VERSION = 0

;; Returns from a call that a program made in emulation mode, with an error. The parameters stay on the stack.
;; Out: A = $FFFF, carry = set, E = 1
.proc RefuseEmulation
    lda #$FFFF
    sec
    xce
    sec
    rtl
.endproc
.endif
