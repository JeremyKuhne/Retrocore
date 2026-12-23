; retrocore: style=strict
;; The ends of the calls, and how a call locks and unlocks an edit record.

;; Ends a call that used <LockEdit>, without an error.
.proc EndEdit
    ldy ParameterBytes
    jml EndCallWithoutError
.endproc

;; Ends a call that used <LockEdit>, with an error.
;; In: X = the error
.proc EndEditWithError
    ldy ParameterBytes
    jml EndCallWithPage
.endproc

;; Ends a call that has no parameters and hasn't pushed the direct page. The functions that the tool set doesn't have
;; come here too.
.proc EndShort
    ldy #0
    jml EndPlainCall
.endproc

;; Ends a call without parameters.
.proc EndNoParameters
    ldy #0
    jml EndCallWithoutError
.endproc

;; Ends a call without parameters, with an error.
;; In: X = the error
.proc EndNoParametersWithError
    ldy #0
    jml EndCallWithPage
.endproc

;; Ends a call with 4 bytes of parameters.
.proc EndLong
    ldy #4
    jml EndCallWithoutError
.endproc

;; Ends a call with 4 bytes of parameters, with an error.
;; In: X = the error
.proc EndLongWithError
    ldy #4
    jml EndCallWithPage
.endproc

;; Loads the handle of the edit record, the last parameter of the call, and goes on with <LockEdit>.
;; In: X = the bytes of the parameters
.proc BeginEdit
    lda 11,s
    sta RecordHandle
    lda 13,s
    sta RecordHandle + 2
.endproc

;; Locks an edit record and its text, has its port be the port, and has the drawing be clipped to the record's view.
;;
;; An error ends the call.
;; In: X = the bytes of the parameters
.proc LockEdit
    stx ParameterBytes
    stz Errors
    jsr LockRecord
    jsr LoadText
    pea 0
    pea 0
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    sta KeptPort
    pla
    sta KeptPort + 2
    ldy #EDIT_PORT + 2
    lda [Record],y
    pha
    dey
    dey
    lda [Record],y
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    bcc TakeClip
    plx
    plx
    pha
    inc Errors
    jmp FinishEdit::RestorePort

    ;; The region gets the port's clip region.
    TakeClip:
    lda 1,s
    sta KeptClip
    lda 3,s
    sta KeptClip + 2
    ldx #TOOL_GET_CLIP
    jsl ToolDispatcher
    bcc ClipToView
    pha
    inc Errors
    jmp FinishEdit::FreeRegion

    ;; Clips to the view, and to what was the clip region.
    ClipToView:
    clc
    lda Record
    adc #EDIT_VIEW
    tax
    lda Record + 2
    adc #0
    pha
    phx
    ldx #TOOL_CLIP_RECT
    jsl ToolDispatcher
    bcs Failed
    pei (KeptClip + 2)
    pei (KeptClip)
    pea 0
    pea 0
    ldx #TOOL_GET_CLIP_HANDLE
    jsl ToolDispatcher
    lda 3,s
    pha
    lda 3,s
    pha
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    bcc Exit

    ;; Counts the error, and puts all back.
    Failed:
    pha
    inc Errors
    jmp FinishEdit::RestoreClip

    ;; Returns.
    Exit:
    rts
.endproc

;; Puts the port and its clip region back, and unlocks the edit record and its text. If there was an error, this ends
;; the call with it.
.proc FinishEdit
    stz Errors

    ;; <LockEdit> comes here with an error.
    RestoreClip:
    pei (KeptClip + 2)
    pei (KeptClip)
    ldx #TOOL_SET_CLIP
    jsl ToolDispatcher
    bcc FreeRegion
    pha
    inc Errors

    ;; Frees the region that kept it.
    FreeRegion:
    pei (KeptClip + 2)
    pei (KeptClip)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    bcc RestorePort
    pha
    inc Errors

    ;; The program's port.
    RestorePort:
    pei (KeptPort + 2)
    pei (KeptPort)
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    jsr UnlockText
    jsr UnlockRecord
    lda Errors
    bne DropError
    rts

    ;; Takes the errors from the stack: the first one ends the call.
    DropError:
    plx
    dec a
    bne DropError
    pla
    jmp EndEditWithError
.endproc

;; Locks an edit record's block, and loads the pointer to it.
.proc LockRecord
    ldy #HANDLE_ATTRIBUTES
    lda [RecordHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [RecordHandle],y
    ldy #2
    lda [RecordHandle]
    sta Record
    lda [RecordHandle],y
    sta Record + 2
    rts
.endproc

;; Unlocks an edit record's block.
.proc UnlockRecord
    ldy #HANDLE_ATTRIBUTES
    lda [RecordHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [RecordHandle],y
    rts
.endproc

;; Loads the handle of an edit record's text, and goes on with <LockText>.
.proc LoadText
    lda [Record]
    sta TextHandle
    ldy #EDIT_TEXT + 2
    lda [Record],y
    sta TextHandle + 2
.endproc

;; Locks the block of a text, and loads the pointer to it.
.proc LockText
    ldy #HANDLE_ATTRIBUTES
    lda [TextHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [TextHandle],y
    ldy #2
    lda [TextHandle]
    sta TextPointer
    lda [TextHandle],y
    sta TextPointer + 2
    rts
.endproc

;; Unlocks the block of a text.
.proc UnlockText
    ldy #HANDLE_ATTRIBUTES
    lda [TextHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [TextHandle],y
    rts
.endproc

;; Locks LineEdit's scrap, and loads the pointer to it at <Source>.
.proc LockScrap
    ldy #HANDLE_ATTRIBUTES
    lda [ScrapHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [ScrapHandle],y
    ldy #2
    lda [ScrapHandle]
    sta Source
    lda [ScrapHandle],y
    sta Source + 2
    rts
.endproc

;; Unlocks LineEdit's scrap.
.proc UnlockScrap
    ldy #HANDLE_ATTRIBUTES
    lda [ScrapHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [ScrapHandle],y
    rts
.endproc
