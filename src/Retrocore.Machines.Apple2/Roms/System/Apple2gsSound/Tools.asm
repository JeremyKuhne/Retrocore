; retrocore: style=strict
;; The table of the tool set, and the start and end of the tools ($3E00-$407A).

;; The functions of the Toolbox's Sound Tool Set, tool set 8: the count of entries with this one, and each function's
;; address less one. Functions 7 and 8 have no job.
SoundFunctions:
    .dword (SoundFunctionsEnd - SoundFunctions) / 4
    .dword FIRMWARE_BANK + BootSoundTools - 1
    .dword FIRMWARE_BANK + StartSoundTools - 1
    .dword FIRMWARE_BANK + StopSoundTools - 1
    .dword FIRMWARE_BANK + GetSoundVersion - 1
    .dword FIRMWARE_BANK + ResetSoundTools - 1
    .dword FIRMWARE_BANK + GetSoundStatus - 1
    .dword FIRMWARE_BANK + BootSoundTools::IgnoreSoundCall - 1
    .dword FIRMWARE_BANK + BootSoundTools::IgnoreSoundCall - 1
    .dword FIRMWARE_BANK + WriteSoundBlock - 1
    .dword FIRMWARE_BANK + ReadSoundBlock - 1
    .dword FIRMWARE_BANK + GetRoutineTable - 1
    .dword FIRMWARE_BANK + ReadVolume - 1
    .dword FIRMWARE_BANK + ChangeVolume - 1
    .dword FIRMWARE_BANK + StartGenerator - 1
    .dword FIRMWARE_BANK + StopGenerators - 1
    .dword FIRMWARE_BANK + GetActiveGenerators - 1
    .dword FIRMWARE_BANK + GetGeneratorStatus - 1
    .dword FIRMWARE_BANK + SetMasterHandler - 1
    .dword FIRMWARE_BANK + SetUserHandler - 1
    .dword FIRMWARE_BANK + GetDoneStatus - 1
.if ROM_VERSION = 3
    .dword FIRMWARE_BANK + SetUpGenerator - 1
    .dword FIRMWARE_BANK + StartSetGenerators - 1
    .dword FIRMWARE_BANK + WriteChipRegisters - 1
    .dword FIRMWARE_BANK + ReadChipRegisters - 1
.endif

;; The byte after <SoundFunctions>.
SoundFunctionsEnd:

;; Ends a function: takes its arguments from the stack, and returns to the dispatcher. This entry gives no error, and
;; takes the caller's page zero from the stack.
;; In: Y = the bytes of the arguments
;; Entry:
;;   LeaveGood = for a function that has not put the page on the stack
;;   LeaveWithError = takes the page, and gives the error in X
;;   LeaveWithErrorOnly = gives the error in X, and does not take the page
;; Out: A = 0 or the error, carry = set for an error
.proc LeaveSoundCall
    pld

    ;; No error.
    LeaveGood:
    ldx #0
    bra LeaveWithErrorOnly

    ;; Takes the caller's page zero.
    LeaveWithError:
    pld

    ;; X gets the bytes of the arguments, and Y the error.
    LeaveWithErrorOnly:
    tya
    txy
    tax
    cpx #0
    beq GiveError

    ; Moves the two return addresses up, over the arguments.
    php
    phd
    tsc
    pha
    pld
    lda 8,s
    sta 8,x
    lda 6,s
    sta 6,x
    lda 4,s
    sta 4,x

    ; The stack's pointer goes over the arguments too.
    tsc
    sta 4,s
    txa
    clc
    adc 4,s
    adc #3
    pld
    plp
    tcs

    ;; The error, or 0.
    GiveError:
    tya
    cmp #1
    bcc Return
    ora #SOUND_ERRORS

    ;; Returns.
    Return:
    rtl
.endproc

