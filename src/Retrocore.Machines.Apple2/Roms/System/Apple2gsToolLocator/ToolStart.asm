; retrocore: style=strict
;; The Tool Locator's calls that start and shut down a list of tools ($C2D7-$C8D5).

;; StartUpTools: loads the tools of a start-stop record and starts them in their order, with direct pages, the
;; program's resource file and the watch as the cursor.
;; Out: A = 0 or the error, carry = set for an error
.proc StartUpTools
    ;; Not 0 for <NoteTool> to load each tool.
    MustLoad = $01

    ;; A bit for each tool in the record, from bit 7 of the first byte down.
    ToolBits = $03

    ;; The handle of the tools' direct pages. Without such pages it isn't set.
    PagesHandle = $09

    ;; The bytes of the direct pages, or the place of the next one.
    Pages = $0D

    ;; The parameters of <GET_NAME>: their count and <NamePlace>.
    NameCount = $0F

    ;; The address of the buffer for the program's name.
    NamePlace = $11

    ;; The handle of the record, or its address when the caller gave that.
    RecordHandle = $15

    ;; The tools in the record that share direct pages: <START_HAS_SOUND> and the bits after it.
    ToolsSeen = $1D

    ;; The start-stop record.
    Record = $2A

    ;; What the caller gave: 0 for the record's address, 1 for its handle and 2 for a resource ID.
    RecordKind = $2E

    ;; The program's user ID.
    UserId = $30

    ;; The record for the caller, as its address or its handle.
    Result = $32

    jsr StartToolsCall

    ; The system shows a dialog for a disk that it needs while the tools load. The old preferences stay on the stack.
    pea 0
    pea 1
    tsc
    inc a
    pea 0
    pha
    pea GET_SYS_PREFS
    jsl SystemStackEntry
    pea PREFS_ASK_FOR_DISK
    pea 1
    tsc
    inc a
    pea 0
    pha
    pea SET_SYS_PREFS
    jsl SystemStackEntry
    pla
    pla
    jsr OpenResources
    pha
    jsr GetRecord
    pla
    bcc HaveRecord

    ;; Ends with the error in Y.
    Failed:
    brl Finish

    ;; Counts the direct pages.
    HaveRecord:
    ldy #START_RESOURCE_FILE
    sta [Record],y
    stz Pages
    stz ToolsSeen
    lda #CountPages
    jsr ForEachTool
    lda Pages
    beq LoadTools
    lda #0
    pha
    pha
    pha
    pei (Pages)
    pei (UserId)
    pea START_PAGES_ATTRIBUTES
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    tay
    pla
    sta PagesHandle
    pla
    sta PagesHandle + 2
    bcs Failed
    ldy #START_PAGES
    lda PagesHandle
    sta [Record],y
    iny
    iny
    lda PagesHandle + 2
    sta [Record],y

    ;; Keeps the Super Hi-Res screen's memory free while the tools load.
    LoadTools:
    stz ToolBits
    stz ToolBits + 2
    stz ToolBits + 4
    stz MustLoad
    inc MustLoad
    lda #0
    pha
    pha
    pea 0
    pea SCREEN_SIZE
    pea $4001
    pea 2
    pea SCREEN_BANK
    pea $2000
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    lda #NoteTool
    jsr ForEachTool
    pla
    plx
    php
    phy
    jsr DisposeOfHandle
    ply
    plp
    bcc StartTools
    tya

    ;; A tool didn't start: disposes of the direct pages. The error is in A.
    Dispose:
    pha
    ldx PagesHandle + 2
    lda PagesHandle
    jsr DisposeOfHandle
    ply
    brl Finish

    ;; Starts the tools of the record, in the order of <StartOrder>.
    StartTools:
    stz Pages
    ldx #0
    bra ReadEntry

    ;; Is it in the record?
    StartNext:
    phx
    jsr IsToolInRecord
    beq StepEntry
    lda 1,s
    tax
    jsr (StartOrder + 1,x)
    bcc StepEntry
    plx
    bra Dispose

    ;; Goes on to the next tool.
    StepEntry:
    plx
    inx
    inx
    inx

    ;; A 0 ends the table.
    ReadEntry:
    lda a:StartOrder,x
    and #$00FF
    bne StartNext
    lda RecordHandle
    sta Result
    lda RecordHandle + 2
    sta Result + 2
    lda RecordKind
    beq HaveResult
    ldy #HANDLE_ATTRIBUTES
    lda [RecordHandle],y
    and #~ATTRIBUTE_LOCKED & $FFFF
    sta [RecordHandle],y

    ;; There is no error.
    HaveResult:
    ldy #0

    ;; Sets the old preferences.
    Finish:
    tsc
    inc a
    pea 0
    pha
    pea SET_SYS_PREFS
    jsl SystemStackEntry
    plx
    plx
    ldx #START_PARAMETERS
    brl ShutDownTools::Finish
