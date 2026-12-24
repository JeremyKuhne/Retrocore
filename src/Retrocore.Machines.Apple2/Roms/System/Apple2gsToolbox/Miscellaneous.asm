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
.if ROM_VERSION != 0
    .dword FIRMWARE_BANK + SysBeep - 1
.endif
.if ROM_VERSION = 3
    .dword FIRMWARE_BANK + SignMouseLimits - 1
    .dword FIRMWARE_BANK + AddToQueue - 1
    .dword FIRMWARE_BANK + DeleteFromQueue - 1
    .dword SetInterruptState - 1, GetInterruptState - 1, GetIntStateRecSize - 1
    .dword FIRMWARE_BANK + ReadMouse2 - 1
    .dword GetCodeResConverter - 1, GetROMResource - 1, ReleaseROMResource - 1
.endif

;; The byte after <MiscellaneousFunctions>.
MiscellaneousFunctionsEnd:

;; MTBootInit: starts with no heartbeat tasks, the tick counter at 0, no mouse and a table of IDs: with one, the
;; Miscellaneous Tools' own, in ROM 01, and with none in ROM 00 and ROM 03. Without the memory for the table the machine
;; stops. A bug of Apple's: the parameters for <SysFailMgr> are the wrong way about, so the error is 0 and the message's
;; address $000025.
;; Out: A = 0, carry = clear
.proc MTBootInit
.if ROM_VERSION != 0
    phb
.endif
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
.if ROM_VERSION = 3
    lda #0
    ldx #MISCELLANEOUS_OWNER
.elseif ROM_VERSION = 0
    pea 0
    pea 0
    pea 0
    pea 0
    pea MISCELLANEOUS_OWNER
    pea ATTRIBUTE_NO_SPECIAL
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
.else
    lda #ID_SIZE
    ldx #MISCELLANEOUS_OWNER
.endif
.if ROM_VERSION != 0
    ldy #ATTRIBUTE_NO_SPECIAL
    jsr MakeHandle
.endif
    bcc HaveTable

    ; Meant for the firmware's own message.
    pea 0
    pea 0
    pea ERROR_OUT_OF_MEMORY
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher

    ;; Keeps the table's handle. In ROM 01 it puts the first ID in the table.
    HaveTable:
.if ROM_VERSION = 0
    pla
    sta IdTableHandle
    pla
    sta IdTableHandle + 2
    jmp Return0
.else
    txa
    sta IdTableHandle
    tya
    sta IdTableHandle + 2
.if ROM_VERSION != 3
    jsr FindIdTable
    lda #MISCELLANEOUS_OWNER
    sta a:0,x
.endif
    plb
.endif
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

;; MTVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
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

.if ROM_VERSION = 3
;; Gets the size of the table of IDs.
;; Out: A = the size, X = its high word
.proc GetIdTableSize
    pha
    pha
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    plx
    rts
.endproc

;; Sets the size of the table of IDs.
;; In: A = the size, below 64K
;; Out: carry = set for an error, A = the error
.proc SetIdTableSize
    pea 0
    pha
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    rts
.endproc
.endif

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
.if ROM_VERSION = 0
    sep #%00010000
    .i8
    ldx #0

    ;; Copies a word. A bug of Apple's: the bytes come from the program's data bank, whatever the address's bank is.
    Copy:
    lda (Buffer)
    sta Settings,x
    clc
    lda Buffer
    adc #2
    sta Buffer
    lda Buffer + 2
    adc #0
    sta Buffer + 2
    inx
    inx
.else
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
.endif
    bne Copy
    sep #%00110000
    jsl WriteSettingsVector

    ; The write has no error.
    rep #%00110000
.if ROM_VERSION = 0
    bcs Failed
.endif
    .a16
    .i16
    jmp Return4::PullPage

    ;; The memory was bad. All its settings have their standard values now.
    Failed:
    ldx #ERROR_CLOCK_FAILED
    jmp Return4::PullPageWithError
.endproc

;; ReadBRam: reads the whole of the battery-powered memory into 256 bytes of a program's. In ROM 03 they come from the
;; copy in memory, without an error.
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
.if ROM_VERSION != 3
    jsl ReadSettingsVector
.endif
    ldx #0
.if ROM_VERSION != 0
    ldy #0
.endif
.if ROM_VERSION != 3
    rep #%00110000
    .a16
    .i16
    bcs WriteBRam::Failed
.if ROM_VERSION = 0
    sep #%00010000
    .i8

    ;; Copies a word. A bug of Apple's: the bytes go to the program's data bank, whatever the address's bank is.
    Copy:
    lda Settings,x
    sta (Buffer)
    clc
    lda Buffer
    adc #2
    sta Buffer
    lda Buffer + 2
    adc #0
    sta Buffer + 2
    inx
    inx