;; SoundBootInit: fills the sound RAM, clears the tools' memory and stops the oscillators. In ROM 01 and ROM 03
;; <StopSoundTools> goes to `ClearToolMemory` in it, with the caller's flags on the stack.
;; Entry:
;;   LeaveNoArguments = makes A 16 bits wide, and returns from a function without arguments
;;   IgnoreSoundCall = the functions that do nothing
;; Out: A = 0, carry = clear
.proc BootSoundTools
.if ROM_VERSION = 0
    ldx #TOOL_MEMORY_SIZE - 1
.else
    php
    sei
.if ROM_VERSION = 3

    ; The MIDI tools' poll does nothing until they are started. The same opcode goes over the address of the printer
    ; port's input queue.
    lda #RTL_OPCODE
    sta MidiPollVector
    sta QueueBuffer
.endif
    jsr FillSoundMemory

    ;; Clears the memory.
    ClearToolMemory:
    ldx #TOOL_MEMORY_SIZE - 1
.endif
    lda #0
    sep #%00100000

    ;; Clears a byte.
    ClearByte:
    .a8
    sta ToolVolume,x
    dex
    bpl ClearByte

    ; Takes the machine's volume.
    lda SoundVolume
    asl a
    asl a
    asl a
    asl a
    sta ToolVolume
    lda NoSoundChip
.if ROM_VERSION = 0

    ; It comes back to <LeaveNoArguments>.
    beq PrepareSoundChip
.else
    bne WithoutChip
    jsr PrepareSoundChip

    ;; Goes there at once when there is no sound chip.
    WithoutChip:
    plp
.endif

    ;; Makes A wide.
    LeaveNoArguments:
    rep #%00100000

    ;; Returns.
    IgnoreSoundCall:
    .a16
    ldy #0
    jmp LeaveSoundCall::LeaveGood
.endproc

;; Has the sound chip run all its oscillators, stops them, and sends their interrupts to <ReportUnclaimedInterrupt>.
;;
;; ROM 00 does not send them anywhere: it fills the sound RAM here, and goes back into <BootSoundTools>, which ends
;; there.
;; Out: A = 16 bits wide
.proc PrepareSoundChip
    .a8
    lda #SOUND_ADDRESS_STEP
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl

    ; All the oscillators run.
    lda #SOUND_CHIP_ENABLE
    sta l:SLOW_BANK + SoundAddress
    lda #2 * (OSCILLATORS - 1)
    sta l:SLOW_BANK + SoundData
    jsr StopOscillators
.if ROM_VERSION = 0

    ; The sound RAM from address 0. X is 0 from <StopOscillators>, so the loop fills all 64 KB.
    lda #0
    sta l:SLOW_BANK + SoundAddress
    sta l:SLOW_BANK + SoundAddress + 1
    lda #SOUND_MEMORY | SOUND_ADDRESS_STEP
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl
    lda #SOUND_ZERO

    ;; Fills a byte.
    FillByte:
    sta l:SLOW_BANK + SoundData
    inx
    bne FillByte
    bra BootSoundTools::LeaveNoArguments
.else
    rep #%00100000
    .a16
    lda #ReportUnclaimedInterrupt

    ; The two vectors in bank $E1 go to <ReportUnclaimedInterrupt>, and the machine's vector for the sound chip too.
    sta UnclaimedVector + 1
    sta UserSoundVector + 1
    sep #%00100000
    .a8
    lda #.bankbyte(FIRMWARE_BANK)
    sta UnclaimedVector + 3
    sta UserSoundVector + 3
    lda #JMP_LONG_OPCODE
    sta UnclaimedVector
    sta UserSoundVector
    rep #%00100000
    .a16
    pea VECTOR_SOUND
    pea .bankbyte(FIRMWARE_BANK)
    pea ReportUnclaimedInterrupt
    ldx #TOOL_SET_VECTOR
    jsl ToolDispatcher
    rts
.endif
.endproc

;; Stops the oscillators and clears their registers and their interrupts. The flags stay. ROM 00 leaves the pitches and
;; the waves' addresses and sizes as they are.
.proc StopOscillators
    .a8
    php
    sei
    lda #SOUND_ADDRESS_STEP
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl

