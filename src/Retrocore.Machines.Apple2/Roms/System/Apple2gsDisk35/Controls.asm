; retrocore: style=strict
;; Control, Init and `Write` with tags ($5C28-$5DAE); ROM 03 has `Read` with tags here too.

;; SmartPort's Control: does what <ControlCode> asks for, through <ControlRoutines>.
;; In: BufferPointer = the control list
.proc ControlCommand
    lda ControlCode
    cmp #CONTROL_CODES
    bcc Dispatch

    ;; Ends with the error for a code that the drive does not have.
    BadCode:
    lda #ERROR_BAD_CONTROL
    brl SetError

    ;; Goes to the routine, whose address less 1 is on the stack.
    Dispatch:
    asl a
    tax
    lda l:FIRMWARE_BANK + ControlRoutines + 1,x
    pha
    lda l:FIRMWARE_BANK + ControlRoutines,x
    pha
    rts
.endproc

;; The control codes' routines, less 1.
ControlRoutines:
    .word ResetDevice - 1, NoControl - 1, NoControl - 1, NoControl - 1
    .word EjectControl - 1, SetHook - 1, ResetHook - 1, SetMark - 1
    .word ResetMark - 1, SetSides - 1, SetInterleave - 1
.assert * - ControlRoutines = CONTROL_CODES * 2, "There are 11 control codes."

;; Control codes 1 to 3, which the drive does not have.
.proc NoControl
    jmp ControlCommand::BadCode
.endproc

;; Control code 0: the format, the hooks and the marks go back to what they are at the start.
.proc ResetDevice
    jsr ResetFormat
    jsr ResetHooks
    jmp ResetMarks
.endproc

;; Another jump to the error, and a return. Nothing uses them.
.proc UnusedControl
    jmp ControlCommand::BadCode
    rts
.endproc

;; Control code 4: ejects the disk. The control list is not read.
.proc EjectControl
.if ROM_VERSION = 3
    ldx a:Drive
    jsr CheckDriveState
    jsr Eject
    rts
.else
    jmp Eject
.endif
.endproc

.if ROM_VERSION = 3
;; SmartPort's Init: gives <Unit> to the first drive that waits for one.
;; Out: ErrorCode = <INIT_LAST> when no drive took the unit, as the SmartPort bus's devices answer
.proc Initialize
    lda a:DrivesWithoutUnit
    beq Last
    ldy #0

    ;; Looks at a drive.
    NextDrive:
    lda a:DriveUnits,y
    beq DriveDone
    cmp #DRIVE_WITHOUT_UNIT
    bcs Take

    ;; The next drive.
    DriveDone:
    iny
    cpy #DRIVES
    bcc NextDrive

    ;; No drive takes the unit.
    Last:
    lda #INIT_LAST
    sta a:ErrorCode
    rts

    ;; The drive takes it.
    Take:
    lda Unit
    sta a:DriveUnits,y
    dec a:DrivesWithoutUnit
    rts
.endproc

;; SmartPort's `Read`: a block with its 12 tag bytes before its 512.
;; In: Parameters = the count of bytes, <TAGGED_BLOCK_SIZE>, then the block's number
;; Its results are <ReadBlockCommand>'s, or <CheckTagged>'s error.
.proc ReadTagged
    jsr CheckTagged
    bcs CheckTagged::Return
    lda #COMMAND_READ_BLOCK
    sta Command

    ; With its tags.
    lda #$FF
    sta a:TaggedBlocks
    jmp ReadBlockCommand
.endproc

;; SmartPort's `Write`: a block with its 12 tag bytes before its 512.
;; In: Parameters = the count of bytes, <TAGGED_BLOCK_SIZE>, then the block's number
;; Its results are <WriteBlockCommand>'s, or <CheckTagged>'s error.
.proc WriteTagged
    jsr CheckTagged
    bcs CheckTagged::Return
    lda #COMMAND_WRITE_BLOCK
    sta Command
    lda #$FF
    sta a:TaggedBlocks
    jmp WriteBlockCommand
.endproc