.endproc

;; The tools that <StartUpTools> starts, in this order: the number, and the routine that does it. A 0 ends them.
StartOrder:
    ; The Miscellaneous Tools.
    .byte 3
    .word StartMiscellaneous

    ; QuickDraw II.
    .byte 4
    .word StartQuickDraw

    ; QuickDraw II Auxiliary.
    .byte 18
    .word StartQuickDrawAuxiliary

    ; The Event Manager.
    .byte 6
    .word StartEvents

    ; The Window Manager.
    .byte 14
    .word StartWindows

    ; The Control Manager.
    .byte 16
    .word StartControls

    ; The Menu Manager.
    .byte 15
    .word StartMenus

    ; The LineEdit Tool Set.
    .byte 20
    .word StartLineEdit

    ; The Dialog Manager.
    .byte 21
    .word StartDialogs

    ; The Scrap Manager.
    .byte 22
    .word StartScrap

    ; The Standard File Tool Set.
    .byte 23
    .word StartStandardFile

    ; The Font Manager.
    .byte 27
    .word StartFonts

    ; The Print Manager.
    .byte 19
    .word StartPrinting

    ; The TextEdit Tool Set.
    .byte 34
    .word StartTextEdit

    ; The Sound Tool Set.
    .byte 8
    .word StartSound

    ; The Note Synthesizer.
    .byte 25
    .word StartNoteSynthesizer

    ; The Note Sequencer.
    .byte 26
    .word StartNoteSequencer

    ; The MIDI Tool Set.
    .byte 32
    .word StartMidi

    ; The ACE Tool Set.
    .byte 29
    .word StartCompression

    ; SANE.
    .byte 10
    .word StartNumerics

    ; The video overlay tools.
    .byte 33
    .word StartVideoOverlay

    ; The Desk Manager.
    .byte 5
    .word StartDesk

    .byte 0

;; Adds a tool's direct pages to <StartUpTools::Pages>, but not those of the Sound Tool Set and the Note Synthesizer
;; after the Note Sequencer, which starts them itself.
;; In: A = the tool
;; Out: carry = clear
.proc CountPages
    cmp #START_TOOL_LIMIT
    bcs Done

    ; The sound tools.
    tay
    ldx #0
    cmp #SOUND
    bne NotSound
    lda #START_HAS_SOUND
    bra Mark

    ;; Is it the Note Synthesizer?
    NotSound:
    cmp #NOTE_SYNTHESIZER
    bne NotSynthesizer
    lda #START_HAS_NOTE_SYNTHESIZER
    bra Mark

    ;; Is it the MIDI Tool Set?
    NotSynthesizer:
    cmp #MIDI_TOOLS
    bne NotMidi
    lda #START_HAS_MIDI
    tax
    bra Mark

    ;; Is it the Note Sequencer?
    NotMidi:
    cmp #NOTE_SEQUENCER
    bne AddPages
    lda #START_HAS_SEQUENCER
    tax

    ;; Keeps that it is there. X is 0 for the first two.
    Mark:
    ora StartUpTools::ToolsSeen
    sta StartUpTools::ToolsSeen
    cpx #0
    bne WithSound
    and #START_HAS_SEQUENCER
    bne Done

    ;; Adds its pages.
    AddPages:
    lda a:ToolPages,y
    and #$007F
    xba
    clc
    adc StartUpTools::Pages
    sta StartUpTools::Pages

    ;; Returns.
    Done:
    clc
    rts

    ;; Has the Sound Tool Set been before it?
    WithSound:
    lda StartUpTools::ToolsSeen
    tax
    and #START_HAS_SOUND
    bne AddThem

    ; A bug of Apple's: this seems meant for the count of the pages, but the word starts one byte below
    ; <StartUpTools::Pages>. It doesn't take a page away.
    dec StartUpTools::PagesHandle + 3

    ;; Adds its own pages.
    AddThem:
    bra AddPages
