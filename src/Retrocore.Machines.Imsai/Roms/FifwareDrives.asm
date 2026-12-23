; retrocore: style=strict
;; The FIF firmware's drives: choosing, testing and stepping them and loading the head, and its delays, for Fifware.asm.

;; The drives. Each has a byte from <Drive0Track> on, with its track and <PROTECTED>.
.scope Drives

;; Takes the first drive of those left in B.
;; In: B = a bit for each drive in the low 4
;; Out: zero = set when none was left, B = the drives without it, HL = its byte's address
;; Keeps: C, D, E
;; Also: DRAD (FDS77)
.proc Next
    mvi a,ALL_DRIVES
    ana b
    rz

    mvi a,1
    lxi h,Drive0Track
    ana b
    jnz Found
    mvi a,2
    inx h
    ana b
    jnz Found
    mvi a,4
    inx h
    ana b
    jnz Found
    mvi a,8
    inx h

    ;; Takes it from B, and clears the zero flag.
    ;; Also: DRA1 (FDS77)
    Found:
    sta NextDrive
    cma
    ana b
    mov b,a
    inr a
    ret
.endproc

;; Selects the drive <Next> took and sees if it is ready. One that is, and is marked <TRACK_UNKNOWN>, has its head moved
;; to track 0 first. One that isn't is marked, as its disk may be changed.
;; In: HL = the drive's byte
;; Out: zero = set when the drive is ready, but clear when its head doesn't leave track 0; <CurrentDrive> has the select
;;   bit of a drive that is ready, with either
;; Keeps: B, C, E, H, L
;; Also: DRDY (FDS77)
.proc Test
    mvi a,1
    sta TestingDrive

    ; A drive already selected with its head down keeps it down.
    lda NextDrive
    mov d,a
    lda CurrentDrive
    sub d
    jnz Select
    lda HeadState
    ora a
    jnz Ready

    ;; Selects the drive, with the head up.
    ;; Also: DRD6 (FDS77)
    Select:
    sub a
    sta HeadState
    lda NextDrive
    sta DriveControl

    ;; Lets the FIB interrupt, if the drive isn't ready, after the SUB. <Interrupt> returns with A not 0.
    ;; Also: DRD5 (FDS77)
    Ready:
    ei
    sub a
    di
    ora a
    jnz NotReady                    ; retrocore: ignore=never-taken -- the interrupt changes A

    lda NextDrive
    sta CurrentDrive
    mov a,m
    ani TRACK_BITS
    cpi TRACK_UNKNOWN
    jnz Done

    ; Steps in off track 0, if the head seems to be there, and must then see that it isn't.
    lda DriveStatus
    ani AT_TRACK_0
    cnz StepIn
    lda DriveStatus
    ani AT_TRACK_0
    rnz

    ; Steps out until it is.
    mvi d,TRACKS

    ;; Steps out once more.
    ;; Also: DRD3 (FDS77)
    FindTrack0:
    call StepOut
    lda DriveStatus
    ani AT_TRACK_0
    jnz AtTrack0
    dcr d
    jnz FindTrack0
    inr d
    ret

    ;; Sets the drive's track to 0.
    ;; Also: DRD4 (FDS77)
    AtTrack0:
    mvi a,PROTECTED
    ana m
    mov m,a

    ;; Returns with the zero flag set.
    ;; Also: DRD2 (FDS77)
    Done:
    sub a
    ret

    ;; Marks the drive, and returns with the zero flag clear.
    ;; Also: DRD1 (FDS77)
    NotReady:
    sub a
    sta HeadState
    mvi a,PROTECTED
    ana m
    adi TRACK_UNKNOWN
    mov m,a
    ret
.endproc

;; Steps the head in, away from track 0, and waits 12 ms.
;; Out: D = 0
;; Keeps: B, C, E, H, L
;; Also: STIN (FDS77)
.proc StepIn
    sub a
    jmp StepOut::Step
.endproc

;; Steps the head out, toward track 0, and waits 12 ms.
;;
;; <Test> counts its steps in D, which this leaves 0. The count's next value is then never 0, so a head that never finds
;; track 0 is stepped forever.
;; Out: D = 0
;; Keeps: B, C, E, H, L
;; Also: STOU (FDS77)
.proc StepOut
    mvi a,STEP_OUT

    ;; Steps the way A says.
    Step:
    sta DiskControl
    adi STEP
    sta DiskControl
    ani STEP_OUT
    adi 0
    sta DiskControl
    mvi d,6

    ;; Waits 2 of the 12 ms.
    ;; Also: STO1 (FDS77)
    Wait:
    call Delay2Ms
    dcr d
    jnz Wait
    ret
.endproc

;; Loads the current drive's head, with <ABOVE_TRACK_43> set as its track needs.
;; In: HL = the drive's byte
;; Keeps: B, D, E, H, L
;; Also: LDHD (FDS77)
.proc LoadHead
    mov a,m
    ani TRACK_BITS
    cpi FIRST_INNER_TRACK
    cmc

    ; The carry goes in above the head's bit, and both go down to their places.
    mvi a,HEAD_LOAD << 3
    rar
    rrc
    rrc
    mov c,a
    lda CurrentDrive
    add c
    sta DriveControl
    mvi a,HEAD_DOWN
    sta HeadState
    ret
.endproc
.endscope

;; Waits 2 ms.
;; Keeps: B, C, D, E, H, L
;; Also: TMLD (FDS77)
.proc Delay2Ms
    call Delay1Ms
    call Delay1Ms
    ret
.endproc

;; Waits about 1 ms, 1,999 states of the 2 MHz clock with the call and the return.
;; Keeps: B, C, D, E, H, L
;; Also: MLDL (FDS77)
.proc Delay1Ms
    mvi a,131

    ; Takes 15 states.
    Wait:
    dcr a
    jnz Wait
    ret
.endproc

;; Copies bytes, upward.
;; In: C = how many, or 0 for 256, DE = from, HL = to
;; Out: A = the last byte, C = 0, DE = the address after the last read, HL = the address after the last written
;; Keeps: B
;; Also: DMOV (FDS77)
.proc Copy
    ldax d
    mov m,a
    inx d
    inx h
    dcr c
    jnz Copy
    ret
.endproc

;; Turns <ComputerMemory> to the half with an address in it, and makes the address the IFM's. As it stores in
;; <DiskControl>, it also withdraws the interrupt and ends a write.
;; In: HL = an address in the computer's memory
;; Out: HL = the address in <ComputerMemory>
;; Keeps: B, C, D, E
;; Also: FADD (FDS77)
.proc OpenWindow
    mov a,h
    ani WINDOW
    rrc
    rrc
    sta DiskControl
    mov a,h
    ori WINDOW
    mov h,a
    ret
.endproc