;; Checks the count of bytes of a `Read` or `Write`, and moves its block number down to <BlockNumber>, over the count.
;; Out: carry = set for another count than <TAGGED_BLOCK_SIZE>, with <ERROR_BAD_CONTROL_PARAMETER>
;; Keeps: Y
.proc CheckTagged
    lda Parameters + 1
    cmp #>TAGGED_BLOCK_SIZE
    bne CheckListCount::Bad
    lda Parameters
    cmp #<TAGGED_BLOCK_SIZE
    bne CheckListCount::Bad
    ldx #0

    ;; The next byte.
    Copy:
    lda Parameters + 2,x
    sta BlockNumber,x
    inx
    cpx #4
    bcc Copy
    clc

    ;; A hook that is to skip the drive's own routine comes here too.
    Return:
    rts
.endproc
.else
;; SmartPort's Init: gives <Unit> to the next drive that has none. A second drive without a first gets none.
;; Out: ErrorCode = <INIT_LAST> when no drive took the unit, as the SmartPort bus's devices answer
.proc Initialize
    lda a:DrivesWithoutUnit
    bne NextDrive

    ;; No drive takes the unit.
    Last:
    lda #INIT_LAST
    sta a:ErrorCode
    rts

    ;; Gives the unit to the first drive that has none.
    NextDrive:
    stz a:Drive
    lda Unit
    ldy a:DriveUnits
    beq Last
    cpy #DRIVE_WITHOUT_UNIT
    bcc SecondDrive
    sta a:DriveUnits
    bra Counted

    ;; The second drive.
    SecondDrive:
    ldy a:DriveUnits + 1
    cpy #DRIVE_WITHOUT_UNIT
    bcc Last
    sta a:DriveUnits + 1

    ;; A drive less without a unit.
    Counted:
    dec a:DrivesWithoutUnit
    rts
.endproc

;; SmartPort's `Write`: a block with its 12 tag bytes before its 512. A bug of Apple's in ROM 00: the tags stay out, as
;; <Command> has the plain command then.
;; In: Parameters = the block's number after the count of bytes
.proc WriteTagged
    jsr MoveBlockNumber
    lda #COMMAND_WRITE_BLOCK
    sta Command
.if ROM_VERSION != 0
    lda #$FF
    sta a:TaggedBlocks
.endif
    jmp WriteBlockCommand
.endproc

;; Moves a `Read`'s or `Write`'s block number down to <BlockNumber>, over its count of bytes.
;; Keeps: Y
.proc MoveBlockNumber
.if ROM_VERSION = 0

    ; Only the number's low two bytes come to <BlockNumber>, and the byte after them stays the number's low byte, so
    ; <CheckBlock> refuses a block whose low byte is not 0.
    ldx #3

    ;; The next byte, last first.
    Copy:
    lda Parameters,x
    sta ParameterCount,x
    dex
    bpl Copy
.else
    ldx #0

    ;; The next byte.
    Copy:
    lda Parameters + 2,x
    sta BlockNumber,x
    inx
    cpx #4
    bcc Copy
.endif

    ;; A hook that is to skip the drive's own routine comes here too.
    Return:
    rts
.endproc
.endif

;; Control code 5: the list has a hook's number, 1 to 8, and a routine's address, 3 bytes, low byte first. The hook
;; then calls the routine with JSL, and goes on to the drive's own routine; with bit 7 of the number set, it returns
;; instead, and so does a routine put in later without the bit, until <ResetHook>.
.proc SetHook
    lda #4
    jsr CheckListCount
    bcs CheckListCount::Return
    lda [BufferPointer],y
    pha
    and #<(~HOOK_ONLY)
    beq BadHook
    dec a
    cmp #HOOKS
    bcs BadHook
    asl a
    asl a
    asl a
    tax
    lda #OPCODE_JSL
    sta ReadAddressHook,x
    bra Next

    ;; The next byte of the routine's address.
    CopyAddress:
    lda [BufferPointer],y
    sta ReadAddressHook,x

    ;; Up to the list's end.
    Next:
    inx
    iny
    cpy #6
    bcc CopyAddress
    pla

    ; Bit 7 of the number: the second jump goes to a return.
    bpl Return
    lda #.bankbyte(FIRMWARE_BANK)
    sta ReadAddressHook + 3,x
.if ROM_VERSION = 3
    lda #<CheckTagged::Return
    sta ReadAddressHook + 1,x
    lda #>CheckTagged::Return
.else
    lda #<MoveBlockNumber::Return
    sta ReadAddressHook + 1,x
    lda #>MoveBlockNumber::Return
