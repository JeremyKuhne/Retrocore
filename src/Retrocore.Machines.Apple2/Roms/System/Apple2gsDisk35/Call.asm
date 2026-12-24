; retrocore: style=strict
;; The 3.5-inch drives' entry for SmartPort, and what their start sets ($5600-$5690).

;; Runs a SmartPort command for the 3.5-inch drives. The first call since the start, or since SmartPort's Init of unit
;; 0, finds the drives, starts the motors of those with a disk, and ejects a disk that has no address field to
;; read. A disk that would not come out in an earlier call is ejected first.
;; In: X = the unit
;; In: Command = the command, with <COMMAND_EXTENDED> for an extended one
;; In: ParameterCount = its count of parameters, and the parameters from <BlockNumber>
;; In: BufferPointer = the buffer or the list
;; Out: carry = set for an error, A = the error or 0
;; Out: X, Y = the count of bytes that a status or a read gives, low byte first. ROM 03's is wrong for a read: see
;;     <ReadBlockCommand>.
;; Out: DBR = $E1
.proc CallDrives
    jsr Prepare
.if ROM_VERSION != 0
    stz a:TaggedBlocks
.endif

    ; The first call since the start or Init.
    lda #SMARTPORT_VALID
    cmp a:SmartPortValid
    beq RetryEject
    sta a:SmartPortValid
.if ROM_VERSION = 1
    lda #DRIVE_CLEAR_SWITCHED
    jsr SendCommand
.endif
    jsr ResetFormat
.if ROM_VERSION = 0
    stz a:UnreadTimes
    stz a:UnreadTimes + 1
.endif
.if ROM_VERSION != 3
    sec
    ror a:EjectPending
    lda #FIRST_SPIN_UP_TIME
    sta a:SpinUpTimes
    sta a:SpinUpTimes + 1
.endif
    jsr ResetHooks
    jsr ResetMarks
.if ROM_VERSION != 3
    jsr StartDrives
.endif
    jsr DetectDrives

    ;; Tries again to eject a disk that did not come out.
    RetryEject:
    bit a:EjectPending
    bmi Run
    ldx a:EjectPending
    stx a:Drive
    jsr SelectDrive
    jsr Eject

    ;; Runs the command, then leaves the port to the 5.25-inch drives.
    Run:
    jsr RunCommand
    bit Iwm::MotorOff
    stz DiskPort
    clc

    ; The error that a routine left counts, not its carry.
    lda a:ErrorCode
.if ROM_VERSION = 3
    sta a:LastError
.endif
    beq Return
    sec

    ;; The error is in A.
    Return:
    rts
.endproc

;; Makes <FormatDisk> write two sides with an interleave of 4 again. In ROM 03 it also takes back both drives' format
;; options.
.proc ResetFormat
    lda #DEFAULT_INTERLEAVE
    sta a:Interleave
    lda #TWO_SIDES
    sta a:FormatSides
.if ROM_VERSION = 3
    stz a:ChosenFormats
    stz a:ChosenFormats + 1
.endif
    rts
.endproc

;; Copies <DefaultHooks> to <HookTable>.
;; Keeps: Y
.proc ResetHooks
    ldx #HOOK_TABLE_SIZE - 1

    ;; The table's bytes, last first.
    Copy:
    lda l:FIRMWARE_BANK + DefaultHooks,x
    sta HookTable,x
    dex
    bpl Copy
    rts
.endproc

;; Copies <DefaultMarks> to <Marks>.
;; Keeps: Y
.proc ResetMarks
    ldx #MARKS_SIZE - 1

    ;; The table's bytes, last first.
    Copy:
    lda l:FIRMWARE_BANK + DefaultMarks,x
    sta a:Marks,x
    dex
    bpl Copy
    rts
.endproc

;; Ends the command with <ERROR_NO_DRIVE>. Nothing calls this. Falls into <SetError>.
;; Out: carry = set
.proc NoDriveError
    lda #ERROR_NO_DRIVE
.endproc

;; Ends the command with an error.
;; In: A = the error
;; Out: ErrorCode = the error, carry = set
;; Keeps: X, Y
.proc SetError
    sec
    sta a:ErrorCode
    rts
.endproc

.if ROM_VERSION != 3
;; SmartPort's `Read`: a block with its 12 tag bytes before its 512. A bug of Apple's in ROM 00: the tags stay out, as
;; <Command> has the plain command then.
;; In: Parameters = the block's number after the count of bytes
;; Its results are <ReadBlockCommand>'s.
.proc ReadTagged
    jsr MoveBlockNumber
    lda #COMMAND_READ_BLOCK
    sta Command

.if ROM_VERSION != 0
    ; With its tags.
    lda #$FF
    sta a:TaggedBlocks
.endif
    jsr ReadBlockCommand
    bcs Return

    ;; <ReadBlockCommand> has set the carry.
    Return:
    rts
.endproc
.endif
