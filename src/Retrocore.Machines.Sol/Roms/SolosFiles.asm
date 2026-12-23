; retrocore: style=strict
;; SOLOS's tape files by the byte, for Solos.asm.
;;
;; A program can have a file open on each recorder. Each has a <FileControl> and a buffer of 256 bytes. When a buffer is
;; empty or full, SOLOS reads or writes a whole tape block with the file's header, starting and stopping the recorder,
;; so a file on a tape is a run of blocks of the same name, and one of size 0 ends it.

;; Reading and writing tape files a byte at a time.
.scope Files

;; Opens a file. Whether it is for reading or writing depends on the first byte read or written.
;;
;; The header must stay where it is until the file is closed, and SOLOS changes its size and address.
;;
;; A file that is open already is meant to be an error, but this loses the return address: <FailDropTwo> takes two
;; pairs off the stack, and only the header is there. It returns, with carry set, to what is below on the program's
;; stack.
;; In: A = the file, 1 or 2, HL = the address of its <TapeHeader>
;; Out: carry = clear
;; Also: BOPEN (SOLSM78)
.proc Open
    push h
    call SelectFile
    jnz FailDropTwo

    mvi m,FILE_OPEN
    inx h
    mov m,a                         ; SelectFile's 0, for a closed file
    inx h
    mov m,a

    ; The second file's buffer is the page after the first's.
    lxi d,FileBuffers
    lda TapeUnit
    add d
    mov d,a

    ;; Stores the header's and the buffer's addresses.
    ;; Also: UBUF (SOLSM78)
    StoreAddresses:
    pop b
    ora a                           ; clears carry, which StorePairs keeps
    jmp StorePairs
.endproc

;; Returns an error to the program, first dropping two pairs from the stack.
;; Out: A = 0, carry = set
;; Entry:
;;   DropOne = drops one pair
;;   DropNone = drops none
;; Also: TERE2 (SOLSM78)
.proc FailDropTwo
    pop h

    ;; Drops one pair.
    ;; Also: TERE1 (SOLSM78)
    DropOne:
    pop d

    ;; Drops none.
    ;; Also: TERE0 (SOLSM78)
    DropNone:
    xra a
    stc
    ret
.endproc

;; Returns the end of the file to the program, first dropping a pair from the stack.
;; In: A = 0
;; Out: A = $FF, carry = set, negative = set
;; Also: EOFER (SOLSM78)
.proc EndOfFile
    dcr a
    stc
    pop d
    ret
.endproc

;; Closes a file. One that isn't being read is taken to be written, even if nothing was: what is left in its buffer is
;; written as a last, shorter block, and then a block of size 0 for the end.
;; In: A = the file, 1 or 2
;; Out: carry = set when the file is not open
;; Also: PCLOS (SOLSM78)
.proc Close
    call SelectFile
    rz
    ora a                           ; clears carry
    inr a
    .assert <(FILE_READING + 1) = 0, "Only a file being read gives 0."
    mvi m,0
    rz

    ; Writes what is left, if anything, with its true size.
    inx h
    inx h
    mov a,m
    mov a,m                         ; again: the listing has it twice, to no effect
    call LoadPairs
    push b
    lxi h,TapeHeader::SIZE
    dad b
    ora a
    jz WriteEnd
    push h
    mov m,a
    inx h
    mvi m,0
    inx h
    mov m,e
    inx h
    mov m,d
    mov h,b
    mov l,c
    call Tape::WriteFileBlock
    pop h

    ;; Writes the block of size 0.
    ;; Also: EOFW (SOLSM78)
    WriteEnd:
    xra a
    mov m,a
    inx h
    mov m,a
    pop h
    jmp Tape::WriteFileBlock
.endproc

;; Finds a file's <FileControl>, and makes its recorder the one in use.
;; In: A = the file, 1 or 2
;; Out: HL = the <FileControl>, A = its access, zero = set when the file is not open, carry = set
;; Keeps: B, C, D, E
;; Also: LFCB (SOLSM78)
.proc SelectFile
    lxi h,File1Control
    rar                             ; bit 1 is 0 for 1, and 1 for 2
    ani 1
    sta TapeUnit
    jz Found
    lxi h,File2Control

    ;; Gets the access.
    ;; Also: LFCB1 (SOLSM78)
    Found:
    mov a,m
    ora a
    stc
    ret
