; retrocore: style=strict
;; The functions that copy memory ($094E-$0A37).

;; PtrToHand: copies bytes from an address to a block. Nothing looks at the block's size.
;; The stack has the address, the handle, then the count.
;; Out: A = 0 or the error, carry = set for an error
.proc CopyToBlock
    jsl EnterVector
    lda CallArguments + 4
    sta WorkHandle
    lda CallArguments + 6
    sta WorkHandle + 2
    jsr CheckArgument::CheckWorkHandle
    lda CallArguments
    sta MoveSize
    lda CallArguments + 2
    sta MoveSize + 2
    lda [CallArguments + 4]
    sta MoveTarget
    ldy #2
    lda [CallArguments + 4],y
    sta MoveTarget + 2
    ora MoveTarget
    beq NoBlock
    lda CallArguments + 8
    sta MoveSource
    lda CallArguments + 10
    sta MoveSource + 2
    jsl MoveBytesVector

    ;; The end.
    Return:
    jml LeaveVector

    ;; The handle has no block.
    NoBlock:
    lda #MEMORY_ERROR_EMPTY
    sta CallError
    bra Return
.endproc

;; HandToPtr: copies bytes from a block to an address.
;; The stack has the handle, the address, then the count.
;; Out: A = 0 or the error, carry = set for an error
.proc CopyFromBlock
    jsl EnterVector
    lda CallArguments + 8
    sta WorkHandle
    lda CallArguments + 10
    sta WorkHandle + 2
    jsr CheckArgument::CheckWorkHandle
    lda CallArguments
    sta MoveSize
    lda CallArguments + 2
    sta MoveSize + 2
    lda CallArguments + 4
    sta MoveTarget
    lda CallArguments + 6
    sta MoveTarget + 2
    lda [CallArguments + 8]
    sta MoveSource
    ldy #2
    lda [CallArguments + 8],y
    sta MoveSource + 2
    ora MoveSource
    beq NoBlock
    jsl MoveBytesVector

    ;; The end.
    Return:
    jml LeaveVector

    ;; The handle has no block.
    NoBlock:
    lda #MEMORY_ERROR_EMPTY
    sta CallError
    bra Return
.endproc

;; HandToHand: copies bytes from a block to another.
;; The stack has the source's handle, the other's, then the count.
;; Out: A = 0 or the error, carry = set for an error
.proc CopyBlock
    jsl EnterVector
    lda CallArguments + 4
    sta WorkHandle
    lda CallArguments + 6
    sta WorkHandle + 2
    jsr CheckArgument::CheckWorkHandle
    lda CallArguments + 8
    sta WorkHandle
    lda CallArguments + 10
    sta WorkHandle + 2
    jsr CheckArgument::CheckWorkHandle
    lda CallArguments
    sta MoveSize
    lda CallArguments + 2
    sta MoveSize + 2
    lda [CallArguments + 4]
    sta MoveTarget
    ldy #2
    lda [CallArguments + 4],y
    sta MoveTarget + 2
    ora MoveTarget
    beq NoBlock
    lda [CallArguments + 8]
    sta MoveSource
    lda [CallArguments + 8],y
    sta MoveSource + 2
    ora MoveSource
    beq NoBlock
    jsl MoveBytesVector

    ;; The end.
    Return:
    jml LeaveVector

    ;; A handle has no block.
    NoBlock:
    lda #MEMORY_ERROR_EMPTY
    sta CallError
    bra Return
.endproc

;; BlockMove: copies bytes from an address to another.
;; The stack has the source, the other address, then the count.
;; Out: A = 0, carry = clear
.proc CopyMemory
    jsl EnterVector
    lda CallArguments
    sta MoveSize
    lda CallArguments + 2
    sta MoveSize + 2
    lda CallArguments + 4
    sta MoveTarget
    lda CallArguments + 6
    sta MoveTarget + 2
    lda CallArguments + 8
    sta MoveSource
    lda CallArguments + 10
    sta MoveSource + 2
    jsl MoveBytesVector
    jml LeaveVector
.endproc
