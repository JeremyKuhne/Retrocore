; retrocore: style=strict
;; SOLOS's tape blocks, for Solos.asm.
;;
;; A block on the tape is 50 zeros and a 1; the 16 bytes of its <TapeHeader> and their checksum; and the data in runs of
;; 256 bytes, the last one shorter, each with its checksum. <Tape::AddToChecksum> has the checksum's arithmetic, which
;; the listing calls a CRC though it isn't one.

;; Reading and writing tape blocks.
.scope Tape

;; Reads a block for a file: <ReadBlock>, from the recorder <TapeUnit> names, at <TapeSpeed>.
;; In: HL = the address of a <TapeHeader> with the name, DE = where to put the data
;; Out: DE = the block's size, or as it was when no block was found, carry = set on an error or when MODE was pressed
;; Also: RFBLK (SOLSM78)
.proc ReadFileBlock
    call FileSettings
    ; Falls into ReadBlock.
.endproc

;; Finds a block on a tape by the name in a header, and reads it into memory. The header on the tape is left in
;; <FileHeader>, and the recorders stopped.
;; In: A = the recorder's motor and the speed, for <TapeControl>, HL = the address of a <TapeHeader> with the name, DE =
;;   where to put the data, or 0 for the address in the tape's header
;; Out: DE = the block's size, or as it was when no block was found, carry = set on an error or when MODE was pressed
;; Also: RTAPE (SOLSM78)
.proc ReadBlock
    push d
    mvi b,3
    call StartMotor
    in TapeData                     ; clears what was waiting

    ;; Reads headers until one has a good checksum and the name.
    ;; Also: PTAP1 (SOLSM78)
    NextHeader:
    push h
    call ReadHeader
    pop h
    jc Fail
    jnz NextHeader
    push h
    lxi d,FileHeader
    call CompareNames
    pop h
    jnz NextHeader

    ; Takes the tape's address if the caller gave none.
    pop d
    mov a,d
    ora e
    lhld FileSize
    xchg
    jnz ReadData
    lhld FileAddress

    ;; Reads DE bytes to HL, keeping the size to return.
    ;; Also: RTAP (SOLSM78)
    ReadData:
    push d

    ;; Reads the next run of bytes.
    ;; Also: RTAP2 (SOLSM78)
    NextRun:
    call NextRunLength
    jz Stop::Now
    call ReadChecked
    jc Fail
    jz NextRun

    ;; Stops the recorders and returns an error.
    ;; Also: TERR (SOLSM78)
    Fail:
    xra a
    stc
    jmp Stop::Store
.endproc

;; Stops the recorders a second or so after the last byte written, so that it reaches the tape.
;;
;; The DE to return is on the stack, above the return address.
;; Out: DE = that pair, carry = clear
;; Entry:
;;   Now = stops them at once
;;   Store = writes A, which is 0, to <TapeControl>, and returns carry as it is
;; Also: TOFF (SOLSM78)
.proc Stop
    mvi b,1
    call Delay

    ;; Clears carry.
    ;; Also: RTOFF (SOLSM78)
    Now:
    xra a

    ;; Stops the recorders.
    ;; Also: RTOF1 (SOLSM78)
    Store:
    out TapeControl
    pop d
    ret
.endproc

;; Takes the next run of bytes, up to 256, from the count of those left.
;; In: DE = the count
;; Out: B = the run's length, 0 for 256, DE = what is left after it, zero = set when there was nothing left
;; Keeps: C, H, L
;; Also: DCRCT (SOLSM78)
.proc NextRunLength
    xra a
    mov b,a
    ora d
    jnz FullRun
    ora e
    rz
    mov b,e
    mov e,d                         ; D is 0
    ret

    ;; Takes 256 from the count.
    ;; Also: DCRC2 (SOLSM78)
    FullRun:
    dcr d
    ora a                           ; D as it was, so zero is clear
    ret
.endproc