.endproc

;; The direct pages of each tool, by its number, with bit 7 set. A 0 is for the numbers that no tool has.
ToolPages:
    .byte 0, $80, $80, $80, $83, $80, $81, $80, $81, $80, $81, $80, $80, 0, $80, $81, $81, $80
    .byte $80, $82, $81, $80, $80, $81, $80, $80, $83, $81, $80, $81, $80, $80, $83, $80, $81

;; Sets a tool's bit in <StartUpTools::ToolBits>, and loads it if <StartUpTools::MustLoad> says so.
;; In: A = the tool, Y = its place in the record
;; Out: Y = the error, carry = set for an error
.proc NoteTool
    cmp #START_TOOL_LIMIT
    bcs IsKnown
    tax
    lda a:ToolPages,x
    and #$00FF
    beq IsUnknown

    ;; Loads it. The lowest version is the word after its number.
    IsKnown:
    lda StartUpTools::MustLoad
    beq IsLoaded
    phx
    phx
    iny
    iny
    lda [StartUpTools::Record],y
    pha
    ldx #TOOL_LOAD_ONE_TOOL
    jsl ToolDispatcher
    tay
    plx
    bcc IsLoaded
    rts

    ;; Sets its bit.
    IsLoaded:
    txa
    and #7
    tay
    txa
    lsr a
    lsr a
    lsr a
    tax
    sep #%00100000
    .a8
    lda StartUpTools::ToolBits,x
    ora a:ToolBitMasks,y
    sta StartUpTools::ToolBits,x
    rep #%00100000
    .a16
    clc
    rts

    ;; There is no such tool.
    IsUnknown:
    ldy #ERROR_CANNOT_LOAD_TOOL
    sec
    rts
.endproc

;; The bit in its byte for each of eight tools.
ToolBitMasks:
    .byte $80, $40, $20, $10, $08, $04, $02, $01

;; Tests a tool's bit.
;; In: A = the tool
;; Out: zero = clear when it is in the record
.proc IsToolInRecord
    pha
    and #7
    tay
    pla
    lsr a
    lsr a
    lsr a
    tax
    sep #%00100000
    .a8
    lda StartUpTools::ToolBits,x
    and a:ToolBitMasks,y
    rep #%00100000
    .a16
    rts
.endproc

