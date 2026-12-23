; retrocore: style=strict
;; The FIF firmware's CRCs, <READ_RAW>, and the end of every command that worked, for Fifware.asm.

;; The value a CRC starts with.
CRC_PRESET = $FFFF

;; Computes the CRC of some bytes.
;; In: C = how many, DE = the first one's address
;; Out: HL = the CRC, H to be written first, C = 0, DE = the address after the last
;; Keeps: B
;; Also: CRCC (FDS77)
.proc ComputeCrc
    lxi h,CRC_PRESET

    ; Adds a byte.
    NextByte:
    ldax d
    call AddToCrc
    inx d
    dcr c
    jnz NextByte
    ret
.endproc

;; Adds a byte to a CRC, the CCITT's X^16 + X^12 + X^5 + 1.
;; In: A = the byte, HL = the CRC
;; Out: HL = the new CRC
;; Keeps: B, C, D, E
;; Also: CRC1 (FDS77)
.proc AddToCrc
    push b
    push d
    xra h

    ; B is that sum, X, and C is X with its low 4 bits summed into the high 4 and the high into the low.
    mov b,a
    rlc
    rlc
    rlc
    rlc
    xra b
    mov c,a

    ; E is twice the high 4 bits of that plus the rest, and the carry goes on into H. Then X's high 4 bits come off L.
    ani $F0
    mov d,a
    add c
    mov e,a
    mov a,d
    aci 0
    xra l
    mov h,a
    mov a,b
    ani $F0
    mov b,a
    xra e
    mov l,a
    mov a,b
    rrc
    rrc
    rrc
    xra h
    mov h,a
    pop d
    pop b
    ret
.endproc

;; Runs <READ_RAW>: waits for the index and then the delay, reads 64 bytes with their clocks, and sends them.
;; Also: RALL (FDS77)
.proc ReadRaw
    mvi c,64
    mvi a,CLEAR_INDEX
    sta DiskControl
    lxi sp,DataTop + 1
    ei

    ;; Waits for the index.
    ;; Also: RAL1 (FDS77)
    WaitIndex:
    lda DriveStatus
    ani AT_INDEX
    jz WaitIndex

    lda Sector
    cpi 0
    jz Synchronize
    mov d,a

    ; Waits a ms.
    WaitDelay:
    call Delay1Ms
    dcr d
    jnz WaitDelay

    ;; Synchronizes for 15.5 us.
    ;; Also: RAL2 (FDS77)
    Synchronize:
    mvi a,SYNCHRONIZE
    sta DiskControl
    sub a
    adi 0
    adi 0
    sta DiskControl

    ;; Reads a byte and its clocks.
    ;; Also: RAL4 (FDS77)
    NextByte:
    lhld DiskData
    push h
    dcr c
    jnz NextByte
    ; Falls into SendBuffer.
.endproc

;; Copies the 128 bytes from <DataTop> down to the computer's buffer, and ends the command.
;; Also: RAL7 (FDS77)
.proc SendBuffer
    lhld Buffer
    call OpenWindow
    lxi d,DataTop
    mvi c,SECTOR_BYTES

    ;; Copies a byte.
    ;; Also: RAL5 (FDS77)
    NextByte:
    ldax d
    dcx d
    mov m,a
    inx h
    dcr c
    jnz NextByte
    ; Falls into Succeed.
.endproc

;; Ends a command that worked: makes the string's status <SUCCESS>, asks for the interrupt and goes back to <Scan>, with
;; the head left down.
;; Also: RAL6 (FDS77)
.proc Succeed
    lhld StatusAddress
    call OpenWindow
    di
    inr m                           ; from 0
    mvi a,INTERRUPT_COMPUTER
    sta DiskControl
    sta ControlLatch
    lxi sp,StackTop
    jmp Scan
.endproc
