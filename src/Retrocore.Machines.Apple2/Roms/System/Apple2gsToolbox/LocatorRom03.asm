; retrocore: style=strict
;; What ROM 03 adds to the Tool Locator ($07C6-$0B88): the calls that load a tool set from the system disk, the
;; default tool pointer table, and <PatchedRoutines>. The sound for the credits is here too.

;; Plays the credits' sound with the first sound generator. It starts the Sound Tools when they aren't started.
;; Out: A = the error of SoundStartUp or of FFStartSound, or 0, M and X as the caller has them
.proc PlayCreditsSound
    .a8
    .i8
    php
    rep #%00110000
    .a16
    .i16
    pea 0
    ldx #TOOL_SOUND_TOOL_STATUS
    jsl ToolDispatcher
    pla
    bne Started
    pea SOUND_PAGE
    ldx #TOOL_SOUND_START_UP
    jsl ToolDispatcher
    bcs Return

    ;; They are started: stops all the sounds, and has the volume at 8 or more.
    Started:
    pea $7FFF
    ldx #TOOL_FF_STOP_SOUND
    jsl ToolDispatcher
    sep #%00100000
    .a8
    lda SoundVolume
    ora #SOUND_VOLUME_8
    sta SoundVolume
    rep #%00100000
    .a16
    pea CREDITS_GENERATOR
    pea FIRMWARE_BANK >> 16
    pea CreditsWave
    ldx #TOOL_FF_START_SOUND
    jsl ToolDispatcher

    ;; Returns.
    Return:
    plp
    .a8
    .i8
    rtl
.endproc
.a16
.i16

;; The first part of the credits' sound for FFStartSound: the wave's address and its pages, the frequency, where the
;; sound chip's memory has it, the size of the buffer there, the next wave, and the volume.
CreditsWave:
    .dword CreditsSound1
    .word 12, $F6, 0, $0F
    .dword FIRMWARE_BANK + CreditsWave2
    .word $FF

;; The rest of it.
CreditsWave2:
    .dword CreditsSound2
    .word 31, $F6, 0, $0F
    .dword 0
    .word $FF

;; LoadTools: loads each tool set of a list that isn't there already, or is too old. The list has a word with the
;; number of the sets, and the number and the lowest version of each.
;; Out: A = 0 or the first error, carry = set for an error
.proc LoadTools
    ;; The number of sets that are done.
    Count = $01

    ;; What <LoadToolSet> takes for the memory.
    Special = $03

    ;; The address of the next set's entry in the list.
    Entry = $05

    ;; The address of the list.
    List = $11

    phd
    lda #0
    pha
    pha
    pha
    pha
    tsc
    tcd
    jsl IncrementBusyVector
    phb
    phk
    plb
    jsr ChooseMemory
    sta Special
    lda List
    clc
    adc #2
    sta Entry
    lda List + 2
    adc #0
    sta Entry + 2

    ;; Is there another set?
    Next:
    lda Count
    cmp [List]
    bcs Loaded
    pha
    lda [Entry]
    pha
    ldy #2
    lda [Entry],y
    pha
    pei (Special)
    jsr LoadToolSet
    plx
    stx Special
    bcs Finish
    lda Entry
    clc
    adc #4
    sta Entry
    lda Entry + 2
    adc #0
    sta Entry + 2
    inc Count
    bra Next

    ;; All of them are there.
    Loaded:
    lda #0

    ;; Ends with the error.
    Finish:
    plb
    tax
    ply
    ply
    ply
    ply
    jml FIRMWARE_BANK + ReturnBusy4::PullPageWithError
.endproc

;; LoadOneTool: loads a tool set that isn't there already, or is too old.
;; Out: A = 0 or the error, carry = set for an error
.proc LoadOneTool
    ;; The lowest version that will do.
    Version = $09

    ;; The tool set's number.
    ToolSet = $0B

    phd
    tsc
    tcd
    jsl IncrementBusyVector
    phb
    phk
    plb
    pha
    pei (ToolSet)
    pei (Version)
    jsr ChooseMemory
    pha
    jsr LoadToolSet
    plx
    plb
    tax
    jml FIRMWARE_BANK + ReturnBusy4::PullPageWithError
.endproc

;; UnloadOneTool: gives a tool set the entry of the default tool pointer table back, and lets go of the one that was
;; loaded.
;; Out: A = the last thing <ResetToolSet> had in it, carry = set when it isn't 0
.proc UnloadOneTool
    ;; The tool set's number, before the direct page.
    ToolSet = $07

    jsl IncrementBusyVector
    lda ToolSet,s
    jsr EnterTables
    sta EnterTables::ToolSet
    jsr ResetToolSet
    jsr LeaveTables
    tax
    ldy #2
    jml ToBusyStrip