.else
    sep #%00110000
.endif
.endif
.if ROM_VERSION != 0

    ;; Copies a byte.
    Copy:
    .a8
    .i8
    lda Settings,x
    sta [Buffer],y
    dex
    dey
.endif
    bne Copy
    rep #%00110000
    .a16
    .i16
    jmp Return4::PullPage
.endproc

;; WriteBParam: writes a byte of the battery-powered memory. It reads the whole memory first, and writes the whole
;; memory. An error of the read is lost, and the write has none. In ROM 00 the return goes wrong after an error of the
;; read.
;; Out: A = 0, carry = clear
.proc WriteBParam
    sep #%00110000
    .a8
    .i8
    jsl ReadSettingsVector

    ; The byte's number, and then its value.
    lda 7,s
.if ROM_VERSION = 3
    and #$FF
    tax
    lda FIRMWARE_BANK + ParameterPlaces,x
    and #$FF
.endif
    tax
    lda 9,s
    sta Settings,x
    jsl WriteSettingsVector
    rep #%00110000
.if ROM_VERSION = 0

    ; A bug of Apple's: the write keeps the read's carry, so after an error of the read this takes D off the stack,
    ; which is not there.
    bcs WriteBRam::Failed
.endif
    .a16
    .i16
    jmp Return4
.endproc

;; ReadBParam: reads a byte of the battery-powered memory. In ROM 03 it comes from the copy in memory, without
;; an error.
;; Out: A = 0 or the error, carry = set for an error
.proc ReadBParam
.if ROM_VERSION = 3
    lda 7,s
    and #$00FF
    tax
    lda FIRMWARE_BANK + ParameterPlaces,x
    and #$00FF
    tax
    lda Settings,x
    and #$00FF
    sta 9,s
    jmp Return2
.else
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
.endif
.endproc

.if ROM_VERSION = 3
;; The place in the battery-powered memory of each number that a program gives. ROM 03's Control Panel has some of its
;; settings elsewhere. The numbers $21 and $58 have the same place, and no number has the place $21.
ParameterPlaces:
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $08, $09, $0A, $0B, $0C, $0D, $0E, $0F
    .byte $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $1A, $1B, $1C, $1D, $1E, $1F
    .byte $20, $58, $22, $23, $24, $25, $26, $27, $28, $29, $2A, $2B, $2C, $2D, $3A, $2E
    .byte $2F, $30, $31, $39, $34, $35, $36, $37, $3E, $3F, $40, $41, $42, $43, $44, $45
    .byte $46, $47, $48, $49, $4A, $4B, $4C, $4D, $4E, $4F, $50, $51, $52, $53, $54, $55
    .byte $56, $57, $32, $33, $38, $3B, $3C, $3D, $58, $59, $5A, $5B, $5C, $5D, $5E, $5F
    .byte $60, $61, $62, $63, $64, $65, $66, $67, $68, $69, $6A, $6B, $6C, $6D, $6E, $6F
    .byte $70, $71, $72, $73, $74, $75, $76, $77, $78, $79, $7A, $7B, $7C, $7D, $7E, $7F
    .byte $80, $81, $82, $83, $84, $85, $86, $87, $88, $89, $8A, $8B, $8C, $8D, $8E, $8F
    .byte $90, $91, $92, $93, $94, $95, $96, $97, $98, $99, $9A, $9B, $9C, $9D, $9E, $9F
    .byte $A0, $A1, $A2, $A3, $A4, $A5, $A6, $A7, $A8, $A9, $AA, $AB, $AC, $AD, $AE, $AF
    .byte $B0, $B1, $B2, $B3, $B4, $B5, $B6, $B7, $B8, $B9, $BA, $BB, $BC, $BD, $BE, $BF
    .byte $C0, $C1, $C2, $C3, $C4, $C5, $C6, $C7, $C8, $C9, $CA, $CB, $CC, $CD, $CE, $CF
    .byte $D0, $D1, $D2, $D3, $D4, $D5, $D6, $D7, $D8, $D9, $DA, $DB, $DC, $DD, $DE, $DF
    .byte $E0, $E1, $E2, $E3, $E4, $E5, $E6, $E7, $E8, $E9, $EA, $EB, $EC, $ED, $EE, $EF
    .byte $F0, $F1, $F2, $F3, $F4, $F5, $F6, $F7, $F8, $F9, $FA, $FB, $FC, $FD, $FE, $FF
.endif