.if ROM_VERSION != 0
    ; The pitches.
    lda #SOUND_CHIP_PITCHES_HIGH
    sta l:SLOW_BANK + SoundAddress
    lda #0
    jsr FillRow
    lda #SOUND_CHIP_PITCHES
    sta l:SLOW_BANK + SoundAddress
    lda #0
    jsr FillRow
.endif

    ; The volumes.
    lda #SOUND_CHIP_VOLUMES
    sta l:SLOW_BANK + SoundAddress
    lda #0
    sta ToolByteDB1
.if ROM_VERSION != 0
    jsr FillRow

    ; The addresses of the waves.
    lda #SOUND_CHIP_WAVES
    sta l:SLOW_BANK + SoundAddress
    lda #0
    jsr FillRow

    ; The sizes of the waves.
    lda #SOUND_CHIP_WAVE_SIZES
    sta l:SLOW_BANK + SoundAddress
    lda #0
.endif
    jsr FillRow

    ; The controls: stopped.
    lda #SOUND_CHIP_CONTROLS
    sta l:SLOW_BANK + SoundAddress
    lda #OSCILLATOR_HALTED
    jsr FillRow
    lda SoundVolume
.if ROM_VERSION != 0
    and #%00001111
.endif
    sta l:SLOW_BANK + SoundControl
    lda #SOUND_CHIP_INTERRUPT
    sta l:SLOW_BANK + SoundAddress
    lda l:SLOW_BANK + SoundData
    ldx #34

    ;; Each read clears the interrupt of an oscillator.
    ReadInterrupt:
    lda l:SLOW_BANK + SoundData
    dex
    bne ReadInterrupt
    plp
    rts
.endproc
.a16

;; Puts A in the registers of a row, one for each oscillator. <SoundAddress> is at the first.
;; In: A = the byte
.proc FillRow
    .a8
    ldx #OSCILLATORS

    ;; Fills a register.
    NextRegister:
    sta l:SLOW_BANK + SoundData
    dex
    bne NextRegister
    rts
.endproc
.a16

;; SoundStartUp: gives the tools the page of bank 0 that the caller has for them, and has <HandleSoundInterrupt> take
;; the sound chip's interrupts.
;; The stack has the page's address.
;; Out: A = 0 or the error, carry = set for an error
.proc StartSoundTools
    lda NoSoundChip
    and #$00FF
    beq CheckTools
    ldx #SOUND_ERROR_NO_CHIP
    ldy #2
    jmp LeaveSoundCall::LeaveWithErrorOnly

    ;; There is a sound chip.
    CheckTools:
    jsr CheckStarted
    beq TakePage
    ldx #SOUND_ERROR_STARTED
    ldy #2
    jmp LeaveSoundCall::LeaveWithErrorOnly

    ; Nothing comes here.
.if ROM_VERSION = 0
    sep #%00100000
    .a8
    lda #$FF
    sta ToolsStarted
.endif
    rep #%00100000
    .a16

    ;; The tools were not started.
    TakePage:
    lda 7,s
    sta ToolPage

    ; Tells the Tool Locator the page, which comes in A with every call then.
    pea 0
    pea SOUND_TOOLS
    pea 0
    pha
    ldx #TOOL_SET_PAGE
    jsl ToolDispatcher

    ; Clears the page up to <GENERATOR_PAGE_END>.
    phd
    lda ToolPage
    tcd
    ldx #GENERATOR_PAGE_END
    sep #%00100000
    .a8
    lda #0

    ;; Clears a byte of the page.
    ClearPage:
    sta 0,x
    dex
    bpl ClearPage
    pld
    lda #$FF
    sta ToolsStarted
    sta ToolStatus
    rep #%00100000
    .a16
.if ROM_VERSION = 0

    ; <UserSoundVector> goes to <ReportUnclaimedInterrupt>.
    lda #ReportUnclaimedInterrupt
    sta UserSoundVector + 1
    sep #%00100000
    .a8
    lda #.bankbyte(FIRMWARE_BANK)
    sta UserSoundVector + 3
    lda #JMP_LONG_OPCODE
    sta UserSoundVector
    rep #%00100000
    .a16