;; ShutDownTools: shuts down the tools of a start-stop record in their order, closes the program's resources, and
;; disposes of the direct pages and of the record, unless the caller gave its address.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Finish = ends <StartUpTools> or <ShutDownTools>, Y has the error or 0, X has the bytes of the parameters
.proc ShutDownTools
    jsr StartToolsCall
    jsr GetRecord
    bcc HaveRecord
    brl Return

    ;; Notes the tools without loading them.
    HaveRecord:
    stz StartUpTools::ToolBits
    stz StartUpTools::ToolBits + 2
    stz StartUpTools::ToolBits + 4
    stz StartUpTools::MustLoad
    lda #NoteTool
    jsr ForEachTool
    ldx #0
    bra ReadEntry

    ;; Is it in the record?
    StopNext:
    phx
    jsr IsToolInRecord
    clc
    beq StepEntry

    ; It is.
    plx
    phx
    lda a:StopOrder + 1,x
    bne OwnRoutine
    lda a:StopOrder,x
    and #$00FF
    ora #TOOL_SHUT_DOWN
    tax
    jsl ToolDispatcher
    bra HaveError

    ;; It has a routine of its own.
    OwnRoutine:
    jsr (StopOrder + 1,x)

    ;; Keeps the error in Y.
    HaveError:
    tay

    ;; An error ends it.
    StepEntry:
    plx
    bcs Return
    inx
    inx
    inx

    ;; A 0 ends the table.
    ReadEntry:
    lda a:StopOrder,x
    and #$00FF
    bne StopNext
    ldy #START_PAGES + 2
    lda [StartUpTools::Record],y
    tax
    dey
    dey
    lda [StartUpTools::Record],y
    jsr DisposeOfHandle
    lda StartUpTools::RecordKind
    beq CloseResources
    lda StartUpTools::RecordHandle
    ldx StartUpTools::RecordHandle + 2
    jsr DisposeOfHandle

    ;; Ends the program's use of the Resource Manager.
    CloseResources:
    ldx #TOOL_RESOURCE_SHUT_DOWN
    jsl ToolDispatcher
    ldy #0

    ;; Ends the call.
    Return:
    ldx #STOP_PARAMETERS

    ;; Takes the variables off the stack, and moves the return addresses over the parameters.
    Finish:
    jsl DecrementBusyVector
    tsc
    clc
    adc #START_TOOLS_FRAME
    tcs
    plb
    tsc
    tcd
    lda 7,s
    sta 7,x
    lda 5,s
    sta 5,x
    lda 3,s
    sta 3,x
    pld
    tsc
    phx
    clc
    adc 1,s
    tcs
    tya
    cmp #1
    rtl
.endproc

;; The tools that <ShutDownTools> shuts down, in this order: the number, and a routine or 0 for the tool set's own
;; shutdown. A 0 ends them.
StopOrder:
    ; The Desk Manager.
    .byte 5
    .word 0

    ; The video overlay tools.
    .byte 33
    .word 0

    ; SANE.
    .byte 10
    .word 0

    ; The ACE Tool Set.
    .byte 29
    .word 0

    ; The Note Sequencer.
    .byte 26
    .word 0

    ; The MIDI Tool Set.
    .byte 32
    .word 0

    ; The Note Synthesizer.
    .byte 25
    .word StopNoteSynthesizer

    ; The Sound Tool Set.
    .byte 8
    .word StopSound

    ; The TextEdit Tool Set.
    .byte 34
    .word 0

    ; The Print Manager.
    .byte 19
    .word 0

    ; The Font Manager.
    .byte 27
    .word 0

    ; The Standard File Tool Set.
    .byte 23
    .word 0

    ; The Dialog Manager.
    .byte 21
    .word 0

    ; The Scrap Manager.
    .byte 22
    .word 0

    ; The LineEdit Tool Set.
    .byte 20
    .word 0

    ; The Menu Manager.
    .byte 15
    .word 0

    ; The Control Manager.
    .byte 16
    .word 0

    ; The Window Manager.
    .byte 14
    .word 0

    ; The Event Manager.
    .byte 6
    .word 0

    ; QuickDraw II Auxiliary.
    .byte 18
    .word 0

    ; QuickDraw II.
    .byte 4
    .word 0

    ; The Miscellaneous Tools.
    .byte 3
    .word 0

    ; The Memory Manager.
    .byte 2
    .word KeepMemory

    ; The Tool Locator.
    .byte 1
    .word 0

    .byte 0

;; Gets the caller's start-stop record.
;; Out: RecordHandle = its handle or address, Record = its address, Y = the error, carry = set for an error
.proc GetRecord
    ldy #ERROR_BAD_START_RECORD
    lda StartUpTools::RecordKind
    asl a
    tax
    cpx #2 * 3 - 1
    bcs RecordFromAddress::Return
    jmp (RecordRoutines,x)
.endproc

;; The routine of <GetRecord> for each kind.
RecordRoutines:
    .word RecordFromAddress, RecordFromHandle, RecordFromResource

;; Gets the record from its handle.
.proc RecordFromHandle
    lda StartUpTools::Record
    ldx StartUpTools::Record + 2
    sta StartUpTools::RecordHandle
    stx StartUpTools::RecordHandle + 2
    brl LockRecord
.endproc

