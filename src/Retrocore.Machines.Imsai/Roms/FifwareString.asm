; retrocore: style=strict
;; The FIF firmware's command strings: checking one, moving the head and running its command, for Fifware.asm.
;;
;; A string has the command and drive, the status, a zero, the track, and then what the command needs: the sector or
;; <READ_RAW>'s delay, the buffer's address, and a zero and the ID fields' track.

;; Runs the command string a pointer gives.
;; In: B = the command, with the pointer's number in the low 4 bits
;; Also: ACT1 (FDS77)
.proc RunString
    call PointerAddress
    mov c,m
    inx h
    mov h,m
    mov l,c
    inx h
    shld StatusAddress
    dcx h
    call OpenWindow

    ; The status must be 0, and so must the track's high byte.
    mvi c,BAD_STRING
    mov b,m
    inx h
    mvi a,0
    add m
    jnz Fail
    inx h
    add m
    jnz FailAdding::Four

    ; One drive, no more.
    inx h
    xchg
    call Drives::Next
    jz FailAdding::One
    call Drives::Next
    jnz FailAdding::Two

    ldax d
    inx d
    cpi TRACKS
    jnc FailAdding::Four
    sta Track
    sta IdTrack

    ; The command. One from OTHER_TRACK on is made the same as the one it does the work of. The manual has 11 delete a
    ; sector as 5 does, but the check stops at 10.
    mov a,b
    ani $F0
    jz RawString
    cpi OTHER_TRACK + VERIFY_SECTOR + 1
    jnc FailAdding::Three
    cpi OTHER_TRACK
    jc StoreFunction
    adi -OTHER_TRACK & $FF
    jz FailAdding::Three

    ; Keeps the command.
    StoreFunction:
    sta Function
    cpi FORMAT_TRACK
    jz StringRead

    ldax d
    inx d
    ora a
    jz FailAdding::Five
    cpi SECTORS + 1
    jnc FailAdding::Five
    sta Sector
    lda Function
    cpi READ_SECTOR + 1
    jnc StringRead

    ;; Takes the buffer's address.
    ;; Also: ACT7 (FDS77)
    TakeBuffer:
    ldax d
    sta Buffer
    inx d
    ldax d
    inx d
    sta Buffer + 1

    ;; Takes the ID fields' track, if the command has one.
    ;; Also: ACT6 (FDS77)
    StringRead:
    mov a,b
    cpi OTHER_TRACK + $0F
    jc TestDrive
    ldax d
    ora a
    jnz FailAdding
    inx d
    ldax d
    cpi TRACKS
    jnc FailAdding
    sta IdTrack

    ;; Tests the drive, and whether it may be written if the command writes. Those with bit 4 set do.
    ;; Also: ACTQ (FDS77)
    TestDrive:
    mvi c,NOT_READY
    call Drives::Test
    jnz Fail
    mov a,b
    ani WRITE_SECTOR
    jz BeginTries
    lda DriveStatus
    rar
    jnc FailAdding::One
    mov a,m
    ral
    jc FailAdding::Two

    ;; From here a drive that isn't ready is an error.
    ;; Also: ACT8 (FDS77)
    BeginTries:
    sub a
    sta Tries
    sta TestingDrive
    ; Falls into Seek.
.endproc

;; Moves the head to <Track>, with the head up but for the last step when it steps out, and loads it.
;; In: HL = the drive's byte
;; Also: ACTD (FDS77)
.proc Seek
    ; D is the track it is on, and its byte gets the new one.
    mov a,m
    ani TRACK_BITS
    mov d,a
    mov a,m
    ani PROTECTED
    mov m,a
    lda Track
    add m
    mov m,a

    ; D is how far, and E the way.
    lda Track
    sub d
    mvi e,0
    mov d,a
    jz OnTrack
    jp RaiseHead + 1
    mvi e,STEP_OUT
    sub a
    sub d
    mov d,a
    lda CurrentDrive

    ; Raises the head. The jump for stepping in lands on the store's operand, whose bytes run as DCR B and MOV B,B: they
    ; do nothing that matters, as B isn't used again.
    RaiseHead:
    sta DriveControl
    nop
    nop

    ;; Loads the head as the last step starts.
    ;; Also: ACT9 (FDS77)
    LastStep:
    dcr d

    ; Steps the head.
    NextStep:
    cz Drives::LoadHead
    mov a,e
    sta DiskControl
    adi STEP
    sta DiskControl
    ani STEP_OUT
    adi 0
    sta DiskControl

    ;; Waits 6 ms for a step, or for the head to come down, and 10 ms more when no steps are left.
    ;; Also: ACTP (FDS77)
    WaitStep:
    ei
    call Delay2Ms
    call Delay2Ms
    call Delay2Ms
    dcr d
    jp NextStep
    mvi d,5

    ; Waits for the head.
    WaitHead:
    call Delay2Ms
    dcr d
    jnz WaitHead
    ; Falls into RunFunction.
.endproc

;; Jumps to the command's routine in <Functions>, with the head on its track and loaded.
;; Also: ACTB (FDS77)
.proc RunFunction
    di
    lda Function
    lxi h,Functions
    rrc
    rrc
    rrc
    rrc
    ani 7

    ;; Goes on to the entry A says.
    ;; Also: ACTA (FDS77)
    Next:
    jnz Skip
    pchl

    ; Passes an entry.
    Skip:
    inx h
    inx h
    inx h
    dcr a
    jmp Next
.endproc

;; A jump for each command.
;; Also: JMPT (FDS77)
Functions:
    jmp ReadRaw
    jmp WriteSector
    jmp ReadSector
    jmp FormatTrack
    jmp ReadSector                  ; VERIFY_SECTOR, which stops before the data goes to the computer
    jmp DeleteSector

;; Ends a command as <Fail> does, with a code some way past C.
;; In: C = the first code
;; Entry:
;;   Four = adds 4 to it, not 7
;;   Five = adds 5
;;   Three = adds 3
;;   Two = adds 2
;;   One = adds 1
.proc FailAdding
    inr c
    inr c

    Five:
    inr c

    Four:
    inr c

    Three:
    inr c

    Two:
    inr c

    One:
    inr c
    ; Falls into Fail.
.endproc

;; Ends a command with an error, from anywhere: stores its code in the string, takes the head up, asks for the
;; interrupt and goes back to <Scan>.
;; In: C = the code
;; Also: AERX (FDS77)
.proc Fail
    lhld StatusAddress
    call OpenWindow
    mov m,c

    di
    sub a
    sta DriveControl
    sta HeadState
    mvi a,INTERRUPT_COMPUTER
    sta DiskControl
    sta ControlLatch
    lxi sp,StackTop
    jmp Scan
.endproc

;; Takes the rest of a <READ_RAW> string, whose delay goes where the other commands have a sector.
;; In: A = <READ_RAW>, DE = the next byte's address
;; Also: RDAL (FDS77)
.proc RawString
    sta Function
    ldax d
    inx d
    sta Sector
    jmp RunString::TakeBuffer
.endproc

;; Loads the head if it is up, with the head on its track.
;; In: D = 0, HL = the drive's byte
;; Also: TSTH (FDS77)
.proc OnTrack
    lda HeadState
    ora a
    mvi a,HEAD_DOWN
    sta HeadState
    jnz RunFunction
    call Drives::LoadHead
    jmp Seek::WaitStep
.endproc