.endif
    sta ReadAddressHook + 2,x

    ;; No error.
    Return:
    brl CheckListCount::Good

    ;; Ends with the error for a hook that is not there.
    BadHook:
    pla
    lda #ERROR_BAD_HOOK
    brl SetError
.endproc

;; Checks a control list's count of bytes.
;; In: A = the count it must have
;; Out: Y = 2, the list's next byte
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER>
.proc CheckListCount
    ldy #0
    cmp [BufferPointer],y
    bne Bad
    iny
    lda [BufferPointer],y
    bne Bad
    iny

    ;; No error.
    Good:
    clc
    stz a:ErrorCode

    ;; The carry has the error.
    Return:
    rts

    ;; The list has another count.
    Bad:
    lda #ERROR_BAD_CONTROL_PARAMETER
    brl SetError
.endproc

;; Control code 6: the list has a hook's number, whose hook goes back to the drive's own routine, or 0 for all of them.
;; A number over 8 takes a byte that is not there from the stack, on its way to the error.
.proc ResetHook
    lda #4
    jsr CheckListCount
    bcs CheckListCount::Return
    lda [BufferPointer],y
    beq All
    cmp #HOOKS + 1
    bcs SetHook::BadHook
    asl a
    asl a
    asl a
    inc a
    tax
    ldy #HOOK_SIZE

    ;; The next byte of the hook's two jumps, last first.
    Copy:
    lda l:FIRMWARE_BANK + DefaultHooks,x
    sta HookTable,x
    dex
    dey
    bne Copy
    bra SetHook::Return

    ;; Every hook.
    All:
    jsr ResetHooks
    bra SetHook::Return
.endproc

;; Control code 7: the list has the first byte's place in <Marks> and the bytes. A list with no byte after the place
;; changes 256.
.proc SetMark
    jsr CheckMarks
    bcs Return
    lda [BufferPointer],y
    tax
    iny

    ;; The next byte.
    Copy:
    lda [BufferPointer],y
    sta a:Marks,x
    iny
    inx
    dec ListCount
    bne Copy

    ;; No error, even after one: <CheckListCount::Good> takes it back.
    Return:
    brl CheckListCount::Good
.endproc

;; Control code 8: the list has a place in <Marks>, and its count of bytes is 1 more than those that go back to what
;; they are at the start.
.proc ResetMark
    jsr CheckMarks
    bcs Return
    lda [BufferPointer],y
    tax

    ;; The next byte.
    Copy:
    lda l:FIRMWARE_BANK + DefaultMarks,x
    sta a:Marks,x
    inx
    dec ListCount
    bne Copy

    ;; As <SetMark::Return>.
    Return:
    brl CheckListCount::Good
.endproc

;; Checks a control list for <Marks>: the bytes must fit.
;; Out: ListCount = the count of bytes after the place
;; Out: Y = 2, the place in the list
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER>
.proc CheckMarks
    ldy #1
    lda [BufferPointer],y
    bne Bad
    dey
    lda [BufferPointer],y
    dec a
    sta ListCount
    ldy #2
    clc
    adc [BufferPointer],y
    cmp #MARKS_SIZE + 1
    bcc Good

    ;; The bytes do not fit, or the count is wrong.
    Bad:
    lda #ERROR_BAD_CONTROL_PARAMETER
    brl SetError

    ;; No error.
    Good:
    stz a:ErrorCode
    rts
.endproc

;; Control code 9: the list has one byte, whose bit 7 makes <FormatDisk> write two sides.
.proc SetSides
    lda #1
    jsr CheckListCount
    bcs CheckMarks::Bad
    lda [BufferPointer],y
    and #TWO_SIDES
    sta a:FormatSides
    brl CheckListCount::Good
.endproc

;; Control code 10: the list has one byte, the interleave for <FormatDisk>, 1 to <MOST_INTERLEAVE>.
.proc SetInterleave
    lda #1
    jsr CheckListCount
    bcs CheckMarks::Bad
    lda [BufferPointer],y
    beq Bad
    cmp #MOST_INTERLEAVE + 1
    bcs Bad
    sta a:Interleave
    brl CheckListCount::Good

    ;; The interleave is out of range.
    Bad:
    lda #ERROR_BAD_INTERLEAVE
    brl SetError
.endproc
