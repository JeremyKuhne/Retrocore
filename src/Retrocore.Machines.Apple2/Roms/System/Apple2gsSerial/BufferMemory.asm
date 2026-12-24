; retrocore: style=strict
;; The memory for a port's buffers ($4EA1-$4F51), from the Toolbox's Memory Manager, and which language called.

;; Gets 4 KB for a port's two buffers, as an owner of its own.
;; In: X = the port's page, native mode with 16-bit registers
;; Out: carry = set when there is none, A = the address's low word, X = its high word
;; Uses: Y
.proc GetBufferMemory
    .a16
    .i16
    phx
    pea 0
    pea OWNER_TYPE
    ldx #TOOL_GET_NEW_ID
    jsl ToolDispatcher
    pla
    plx
    php
    cpx #PRINTER_PORT
    beq StoreOwner
    inx

    ;; Keeps the owner's number, which is a word.
    StoreOwner:
    sta BufferOwners,x
    plp
    bcs Return
    ldx #0
    phx
    phx
    phx
    pea 2 * BUFFER_SIZE
    pha
    pea BUFFER_ATTRIBUTES
    phx
    phx
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    plx
    pla
    bcs Return

    ; Reads the address through the handle, in the handle's bank.
    phb
    xba
    pha
    plb
    plb
    lda a:0,x
    pha
    lda a:2,x
    tax
    pla
    plb

    ;; Returns the carry.
    Return:
    rts
    .a8
    .i8
.endproc

;; Gives a port's buffers back to the Memory Manager.
;;
;; When DisposeHandle fails, ROM 01 and 03 pull four bytes that the call has already taken off the stack.
;; In: X = the port's page, native mode with 8-bit registers
;; Uses: A, Y
.proc FreeQueues
    phb
    pea (.bankbyte(QueueBuffer)) * $0101
    plb
    plb
    clc
    jsr FindQueue
    rep #%00110000
    .a16
    .i16
    phx
    lda #0
    pha
    pha
    lda a:QueueBuffer + 2,y
    pha
    lda a:QueueBuffer,y
    pha
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    lda 1,s
    ora 3,s
    sec
    beq NoHandle
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
.if ROM_VERSION = 0
    bcs Finish
.else
    bcs NoHandle
.endif
    plx
    phx
    cpx #PRINTER_PORT
    beq DeleteOwner
    inx

    ;; Gives the owner's number back.
    DeleteOwner:
    lda BufferOwners,x
    pha
    ldx #TOOL_DELETE_ID
    jsl ToolDispatcher
    bra Finish

    ;; Not the Memory Manager's: the buffers are the small ones, or a program's.
    NoHandle:
    plx
    pla

    ;; The port has no buffers now, but after an error, or when the memory was not the Memory Manager's, it still has.
    Finish:
    plx
    sep #%00110000
    .a8
    .i8
    bcs Return
    stz a:BuffersMade,x

    ;; Returns.
    Return:
    plb
    rts
.endproc

;; Notes in <PortState> that BASIC called.
;; In: X = the port's page
;; Keeps: A, P
.proc NoteBasicCall
    php
    sec
    bra NotePascalCall::Note
.endproc

;; Notes in <PortState> that Pascal called.
;; In: X = the port's page
;; Keeps: A, P
.proc NotePascalCall
    php
    clc

    ;; Carry set is BASIC.
    Note:
    pha
    lda PortState,x
    and #<~STATE_BASIC
    bcc Store
    ora #STATE_BASIC

    ;; Keeps the state.
    Store:
    sta PortState,x
    pla
    plp
    rts
.endproc
