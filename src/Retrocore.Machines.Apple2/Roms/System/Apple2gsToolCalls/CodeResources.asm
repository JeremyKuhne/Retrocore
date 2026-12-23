; retrocore: style=strict
;; The converter for resources that are code ($FE53-$FF2E).

;; GetCodeResConverter: puts the address of <ConvertCodeResource> in the caller's result.
;; Out: A = 0, carry = clear
.proc GetCodeResConverter
    ;; The caller's result.
    Result = $07

    lda #ConvertCodeResource
    sta Result,s
    lda #FIRMWARE_BANK >> 16
    sta Result + 2,s
    lda #0
    clc
    rtl
.endproc

;; Reads, writes or measures a resource that is code, for the Resource Manager. The parameters and the result are on
;; the stack.
;; Out: A = 0 or the error, carry = set for an error
.proc ConvertCodeResource
    ;; The return address.
    ReturnAddress = $03

    ;; The address of the resource's record.
    Record = $06

    ;; The address of the parameters for <READ_FILE> or <WRITE_FILE>.
    FileParameters = $0A

    ;; What to do: 0, 2 or 4.
    Action = $0E

    ;; The size for the caller. <ReadCode> has a handle here first.
    Result = $10

    phd
    tsc
    tcd
    stz Result
    stz Result + 2
    ldx Action
    jsr (ConverterActions,x)

    ; Moves the return address over the parameters.
    ldx ReturnAddress
    stx FileParameters + 3
    ldx ReturnAddress + 1
    stx Action
    pld
    plx
    plx
    plx
    plx
    plx
    cmp #1
    rtl
.endproc

;; The routine for each action: to read, to write and to measure.
ConverterActions:
    .word ReadCode, WriteCode, MeasureCode

;; Reads the file and has the System Loader make a program of it in memory. The program's first segment is the
;; resource.
;; Out: A = 0 or the error, carry = set for an error
.proc ReadCode
    pei (ConvertCodeResource::FileParameters + 2)
    pei (ConvertCodeResource::FileParameters)
    pea READ_FILE
    jsl SystemStackEntry
    bcc WasRead
    rts

    ;; The program gets the owner of the resource's handle.
    WasRead:
    ldy #RESOURCE_HANDLE
    lda [ConvertCodeResource::Record],y
    sta ConvertCodeResource::Result
    iny
    iny
    lda [ConvertCodeResource::Record],y
    sta ConvertCodeResource::Result + 2
    ldy #HANDLE_OWNER
    lda [ConvertCodeResource::Result],y
    tay
    stz ConvertCodeResource::Result
    stz ConvertCodeResource::Result + 2

    ; Room for the result of `InitialLoad2`: the ID, the start, the direct page and its size.
    pha
    pha
    pha
    pha
    pha
    phy
    lda ConvertCodeResource::FileParameters
    clc
    adc #READ_BUFFER
    tax
    lda ConvertCodeResource::FileParameters + 2
    adc #0
    pha
    phx
    pea 0
    pea LOAD_FROM_MEMORY
    ldx #TOOL_INITIAL_LOAD2
    jsl ToolDispatcher
    bcs NotLoaded
    pla

    ; The start's handle is the resource's new one, and the old one goes.
    pla
    plx
    ply
    ply
    pha
    pha
    phx
    pha
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    bcs NoHandle
    ldy #RESOURCE_HANDLE + 2
    lda [ConvertCodeResource::Record],y
    pha
    dey
    dey
    lda [ConvertCodeResource::Record],y
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    ldy #RESOURCE_HANDLE
    pla
    sta [ConvertCodeResource::Record],y
    iny
    iny
    pla
    sta [ConvertCodeResource::Record],y
    lda #0
    clc
    rts

    ;; Takes the rest of the result off.
    NotLoaded:
    plx
    plx
    plx

    ;; Returns with the error.
    NoHandle:
    plx
    plx
    rts
.endproc

;; Writes the resource as it is.
;; Out: A = 0 or the error
.proc WriteCode
    pei (ConvertCodeResource::FileParameters + 2)
    pei (ConvertCodeResource::FileParameters)
    pea WRITE_FILE
    jsl SystemStackEntry
    rts
.endproc

;; Gets the size of the resource.
;; Out: ConvertCodeResource::Result = the size
.proc MeasureCode
    pha
    pha
    ldy #RESOURCE_HANDLE + 2
    lda [ConvertCodeResource::Record],y
    pha
    dey
    dey
    lda [ConvertCodeResource::Record],y
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    plx
    stx ConvertCodeResource::Result
    plx
    stx ConvertCodeResource::Result + 2
    rts
.endproc