;; Reads the next header from the tape into <FileHeader>. It comes after at least ten zeros and a 1. As in
;; <ReadChecked>, carry says nothing about the checksum's own byte.
;; Out: carry = set on an error or when MODE was pressed, zero = set when the checksum is right or ignored
;; Also: RHEAD (SOLSM78)
.proc ReadHeader
    mvi b,10

    ;; Waits for ten zeros in a row.
    ;; Also: RHEA1 (SOLSM78)
    NextZero:
    call WaitForByte
    rc
    in TapeData                     ; an error in the byte doesn't matter here
    ora a
    jnz ReadHeader
    dcr b
    jnz NextZero

    ;; Goes past the rest of the zeros, to the 1.
    ;; Also: SOHL (SOLSM78)
    FindStart:
    call ReadByte
    rc
    cpi 1
    jc FindStart
    jnz ReadHeader

    lxi h,FileHeader
    mvi b,HEADER_LENGTH
    ; Falls into ReadChecked.
.endproc

;; Reads bytes from the tape, and their checksum.
;;
;; An error in the checksum's own byte is lost, and so is MODE pressed while waiting for it, which counts as a checksum
;; of 0: comparing the checksums clears carry.
;; In: HL = where to put them, B = how many, 0 for 256
;; Out: HL = the address after them, carry = set on an error or when MODE was pressed, zero = set when the checksum is
;;   right or ignored
;; Keeps: D, E
;; Also: RHED1 (SOLSM78)
.proc ReadChecked
    mvi c,0

    ;; Reads a byte.
    ;; Also: RHED2 (SOLSM78)
    NextByte:
    call ReadByte
    rc
    mov m,a
    inx h
    call AddToChecksum
    dcr b
    jnz NextByte

    call ReadByte
    xra c                           ; clears carry, whatever ReadByte said
    rz
    lda IgnoreChecksums
    inr a                           ; 0 for $FF
    ret
.endproc

;; Waits for a byte from the tape, or until MODE is pressed.
;; Out: carry = set when MODE was pressed
;; Keeps: B, C, D, E, H, L
;; Also: STAT (SOLSM78)
.proc WaitForByte
    in TapeControl
    ani TAPE_RECEIVED
    rnz
    call CharacterIn
    jz WaitForByte
    ani CHARACTER_MASK
    jnz WaitForByte
    stc
    ret
.endproc

;; Reads a byte from the tape.
;; Out: A = the byte, carry = set on an error in it or when MODE was pressed
;; Keeps: B, C, D, E, H, L
;; Also: TAPIN (SOLSM78)
.proc ReadByte
    call WaitForByte
    rc

    ;; Takes the byte, and what the hardware says about it.
    ;; Also: TREDY (SOLSM78)
    Take:
    in TapeControl
    ani TAPE_FRAMING_ERROR + TAPE_OVERRUN
    in TapeData                     ; keeps the flags
    rz
    stc
    ret
.endproc

;; Writes a block for a file: <WriteBlock>, to the recorder <TapeUnit> names, at <TapeSpeed>.
;; In: HL = the address of the <TapeHeader>
;; Out: carry = clear
;; Also: WFBLK (SOLSM78)
.proc WriteFileBlock
    call FileSettings
    ; Falls into WriteBlock.
.endproc

;; Writes a header and the memory it describes to a tape, and stops the recorders.
;; In: A = the recorder's motor and the speed, for <TapeControl>, HL = the address of the <TapeHeader>
;; Out: carry = clear
;; Also: WTAPE (SOLSM78)
.proc WriteBlock
    push h
    call WriteHeader
    pop h

    lxi d,TapeHeader::SIZE
    dad d
    mov e,m
    inx h
    mov d,m
    inx h
    mov a,m
    inx h
    mov h,m
    mov l,a
    ; Falls into WriteData.
.endproc

;; Writes a block's data to the tape after its header, and stops the recorders.
;; In: HL = the data's address, DE = its size
;; Out: carry = clear
;; Also: WRLO1 (SOLSM78)
.proc WriteData
    push h                          ; for Stop to take off the stack

    ;; Writes the next run of bytes.
    ;; Also: WTAP2 (SOLSM78)
    NextRun:
    call NextRunLength
    jz Stop
    call WriteChecked
    jmp NextRun
.endproc

;; Writes a byte to the tape, once the last one has gone, and adds it to the checksum.
;; In: A = the byte, C = the checksum
;; Out: A = the new checksum, C = the new checksum
;; Keeps: B, D, E, H, L
;; Also: WRTAP (SOLSM78)
.proc WriteByte
    push psw

    ;; Waits until the tape can take a byte.
    ;; Also: WRWAT (SOLSM78)
    Wait:
    in TapeControl
    ani TAPE_SEND_READY
    jz Wait
    pop psw
    out TapeData
    ; Falls into AddToChecksum.
