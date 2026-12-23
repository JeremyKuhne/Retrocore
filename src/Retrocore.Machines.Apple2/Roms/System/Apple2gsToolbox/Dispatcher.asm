; retrocore: style=strict
;; The start of the Toolbox, and the dispatcher that goes to a tool set's function ($0000-$012E).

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
    sta SystemWorkAreas + 2
    lda #NoUserTools
    sta UserTools
    lda #FIRMWARE_BANK >> 16
    sta UserTools + 2
    ldx #RETURN_VECTORS_SIZE - 2

    ;; Copies the code of <ToBusyStrip> and <ToStrip>.
    CopyReturn:
    lda FIRMWARE_BANK + ReturnVectors,x
    sta ToBusyStrip,x
    dex
    dex
    bpl CopyReturn
    ldx #TOOL_TL_BOOT_INIT
    jsl ToolDispatcher
    bcs Return
    jsl RomToolsVector
    clc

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

;; What <ToBusyStrip> and <ToStrip> get at the start: the second has the jump alone.
ReturnVectors:
    jsl DecrementBusyVector
    jml ToolReturnWithError

;; Goes to a function of a user's tool set, from code that was called with a jsl itself: a second return address is on
;; the stack already.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
.proc DispatchUserToolFromGlue
    rep #%00110000
    tsc
    sec
    sbc #DISPATCH_FRAME - 3
    tcs
    phd
    tcd
    bra DispatchUserTool::LoadTables
.endproc

;; Goes to a function of a user's tool set.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
;; Entry:
;;   LoadTables = takes the user's tables, with the frame made
.proc DispatchUserTool
    rep #%00110000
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

    ;; Takes the user's tables.
    LoadTables:
    lda UserTools
    sta DispatchTool::Functions
    lda UserTools + 1
    sta DispatchTool::Functions + 1
    lda UserWorkAreas
    sta DispatchTool::WorkArea
    lda UserWorkAreas + 2
    sta DispatchTool::WorkArea + 2
    bra DispatchTool::FindFunction
.endproc

;; Goes to a function of a system tool set, from code that was called with a jsl itself: a second return address is on
;; the stack already.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
.proc DispatchToolFromGlue
    rep #%00110000
    tsc
    sec
    sbc #DISPATCH_FRAME - 3
    tcs
    phd
    tcd
    bra DispatchTool::LoadTables
.endproc

;; Goes to a function of a system tool set. The function gets two return addresses on the stack,
;; <DispatchTool::Return>'s and the caller's, and the caller's parameters are above them.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
;; Entry:
;;   LoadTables = takes the system's tables, with the frame made
;;   FindFunction = finds the function in the tables that <DispatchTool::Functions> and <DispatchTool::WorkArea> have
.proc DispatchTool
    ;; The work area pointer table, and then the tool set's work area.
    WorkArea = $01

    ;; The tool pointer table, then the tool set's function pointer table, and then the function's address less one,
    ;; for the rtl.
    Functions = $05

    ;; The address of <Return>, less one, for the rtl of the function. The entries for glue do not have it.
    ReturnAddress = $08

    rep #%00110000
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

    ;; Takes the system's tables.
    LoadTables:
    lda SystemTools
    sta Functions
    lda SystemTools + 1
    sta Functions + 1
    lda SystemWorkAreas
    sta WorkArea
    lda SystemWorkAreas + 2
    sta WorkArea + 2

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