.endif

    ; The interrupts of the sound chip come to <HandleSoundInterrupt>.
    pea .bankbyte(FIRMWARE_BANK)
    pea HandleSoundInterrupt
    ldx #TOOL_SET_SOUND_HANDLER
    jsl ToolDispatcher
    ldy #2
    jmp LeaveSoundCall::LeaveGood
.endproc

;; Stops the machine with <SOUND_ERROR_UNCLAIMED>: nobody handles the sound chip's interrupt.
.proc ReportUnclaimedInterrupt
    rep #%00110000
    pea SOUND_ERRORS | SOUND_ERROR_UNCLAIMED
.if ROM_VERSION = 0

    ; There is no message, so the Toolbox shows its own.
    pea 0
    pea 0
.else
    pea .bankbyte(FIRMWARE_BANK)
    pea UnclaimedMessage
.endif
    ldx #TOOL_SYSTEM_FAILURE
    jsl ToolDispatcher
.if ROM_VERSION = 0

    ;; Stops there.
    Stop:
    bra Stop

    ; Nothing comes here.
    sec
    rti
.endif
.endproc

.if ROM_VERSION != 0
;; The message of <ReportUnclaimedInterrupt>, with its count of characters first.
UnclaimedMessage:
    .byte UnclaimedMessageEnd - UnclaimedMessage - 1
    .byte $00, $0D, $00, $0A, $00, $0A, $00, $0A, $00, $0A, $00, $0A, $00
    .byte "      Unclaimed Sound Interrupt "

;; The byte after <UnclaimedMessage>.
UnclaimedMessageEnd:
.endif

;; Looks whether the tools are started.
;; Out: zero = clear when they are
.proc CheckStarted
    sep #%00100000
    .a8
    lda ToolsStarted
    rep #%00100000
    .a16
    rts
.endproc

;; SoundShutDown: gives the page of bank 0 back, and goes on as <BootSoundTools> does. ROM 00 clears the tools' memory
;; here, takes the machine's volume, stops the oscillators, and gives the page back last.
;; Out: A = 0, carry = clear
.proc StopSoundTools
.if ROM_VERSION = 0
    rep #%00110000

    ; Clears the tools' memory, as <BootSoundTools> does.
    ldx #TOOL_MEMORY_SIZE - 1
    lda #0
    sep #%00100000

    ;; Clears a byte.
    ClearByte:
    .a8
    sta ToolVolume,x
    dex
    bpl ClearByte

    ; Takes the machine's volume.
    lda SoundVolume
    asl a
    asl a
    asl a
    asl a
    sta ToolVolume
    jsr ReleasePage
    ldy #0
    jmp LeaveSoundCall::LeaveGood

    ;; Stops the oscillators, and tells the Tool Locator that the tools have no page.
    ReleasePage:
    sep #%00100000
    jsr StopOscillators
    rep #%00100000
    .a16
.else
    php
    sei
.endif
    lda #0
    pea 0
    pea SOUND_TOOLS
    pea 0
    pha
    ldx #TOOL_SET_PAGE
    jsl ToolDispatcher
.if ROM_VERSION = 0
    rts
.else
    brl BootSoundTools::ClearToolMemory
.endif
.endproc

;; SoundVersion: puts the version in the caller's result.
;; Out: A = 0, carry = clear
.proc GetSoundVersion
    lda #SOUND_VERSION
    sta 7,s
    ldy #0
    jmp LeaveSoundCall::LeaveGood
.endproc

;; SoundReset: stops the oscillators.
;; Out: A = 0, carry = clear
.proc ResetSoundTools
    sep #%00100000
    .a8
    jsr StopOscillators
    rep #%00100000
    .a16
    ldy #0
    jmp LeaveSoundCall::LeaveGood
.endproc

;; GetTableAddress: puts the address of <SoundRoutines> in the caller's result.
;; Out: A = 0, carry = clear
.proc GetRoutineTable
    lda #SoundRoutines
    sta 7,s
    lda #.bankbyte(FIRMWARE_BANK)
    sta 9,s
    jmp BootSoundTools::LeaveNoArguments
.endproc