;; Loads the record, a resource, and takes it over from the Resource Manager.
.proc RecordFromResource
    pha
    pha
    pea START_RECORD_TYPE
    pei (StartUpTools::Record + 2)
    pei (StartUpTools::Record)
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    tay
    pla
    plx
    bcs RecordFromAddress::Return
    sta StartUpTools::RecordHandle
    stx StartUpTools::RecordHandle + 2
    pea START_RECORD_TYPE
    pei (StartUpTools::Record + 2)
    pei (StartUpTools::Record)
    ldx #TOOL_DETACH_RESOURCE
    jsl ToolDispatcher
    brl LockRecord
.endproc

;; Takes the caller's address.
.proc RecordFromAddress
    lda StartUpTools::Record
    sta StartUpTools::RecordHandle
    lda StartUpTools::Record + 2
    sta StartUpTools::RecordHandle + 2
    clc

    ;; Returns.
    Return:
    rts
.endproc

;; Begins <StartUpTools> and <ShutDownTools>: the system is busy, and the direct page has the variables, on the stack.
;; Out: B = this bank
.proc StartToolsCall
    jsl IncrementBusyVector
    plx
    phd
    phb
    phk
    plb
    tsc
    sec
    sbc #START_TOOLS_FRAME
    tcs
    tcd
    phx
    rts
.endproc