.endproc

;; Adds a byte to a checksum: the new one is the complement of the byte less the old one.
;; In: A = the byte, C = the checksum
;; Out: A = the new checksum, C = the new checksum
;; Keeps: B, D, E, H, L
;; Also: DOCRC (SOLSM78)
.proc AddToChecksum
    sub c
    mov c,a

    ; $FF less C, by way of a 0.
    xra c
    cma
    sub c
    mov c,a
    ret
.endproc

;; Starts a recorder, and writes a header: 50 zeros, a 1, the header and its checksum.
;; In: A = the recorder's motor and the speed, for <TapeControl>, HL = the address of the <TapeHeader>
;; Also: WHEAD (SOLSM78)
.proc WriteHeader
    call StartForWriting
    mvi d,50

    ;; Writes a zero.
    ;; Also: NULOP (SOLSM78)
    NextZero:
    xra a
    call WriteByte
    dcr d
    jnz NextZero

    mvi a,1
    call WriteByte
    mvi b,HEADER_LENGTH
    ; Falls into WriteChecked.
.endproc

;; Writes bytes to the tape, and their checksum.
;; In: HL = the bytes, B = how many, 0 for 256
;; Out: HL = the address after them
;; Keeps: D, E
;; Also: WTBL (SOLSM78)
.proc WriteChecked
    mvi c,0

    ;; Writes a byte.
    ;; Also: WLOOP (SOLSM78)
    NextByte:
    mov a,m
    call WriteByte
    dcr b
    inx h
    jnz NextByte
    mov a,c
    jmp WriteByte
.endproc

;; Compares the names in two headers.
;; In: DE = one header, HL = the other
;; Out: zero = set when they are the same
;; Keeps: C
;; Also: DHCMP (SOLSM78)
.proc CompareNames
    mvi b,NAME_LENGTH

    ;; Compares a character.
    ;; Also: DHLOP (SOLSM78)
    NextCharacter:
    ldax d
    cmp m
    rnz
    dcr b
    rz
    inx h
    inx d
    jmp NextCharacter
.endproc

;; Puts the recorder and speed for files together, for <TapeControl>.
;; Out: A = the recorder's motor and the speed
;; Keeps: B, C, D, E, H, L
;; Also: GTUNT (SOLSM78)
.proc FileSettings
    lda TapeUnit
    ora a
    lda TapeSpeed
    jnz Recorder2
    .assert TAPE_1 = TAPE_2 * 2, "Recorder 1's motor bit is recorder 2's added twice."
    adi TAPE_2

    ;; Adds recorder 2's motor bit, which makes recorder 1's when it is the second time.
    ;; Also: GTUN2 (SOLSM78)
    Recorder2:
    adi TAPE_2
    ret
.endproc

;; Starts a recorder to write, and waits a little longer than to read, so that a read finds the start of the block.
;; In: A = the recorder's motor and the speed, for <TapeControl>
;; Keeps: C, H, L
;; Also: WTON (SOLSM78)
.proc StartForWriting
    mvi b,4
    ; Falls into StartMotor.
.endproc

;; Starts a recorder, and waits for its tape to reach its speed.
;; In: A = the recorder's motor and the speed, for <TapeControl>, B = how long to wait, as in <Delay>
;; Keeps: C, H, L
;; Also: TON (SOLSM78)
.proc StartMotor
    out TapeControl
    ; Falls into Delay.
.endproc

;; Waits for about a second for each count in B: 0.96 seconds at the Sol's standard 2.045 MHz, with the wait state the
;; Sol adds to each access to this ROM.
;; In: B = the count
;; Keeps: C, H, L
;; Also: DELAY (SOLSM78)
.proc Delay
    lxi d,0

    ;; Counts DE down through all its values, 24 cycles for each and 6 wait states.
    ;; Also: DLOP1 (SOLSM78)
    Count:
    dcx d
    mov a,d
    ora e
    jnz Count
    dcr b
    jnz Delay
    ret
.endproc

.endscope
