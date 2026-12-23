; retrocore: style=strict
;; The Miscellaneous Tools, tool set 3: their table, their start, and the calls for the battery-powered memory
;; ($900A-$91D6).

;; The functions of the Miscellaneous Tools: the count of entries with this one, and each function's address less one.
MiscellaneousFunctions:
    .dword (MiscellaneousFunctionsEnd - MiscellaneousFunctions) / 4
    .dword FIRMWARE_BANK + MTBootInit - 1
    .dword FIRMWARE_BANK + MTStartUp - 1
    .dword FIRMWARE_BANK + MTStartUp - 1
    .dword FIRMWARE_BANK + MTVersion - 1
    .dword FIRMWARE_BANK + MTReset - 1
    .dword FIRMWARE_BANK + MTStatus - 1
    .dword FIRMWARE_BANK + MTStartUp - 1
    .dword FIRMWARE_BANK + MTStartUp - 1
    .dword FIRMWARE_BANK + WriteBRam - 1
    .dword FIRMWARE_BANK + ReadBRam - 1
    .dword FIRMWARE_BANK + WriteBParam - 1
    .dword FIRMWARE_BANK + ReadBParam - 1
    .dword FIRMWARE_BANK + ReadTimeHex - 1
    .dword FIRMWARE_BANK + WriteTimeHex - 1
    .dword FIRMWARE_BANK + ReadAsciiTime - 1
    .dword FIRMWARE_BANK + SetVector - 1
    .dword FIRMWARE_BANK + GetVector - 1
    .dword FIRMWARE_BANK + SetHeartBeat - 1
    .dword FIRMWARE_BANK + DelHeartBeat - 1
    .dword FIRMWARE_BANK + ClrHeartBeat - 1
    .dword FIRMWARE_BANK + SysFailMgr - 1
    .dword FIRMWARE_BANK + GetAddr - 1
    .dword FIRMWARE_BANK + ReadMouse - 1
    .dword FIRMWARE_BANK + InitMouse - 1
    .dword FIRMWARE_BANK + SetMouse - 1
    .dword FIRMWARE_BANK + HomeMouse - 1
    .dword FIRMWARE_BANK + ClearMouse - 1
    .dword FIRMWARE_BANK + ClampMouse - 1
    .dword FIRMWARE_BANK + GetMouseClamp - 1
    .dword FIRMWARE_BANK + PosMouse - 1
    .dword FIRMWARE_BANK + ServeMouse - 1
    .dword FIRMWARE_BANK + GetNewID - 1
    .dword FIRMWARE_BANK + DeleteID - 1
    .dword FIRMWARE_BANK + StatusID - 1
    .dword FIRMWARE_BANK + IntSource - 1
    .dword FIRMWARE_BANK + FWEntry - 1
    .dword FIRMWARE_BANK + GetTick - 1
    .dword FIRMWARE_BANK + PackBytes - 1
    .dword FIRMWARE_BANK + UnPackBytes - 1
    .dword FIRMWARE_BANK + Munger - 1
    .dword FIRMWARE_BANK + GetIRQEnable - 1
    .dword FIRMWARE_BANK + SetAbsClamp - 1
    .dword FIRMWARE_BANK + GetAbsClamp - 1
    .dword FIRMWARE_BANK + SysBeep - 1

;; The byte after <MiscellaneousFunctions>.
MiscellaneousFunctionsEnd:

;; MTBootInit: starts with no heartbeat tasks, the tick counter at 0, no mouse and a table with one ID, the
;; Miscellaneous Tools' own. Without the memory for the table the machine stops. A bug of Apple's: the parameters for
;; <SysFailMgr> are the wrong way about, so the error is 0 and the message's address $000025.
;; Out: A = 0, carry = clear
.proc MTBootInit
    phb
    lda #0
    sta HeartBeatTasks
    sta HeartBeatTasks + 2
    sta TickCounter
    sta TickCounter + 2
    sep #%00100000
    .a8
    sta KeyboardInterrupts

    ; $FF: a value with bit 7 set says that there is no mouse.
    dec a
    sta MiscellaneousFlag
    sta MouseSlot
    rep #%00100000
    .a16
    lda #ID_SIZE
    ldx #MISCELLANEOUS_OWNER
    ldy #ATTRIBUTE_NO_SPECIAL
    jsr MakeHandle
    bcc HaveTable

    ; Meant for the firmware's own message.
    pea 0
    pea 0
    pea ERROR_OUT_OF_MEMORY
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher

    ;; Keeps the table's handle and puts the first ID in it.
    HaveTable:
    txa
    sta IdTableHandle
    tya
    sta IdTableHandle + 2
    jsr FindIdTable
    lda #MISCELLANEOUS_OWNER
    sta a:0,x
    plb