;; Locks the record's handle and gets its address.
;; Out: Record = the address, carry = clear
.proc LockRecord
    ; The middle two bytes of the handle tell if it is 0.
    lda StartUpTools::RecordHandle + 1
    beq Return
    ldy #HANDLE_ATTRIBUTES
    lda [StartUpTools::RecordHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [StartUpTools::RecordHandle],y
    ldy #HANDLE_ADDRESS + 2
    lda [StartUpTools::RecordHandle],y
    sta StartUpTools::Record + 2
    lda [StartUpTools::RecordHandle]
    sta StartUpTools::Record

    ;; Returns.
    Return:
    clc
    rts
.endproc

;; Starts the Resource Manager for the program and opens its resource file.
;; Out: A = the file's number, or 0
.proc OpenResources
    pha
    ldx #TOOL_RESOURCE_STATUS
    jsl ToolDispatcher
    pla
    bcs NoFile
    pei (StartUpTools::UserId)
    ldx #TOOL_RESOURCE_START_UP
    jsl ToolDispatcher
    pha
    pha
    pea 0
    pea PROGRAM_NAME_SIZE
    pei (StartUpTools::UserId)
    pea RESOURCE_OWNER_ATTRIBUTES
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    plx
    stx StartUpTools::RecordHandle
    plx
    stx StartUpTools::RecordHandle + 2
    tay
    bcs NoFile
    ldy #HANDLE_ADDRESS + 2
    lda [StartUpTools::RecordHandle],y
    sta StartUpTools::NamePlace + 2
    lda [StartUpTools::RecordHandle]
    sta StartUpTools::NamePlace
    lda #PROGRAM_NAME_SIZE
    sta [StartUpTools::NamePlace]
    lda #1
    sta StartUpTools::NameCount
    pea 0
    tdc
    clc
    adc #15
    pha
    pea GET_NAME
    jsl SystemStackEntry

    ; The name is in the application's directory, prefix 1. The buffer's own length word and the name's are a string
    ; with "1/" before the name.
    ldy #2
    lda [StartUpTools::NamePlace],y
    inc a
    inc a
    sta [StartUpTools::NamePlace]
    lda #'1' | '/' << 8
    sta [StartUpTools::NamePlace],y
    pha
    pea 1
    lda #0
    pha
    pha
    pei (StartUpTools::NamePlace + 2)
    pei (StartUpTools::NamePlace)
    ldx #TOOL_OPEN_RESOURCE_FILE
    jsl ToolDispatcher
    php
    ldx StartUpTools::RecordHandle + 2
    lda StartUpTools::RecordHandle
    jsr DisposeOfHandle
    plp
    pla
    bcc Return

    ;; There is no file.
    NoFile:
    lda #0

    ;; Returns.
    Return:
    rts
.endproc

;; Calls a routine for each tool in the record. An error ends it.
;; In: A = the routine
;; Out: Y = the error, carry = set for an error
.proc ForEachTool
    dec a
    pha
    ldy #START_TOOL_COUNT
    lda [StartUpTools::Record],y
    tax
    iny
    iny
    bra CountDown

    ;; The routine gets the tool in A and its place in Y.
    CallRoutine:
    phx
    phy

    ; The routine's rts goes to the instruction after this one's.
    lda 5,s
    pea Returned - 1
    pha
    lda [StartUpTools::Record],y
    rts

    ;; The routine returns here.
    Returned:
    pla
    plx
    bcs Return
    clc
    adc #4
    tay

    ;; Is there another one?
    CountDown:
    dex
    bpl CallRoutine
    clc

    ;; Returns.
    Return:
    pla
    rts
.endproc

;; Puts a tool's direct pages on the stack, below the return address, as a parameter.
;; In: A = the tool
;; Out: S = the address, two bytes
.proc TakePages
    tay
    plx
    lda [StartUpTools::PagesHandle]
    clc
    adc StartUpTools::Pages
    pha
    phx
    lda a:ToolPages,y
    and #$007F
    xba
    clc
    adc StartUpTools::Pages
    sta StartUpTools::Pages
    rts
.endproc

;; Starts the Miscellaneous Tools.
;; Out: A = the error, carry = set for an error
.proc StartMiscellaneous
    ldx #TOOL_MT_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts QuickDraw II.
;; Out: A = the error, carry = set for an error
.proc StartQuickDraw
    lda #4
    jsr TakePages
    ldy #START_VIDEO_MODE
    lda [StartUpTools::Record],y
    pha
    pea SCREEN_ROW_BYTES
    pei (StartUpTools::UserId)
    ldx #TOOL_QD_START_UP
    jsl ToolDispatcher
    bcs Return
    ldx #TOOL_SHOW_CURSOR
    jsl ToolDispatcher

    ;; Returns.
    Return:
    rts
.endproc

;; Starts the auxiliary part of QuickDraw II.
;; Out: A = the error, carry = set for an error
.proc StartQuickDrawAuxiliary
    ldx #TOOL_QD_AUX_START_UP
    jsl ToolDispatcher
    ldx #TOOL_WAIT_CURSOR
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Event Manager.
;; Out: A = the error, carry = set for an error
.proc StartEvents
    lda #6
    jsr TakePages
    pea 20
    pea 0

    ; The mouse may go up to the screen's width and height.
    ldx #640
    ldy #START_VIDEO_MODE
    lda [StartUpTools::Record],y
    and #$00FF
    bne HaveWidth
    ldx #320

    ;; The least and the greatest places of the mouse.
    HaveWidth:
    phx
    pea 0
    pea SCREEN_LINES
    pei (StartUpTools::UserId)
    ldx #TOOL_EM_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Window Manager.
;; Out: A = the error, carry = set for an error
.proc StartWindows
    pei (StartUpTools::UserId)
    ldx #TOOL_WIND_START_UP
    jsl ToolDispatcher
    bcs Return

    ; Draws the whole screen anew.
    pea 0
    pea 0
    ldx #TOOL_REFRESH_DESKTOP
    jsl ToolDispatcher

    ;; Returns.
    Return:
    rts
.endproc

;; Starts the Control Manager.
;; Out: A = the error, carry = set for an error
.proc StartControls
    pei (StartUpTools::UserId)
    lda #16
    jsr TakePages
    ldx #TOOL_CTL_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Menu Manager.
;; Out: A = the error, carry = set for an error
.proc StartMenus
    pei (StartUpTools::UserId)
    lda #15
    jsr TakePages
    ldx #TOOL_MENU_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Dialog Manager.
;; Out: A = the error, carry = set for an error
.proc StartDialogs
    pei (StartUpTools::UserId)
    ldx #TOOL_DIALOG_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the LineEdit Tool Set.
;; Out: A = the error, carry = set for an error
.proc StartLineEdit
    pei (StartUpTools::UserId)
    lda #20
    jsr TakePages
    ldx #TOOL_LE_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Standard File Tool Set.
;; Out: A = the error, carry = set for an error
.proc StartStandardFile
    pei (StartUpTools::UserId)
    lda #23
    jsr TakePages
    ldx #TOOL_SF_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Desk Manager.
;; Out: A = the error, carry = set for an error
.proc StartDesk
    ldx #TOOL_DESK_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Scrap Manager.
;; Out: A = the error, carry = set for an error
.proc StartScrap
    ldx #TOOL_SCRAP_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Sound Tool Set.
;; Out: A = the error, carry = set for an error
.proc StartSound
    lda StartUpTools::ToolsSeen
    and #START_HAS_SEQUENCER
    bne Return
    lda #8
    jsr TakePages
    ldx #TOOL_SOUND_START_UP
    jsl ToolDispatcher

    ;; The Note Sequencer starts it itself.
    Return:
    rts
.endproc

;; Starts the Note Synthesizer.
;; Out: A = the error, carry = set for an error
.proc StartNoteSynthesizer
    lda StartUpTools::ToolsSeen
    and #START_HAS_SEQUENCER
    bne Return
    lda #0
    pha
    pha
    pha
    ldx #TOOL_NS_START_UP
    jsl ToolDispatcher

    ;; The Note Sequencer starts it itself.
    Return:
    rts
.endproc

;; Leaves the Memory Manager as it is: the program itself shuts it down.
;; Keeps: A, X, Y
.proc KeepMemory
    rts
.endproc

;; Shuts down the Note Synthesizer. An error is lost.
;; Out: carry = clear
.proc StopNoteSynthesizer
    ldx #TOOL_NS_SHUT_DOWN
    jsl ToolDispatcher
    clc
    rts
.endproc

;; Shuts down the Sound Tool Set. An error is lost.
;; Out: carry = clear
.proc StopSound
    ldx #TOOL_SOUND_SHUT_DOWN
    jsl ToolDispatcher
    clc
    rts
.endproc

;; Starts the MIDI Tool Set.
;; Out: A = the error, carry = set for an error
.proc StartMidi
    pei (StartUpTools::UserId)
    lda #32
    jsr TakePages
    ldx #TOOL_MIDI_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Note Sequencer.
;; Out: A = the error, carry = set for an error
.proc StartNoteSequencer
    lda #26
    jsr TakePages
    lda StartUpTools::ToolsSeen
    and #START_HAS_MIDI
    beq HaveMode
    lda #SEQUENCER_MIDI_MODE

    ;; The mode, the rate and the increment.
    HaveMode:
    pha
    pea 0
    pea 20
    ldx #TOOL_SEQ_START_UP
    jsl ToolDispatcher
    bcs Return
    ldx #TOOL_STOP_INTS
    jsl ToolDispatcher

    ;; Returns.
    Return:
    rts
.endproc

;; Starts the ACE Tool Set.
;; Out: A = the error, carry = set for an error
.proc StartCompression
    lda #29
    jsr TakePages
    ldx #TOOL_ACE_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts SANE.
;; Out: A = the error, carry = set for an error
.proc StartNumerics
    lda #10
    jsr TakePages
    ldx #TOOL_SANE_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the video overlay tools.
;; Out: A = the error, carry = set for an error
.proc StartVideoOverlay
    ldx #TOOL_VD_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Print Manager.
;; Out: A = the error, carry = set for an error
.proc StartPrinting
    pei (StartUpTools::UserId)
    lda #19
    jsr TakePages
    ldx #TOOL_PM_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the Font Manager.
;; Out: A = the error, carry = set for an error
.proc StartFonts
    pei (StartUpTools::UserId)
    lda #27
    jsr TakePages
    ldx #TOOL_FM_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Starts the TextEdit Tool Set.
;; Out: A = the error, carry = set for an error
.proc StartTextEdit
    pei (StartUpTools::UserId)
    lda #34
    jsr TakePages
    ldx #TOOL_TE_START_UP
    jsl ToolDispatcher
    rts
.endproc

;; Disposes of a handle.
;; In: A = its low word, X = its high word
.proc DisposeOfHandle
    phx
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    rts
.endproc