.endproc

;; SetDefaultTPT: makes a copy of the system's tool pointer table the default one, so that a patch stays when a
;; program ends.
;; Out: A = 0, carry = clear
.proc SetDefaultTPT
    jsl IncrementBusyVector
    jsr EnterTables
    lda EnterTables::Defaults
    ora EnterTables::Defaults + 2
    beq MakeCopy
    pha
    pha
    pei (EnterTables::Defaults + 2)
    pei (EnterTables::Defaults)
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; The old copy is gone: makes a block of the table's size.
    MakeCopy:
    lda [EnterTables::Tools]
    asl a
    asl a
    ldx #ATTRIBUTE_LOCKED | ATTRIBUTE_NO_SPECIAL
    jsr MakeTable::AnyAttributes
    sta EnterTables::Defaults
    stx EnterTables::Defaults + 2
    lda [EnterTables::Defaults]
    tax
    ldy #2
    lda [EnterTables::Defaults],y
    sta EnterTables::Defaults + 2
    sta DefaultTools + 2
    stx EnterTables::Defaults
    txa
    sta DefaultTools
    lda [EnterTables::Tools]
    asl a
    asl a
    tay
    dey
    dey

    ;; Copies a word of the table.
    CopyNext:
    lda [EnterTables::Tools],y
    sta [EnterTables::Defaults],y
    dey
    dey
    bpl CopyNext
    jsr LeaveTables
    ldx #0
    ldy #0
    jml ToBusyStrip
.endproc

;; Finds out whether a tool set may load into the special memory, the banks with the screens.
;; Out: A = 0 if it may, as on a machine with 256 KB or with little free memory, or <LOAD_NO_SPECIAL>
.proc ChooseMemory
    pha
    pha
    ldx #TOOL_TOTAL_MEM
    jsl ToolDispatcher
    pla
    pla
    cmp #MEMORY_BANKS_4
    beq Any
    pha
    pha
    ldx #TOOL_FREE_MEM
    jsl ToolDispatcher
    pla
    pla
    cmp #MEMORY_BANKS_3
    bcc Any
    lda #LOAD_NO_SPECIAL
    rts

    ;; It may.
    Any:
    lda #0
    rts
.endproc