.endproc

;; Reads the next byte of a file, and a block from the tape when its buffer is empty.
;;
;; SOLOS doesn't check a block's size: one over 256 bytes, such as a file from the SAVE command, runs past the buffer.
;; In: A = the file, 1 or 2
;; Out: A = the byte, carry = set on an error (the file isn't open or is being written, the tape can't be read, or MODE
;;   was pressed) or at the end of the file, negative = set with carry at the end
;; Also: RTBYT (SOLSM78)
.proc ReadByte
    call SelectFile
    rz
    inr a
    .assert <(FILE_WRITING + 1) = $FF, "Only a file being written gives a negative number."
    jm FailDropTwo::DropNone
    mvi m,FILE_READING

    inx h
    mov a,m
    push h
    inx h
    call LoadPairs
    pop h
    ora a
    jnz TakeByte

    ;; Reads a block into the buffer. HL is the address of REMAINING, and DE of the buffer.
    ;; Also: RDNBLK (SOLSM78)
    NextBlock:
    push d
    push h
    inx h
    call PrepareHeader
    call Tape::ReadFileBlock
    jc FailDropTwo
    pop h
    mov a,e
    ora d
    jz EndOfFile
    mov m,e                         ; 0 for 256
    inx h
    mvi m,0
    dcx h
    mov a,e
    pop d

    ;; Takes a byte. A is how many are left, HL the address of REMAINING, and DE the buffer.
    ;; Also: GTBYT (SOLSM78)
    TakeByte:
    dcr a
    mov m,a
    inx h
    mov a,m
    inr m
    add e
    mov e,a
    jnc SamePage
    inr d

    ;; Gets the byte.
    ;; Also: RT1 (SOLSM78)
    SamePage:
    ldax d
    ora a                           ; clears carry
    ret
.endproc

;; Writes the next byte of a file into its buffer, and the buffer to the tape when it is full.
;; In: A = the file, 1 or 2, B = the byte
;; Out: carry = set when the file isn't open or is being read
;; Also: WTBYT (SOLSM78)
.proc WriteByte
    call SelectFile
    rz
    inr a
    .assert <(FILE_READING + 1) = 0, "Only a file being read gives 0."
    rz                              ; INR keeps SelectFile's carry
    mvi m,FILE_WRITING

    inx h
    inx h
    mov a,b
    push psw
    push h
    call LoadPairs
    pop h
    mov a,m
    add e
    mov e,a
    jnc SamePage
    inr d

    ;; Stores the byte.
    ;; Also: WT1 (SOLSM78)
    SamePage:
    pop psw
    stax d
    ora a                           ; clears carry
    inr m
    rnz

    ; The position has come around to 0, so 256 bytes are waiting.
    call PrepareHeader
    jmp Tape::WriteFileBlock
.endproc

;; Puts the buffer's address, and a size of 256, in a file's header.
;; In: HL = the address of the file's <FileControl::POSITION>
;; Out: HL = the header's address, DE = the buffer's
;; Keeps: A
;; Also: PHEAD (SOLSM78)
.proc PrepareHeader
    call LoadPairs
    push b
    lxi h,TapeHeader::SIZE - 1      ; StorePairs starts at the next byte
    dad b
    lxi b,256
    call StorePairs
    pop h
    ret
.endproc

;; Stores BC and then DE in the four bytes after HL.
;; In: HL = the byte before them, BC = the first pair, DE = the second
;; Out: HL = the last of them
;; Keeps: A, B, C, D, E
;; Also: PSTOR (SOLSM78)
.proc StorePairs
    inx h
    mov m,c
    inx h
    mov m,b
    inx h
    mov m,e
    inx h
    mov m,d
    ret
.endproc

;; Loads BC and then DE from the four bytes after HL: from a <FileControl::POSITION>, the header's and the buffer's
;; addresses.
;; In: HL = the byte before them
;; Out: BC = the first pair, DE = the second, HL = the last of the bytes
;; Keeps: A
;; Also: PLOAD (SOLSM78)
.proc LoadPairs
    inx h
    mov c,m
    inx h
    mov b,m
    inx h
    mov e,m
    inx h
    mov d,m
    ret
.endproc

.endscope