.endproc

;; MTStartUp: does nothing. MTShutDown and functions 7 and 8 do the same.
;; Out: A = 0, carry = clear
.proc MTStartUp
    jmp Return0
.endproc

;; MTReset: drops the heartbeat tasks and the mouse. The tick counter and the IDs stay.
;; Out: A = 0, carry = clear
.proc MTReset
    lda #0
    sta HeartBeatTasks
    sta HeartBeatTasks + 2
    sep #%00100000
    .a8
    dec a
    sta MiscellaneousFlag
    sta MouseSlot
    rep #%00100000
    .a16
    jmp Return0
.endproc

;; MTVersion: puts the version in the caller's result: 2.0.
;; Out: A = 0, carry = clear
.proc MTVersion
    lda #MISCELLANEOUS_VERSION
    sta 7,s
    jmp Return0
.endproc

;; MTStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
.proc MTStatus
    lda #$FFFF
    sta 7,s
    jmp Return0
.endproc

;; Gets the address of the table of IDs, from its handle.
;; Out: X = the address, Y = its bank, B = its bank
.proc FindIdTable
    lda IdTableHandle
    tax
    lda IdTableHandle + 2
    xba
    pha
    plb
    plb
    lda a:0,x
    ldy a:2,x
    tax
    tya
    xba
    pha
    plb
    plb
    rts
.endproc

;; WriteBRam: writes the whole of the battery-powered memory from 256 bytes of a program's.
;; Out: A = 0, carry = clear
;; Entry:
;;   Failed = ends a function that gets D off the stack, with <ERROR_CLOCK_FAILED>
.proc WriteBRam
    ;; The program's bytes.
    Buffer = $09

    phd
    tsc
    tcd
    sep #%00110000
    .a8
    .i8
    ldy #0
    ldx #0

    ;; Copies a byte.
    Copy:
    lda [Buffer],y
    sta Settings,x
    dex
    dey
    bne Copy
    sep #%00110000
    jsl WriteSettingsVector

    ; The write has no error.
    rep #%00110000
    .a16
    .i16
    jmp Return4::PullPage

    ;; The memory was bad. All its settings have their standard values now.
    Failed:
    ldx #ERROR_CLOCK_FAILED
    jmp Return4::PullPageWithError
.endproc

;; ReadBRam: reads the whole of the battery-powered memory into 256 bytes of a program's.
;; Out: A = 0 or the error, carry = set for an error
.proc ReadBRam
    ;; Where the bytes go.
    Buffer = $09

    phd
    tsc
    tcd
    sep #%00110000
    .a8
    .i8
    jsl ReadSettingsVector
    ldx #0
    ldy #0
    rep #%00110000
    .a16
    .i16
    bcs WriteBRam::Failed
    sep #%00110000

    ;; Copies a byte.
    Copy:
    .a8
    .i8
    lda Settings,x
    sta [Buffer],y
    dex
    dey
    bne Copy
    rep #%00110000
    .a16
    .i16
    jmp Return4::PullPage
.endproc

;; WriteBParam: writes a byte of the battery-powered memory. It reads the whole memory first, and writes the whole
;; memory. An error of the read is lost, and the write has none.
;; Out: A = 0, carry = clear
.proc WriteBParam
    sep #%00110000
    .a8
    .i8
    jsl ReadSettingsVector

    ; The byte's number, and then its value.
    lda 7,s
    tax
    lda 9,s
    sta Settings,x
    jsl WriteSettingsVector
    rep #%00110000
    .a16
    .i16
    jmp Return4
.endproc

;; ReadBParam: reads a byte of the battery-powered memory.
;; Out: A = 0 or the error, carry = set for an error
.proc ReadBParam
    sep #%00110000
    .a8
    .i8
    jsl ReadSettingsVector
    lda 7,s
    tax
    lda Settings,x
    sta 9,s
    rep #%00110000
    .a16
    .i16
    bcs Failed
    jmp Return2

    ;; The memory was bad. All its settings have their standard values now, and the result is one of them.
    Failed:
    ldx #ERROR_BYTE_NOT_READ
    jmp Return2::WithError
.endproc