;; Makes sure that a tool set is there and new enough. When it isn't, it has the System Loader start the copy that is
;; still in memory, or load the file, and sets the tool set's table. The parameters come off the stack, but for the
;; last word, which gets the new <LoadToolSet::Special>.
;;
;; A bug of Apple's: before it loads the set it compares the error with <LOADER_TOOLS>, and not the set's number.
;; Out: A = 0 or the error, carry = set for an error
.proc LoadToolSet
    ;; The handle of the file's path, or 0.
    PathHandle = $01

    ;; The path's address.
    Path = $05

    ;; 0 when the set may be in the special memory, or <LOAD_NO_SPECIAL>.
    Special = $0D

    ;; The lowest version that will do.
    Version = $0F

    ;; The tool set's number.
    ToolSet = $11

    ;; What <Special> is for the next set.
    NextSpecial = $13

    phd
    lda #0
    pha
    pha
    pha
    pha
    tsc
    tcd
    jsr CheckVersion
    bcc Finish
    cmp #LOADER_TOOLS
    beq CheckAgain
    lda ToolSet
    jsr MakeToolId
    phx
    phx
    phx
    phx
    phx
    pha
    ldx #TOOL_RESTART
    jsl ToolDispatcher
    bcc Restarted
    pla
    pla
    pla
    pla
    pla
    jsr MakePath
    bcs Finish
    ldx Special
    beq LoadAnywhere
    jsr LoadFile
    bcc SetTable
    cmp #ERROR_NO_MEMORY
    bne Finish
    stz Special
    ldx Special

    ;; Loads it, with the special memory if it has to.
    LoadAnywhere:
    jsr LoadFile
    bcs Finish
    bcc SetTable

    ;; A copy was still in memory: takes its address off the stack.
    Restarted:
    pla
    plx
    ply
    pla
    pla

    ;; Sets the set's function pointer table, whose address is in X and Y.
    SetTable:
    pea 0
    pei (ToolSet)
    phy
    phx
    ldx #TOOL_SET_TS_PTR
    jsl ToolDispatcher
    bcs Finish

    ;; Is it new enough now?
    CheckAgain:
    jsr CheckVersion

    ;; Frees the path, if there is one.
    Finish:
    ldx Special
    stx NextSpecial
    pha
    lda PathHandle
    ora PathHandle + 2
    beq Return
    pei (PathHandle + 2)
    pei (PathHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Takes the frame and the parameters off the stack.
    Return:
    pla
    plx
    plx
    plx
    plx
    pld
    ply
    plx
    plx
    plx
    phy
    cmp #1
    rts
.endproc

;; Has the System Loader load the tool set's file.
;; Out: X = the low word of its address, Y = the high word, A = 0 or the error, carry = set for an error
.proc LoadFile
    ;; The last word of the results, which the error replaces.
    LastWord = $09

    lda LoadToolSet::ToolSet
    jsr MakeToolId
    phx
    phx
    phx
    phx
    phx
    pha
    pei (LoadToolSet::Path + 2)
    pei (LoadToolSet::Path)
    pei (LoadToolSet::Special)
    ldx #TOOL_INITIAL_LOAD
    jsl ToolDispatcher
    sta LastWord,s
    pla
    plx
    ply
    pla
    pla
    rts
.endproc

;; Asks the tool set for its version, and compares it with <LoadToolSet::Version>. Bit 15 of the set's, for a
;; version that isn't finished, doesn't count.
;; Out: A = 0 or the error, carry = set for an error
.proc CheckVersion
    ;; The set's version.
    Found = $01

    ;; One byte of it.
    Part = $03

    pha
    pha
    lda LoadToolSet::ToolSet
    ora #FUNCTION_VERSION
    tax
    jsl ToolDispatcher
    bcs Return
    lda Found,s
    and #$7FFF
    sta Found,s
    and #$FF00
    sta Part,s
    lda LoadToolSet::Version
    and #$FF00
    cmp Part,s
    bcc Good
    beq CompareLow

    ;; It is lower.
    TooOld:
    lda #ERROR_OLD_TOOL_SET
    bra Return

    ;; The first numbers are the same: compares the rest.
    CompareLow:
    lda Found,s
    and #$00FF
    sta Part,s
    lda LoadToolSet::Version
    and #$00FF
    cmp Part,s
    beq Good
    bcs TooOld

    ;; It will do.
    Good:
    lda #0

    ;; Takes the version off the stack.
    Return:
    plx
    plx
    cmp #1
    rts
.endproc

;; Makes the path of the tool set's file, <ToolPath> with the number at its end.
;; Out: carry = set for an error, A = the error then
.proc MakePath
    lda #TOOL_PATH_SIZE
    ldx #ATTRIBUTE_LOCKED
    jsr MakeTable::AnyAttributes
    bcc HaveBlock
    rts

    ;; The block for it is there.
    HaveBlock:
    sta LoadToolSet::PathHandle
    stx LoadToolSet::PathHandle + 2
    lda [LoadToolSet::PathHandle]
    sta LoadToolSet::Path
    ldy #2
    lda [LoadToolSet::PathHandle],y
    sta LoadToolSet::Path + 2
    phb
    phk
    plb
    sep #%00110000
    .a8
    .i8
    ldy #TOOL_PATH_SIZE - 1

    ;; Copies a byte of it.
    CopyNext:
    lda a:ToolPath,y
    sta [LoadToolSet::Path],y
    dey
    bpl CopyNext
    rep #%00110000
    .a16
    .i16
    plb
    pei (LoadToolSet::ToolSet)
    lda LoadToolSet::Path
    clc
    adc #TOOL_PATH_SIZE - 3
    tax
    lda LoadToolSet::Path + 2
    bcc PutNumber
    inc a

    ;; Puts the number in the last three places, with spaces in front, and makes the first two of them zeros.
    PutNumber:
    pha
    phx
    pea 3
    pea 0
    ldx #TOOL_INT2_DEC
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    ldy #TOOL_PATH_SIZE - 3
    lda [LoadToolSet::Path],y
    cmp #' '
    bne Finish
    lda #'0'
    sta [LoadToolSet::Path],y
    iny
    lda [LoadToolSet::Path],y
    cmp #' '
    bne Finish
    lda #'0'
    sta [LoadToolSet::Path],y

    ;; The path is good.
    Finish:
    rep #%00110000
    .a16
    .i16
    clc
    rts
.endproc

;; The path of a tool set's file, with its length and without the number.
ToolPath:
    .byte TOOL_PATH_SIZE - 1, "*/system/tools/tool"

;; Gives each of the system's tool sets the entry of the default tool pointer table back.
.proc ResetTools
    jsr EnterTables
    lda #1
    sta EnterTables::ToolSet

    ;; Is there another set?
    Next:
    lda EnterTables::ToolSet
    cmp [EnterTables::Tools]
    bcs Finish
    jsr ResetToolSet
    inc EnterTables::ToolSet
    bra Next

    ;; Copies the count of the default table too.
    Finish:
    ldy #0
    jsr CopyEntry
    jsr LeaveTables
    rts
.endproc

;; Gives a tool set but the System Loader's the entry of the default tool pointer table back. When the default table
;; doesn't have it, it gets <NoFunctions>. Then it lets go of the set's memory, unless ProDOS 8 runs or it had the
;; default table's entry already.
;;
;; A bug of Apple's: Y isn't always 0 at the look at the system table's count, so that it compares the number with a
;; word from another place in the table.
.proc ResetToolSet
    lda EnterTables::ToolSet
    cmp #LOADER_TOOLS
    bne CheckDefault
    rts

    ;; Does the default table have it?
    CheckDefault:
    cmp [EnterTables::Defaults]
    bcc Compare
    cmp [EnterTables::Tools],y
    bcc SetNone
    rts

    ;; It doesn't.
    SetNone:
    lda EnterTables::ToolSet
    asl a
    asl a
    tay
    lda #NoFunctions
    sta [EnterTables::Tools],y
    lda #FIRMWARE_BANK >> 16
    iny
    iny
    sta [EnterTables::Tools],y
    bra LetGo

    ;; It does. Is the entry the same?
    Compare:
    lda EnterTables::ToolSet
    asl a
    asl a
    tay
    lda [EnterTables::Defaults],y
    cmp [EnterTables::Tools],y
    bne SetDefault
    iny
    iny
    lda [EnterTables::Defaults],y
    cmp [EnterTables::Tools],y
    bne SetDefault
    rts

    ;; It isn't.
    SetDefault:
    lda EnterTables::ToolSet
    asl a
    asl a
    tay
    jsr CopyEntry

    ;; Has the System Loader shut the set down. It can start again without a load.
    LetGo:
    lda SystemKind
    and #1
    beq Return
    pha
    lda EnterTables::ToolSet
    jsr MakeToolId
    pha
    pea KEEP_RESTARTABLE
    ldx #TOOL_USER_SHUT_DOWN
    jsl ToolDispatcher
    plx

    ;; Returns.
    Return:
    rts
.endproc

;; Makes a direct page on the stack with the two tables for a caller that has returned from it.
;; In: A = the tool set's number
;; Out: A = the same, Y = the same
.proc EnterTables
    ;; The caller's direct page.
    OldPage = $01

    ;; The address of the system's tool pointer table.
    Tools = $03

    ;; The address of the default one.
    Defaults = $07

    ;; The tool set's number.
    ToolSet = $0B

    plx
    tay
    pha
    pha
    pha
    pha
    pha
    phd
    tsc
    tcd
    lda SystemTools
    sta Tools
    lda SystemTools + 2
    sta Tools + 2
    lda DefaultTools
    sta Defaults
    lda DefaultTools + 2
    sta Defaults + 2
    phx
    tya
    rts
.endproc

;; Takes the direct page of <EnterTables> away.
;; Keeps: A
.proc LeaveTables
    plx
    pld
    ply
    ply
    ply
    ply
    ply
    phx
    rts
.endproc

;; Copies an entry of the default table to the system's.
;; In: Y = its place
.proc CopyEntry
    lda [EnterTables::Defaults],y
    sta [EnterTables::Tools],y
    iny
    iny
    lda [EnterTables::Defaults],y
    sta [EnterTables::Tools],y
    rts
.endproc

;; Makes the user ID of a tool set that is loaded.
;; In: A = the tool set's number
;; Out: A = the user ID
.proc MakeToolId
    and #$00FF
    ora #TOOL_SET_USER_ID
    rts
.endproc

;; Goes to a routine by its number times 2 in X. <ToolPatchVector> comes here, so that a patch can take the three
;; routines.
.proc PatchedRoutines
    jmp (PatchedRoutineTable,x)
.endproc

;; The jump for each routine. The last one stops the machine.
PatchedRoutineTable:
    .word GoToSendMessage, GoToActivate, GoToDeactivate, NoPatchedRoutine

;; Goes on with the Control Manager's <SendMessage>.
.proc GoToSendMessage
    jml SendMessageStart
.endproc

;; Goes on with the Window Manager's <Activate>.
.proc GoToActivate
    jml ActivateStart
.endproc

;; Goes on with the Window Manager's `Deactivate`.
.proc GoToDeactivate
    jml DeactivateStart
.endproc

;; Stops the machine, as there is no such routine.
NoPatchedRoutine:
    brk $11
