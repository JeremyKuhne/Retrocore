; retrocore: style=strict
;; TOS: THE START
;;
;; What runs after power-on and after a reset: the hardware, the memory's size, the system's variables, the exceptions'
;; vectors and the screen; then a disk's own program, the programs of its AUTO folder, and the desktop. Tos.asm
;; describes the system as a whole.

;; Starts the machine, after power-on, after a reset, after a change of the monitor and after an exception that nothing
;; handles. A cartridge can take over at once. Each routine gets its return address in A6, or <TestBank> in A5, as there
;; is no stack yet.
.proc Restart
    move #NO_INTERRUPTS,sr
    reset
    .if TOS_VERSION >= $104
    suba.l a5,a5
    .endif
    cmpi.l #CARTRIDGE_DIAGNOSTIC,[Cartridge]
    bne NoCartridge
    lea [NoCartridge,pc],a6
    jmp [CartridgeStart]

    ; A warm start keeps the memory controller's configuration.
    NoCartridge:
    lea [Known,pc],a6
    bra.w TestMemoryMarks
    Known:
    bne TryResetVector
    .if TOS_VERSION < $104
    move.b [memcntlr],[MemoryConfiguration]
    .else
    move.b [memcntlr,a5],[MemoryConfiguration - ADDRESSES,a5]
    .endif
.endproc

;; Goes first to the program that has left its address in <resvector>, at an even address below 16 MB. It can come back
;; to the address in A6.
.proc TryResetVector
    .if TOS_VERSION < $104
    suba.l a5,a5
    .endif
    cmpi.l #RESET_VALID,[resvalid,a5]
    bne SetUpHardware
    move.l [resvector,a5],d0
    tst.b [resvector,a5]
    bne SetUpHardware
    btst #0,d0
    bne SetUpHardware
    movea.l d0,a0
    lea [TryResetVector,pc],a6
    jmp [a0]
.endproc

;; Sets the sound chip's ports, the picture's timing and the colors. Memory that a start has already sized keeps its
;; size and is not tested.
;; Out: d5 = the end of the memory, when it is known, d6 = the memory controller's configuration, when it is known
.proc SetUpHardware
    .if TOS_VERSION < $104
    lea [SoundSelect],a0
    .else
    suba.l a5,a5
    lea [SoundSelect - ADDRESSES,a5],a0
    .endif
    move.b #7,[a0]
    move.b #$C0,[SoundChip::WRITE,a0]
    move.b #$E,[a0]
    move.b #7,[SoundChip::WRITE,a0] ; no drive is selected

    ; A machine for a country with 50 Hz has an odd number in the header's configuration. Its picture is set to that
    ; once the picture's last line has gone by.
    btst #0,[Header + 27,pc]
    beq SetColors
    lea [InStep,pc],a6
    bra.w WaitForLine
    InStep:
    .if TOS_VERSION < $104
    move.b #2,[SyncMode]
    .else
    move.b #2,[SyncMode - ADDRESSES,a5]
    .endif

    ; The colors are the usual ones.
    SetColors:
    .if TOS_VERSION < $104
    lea [Palette],a1
    .else
    lea [Palette - ADDRESSES,a5],a1
    .endif
    move.w #16 - 1,d0
    lea [StartColors,pc],a0
    NextColor:
    move.w [a0]+,[a1]+
    dbf d0,NextColor
    ; The screen is at $10000 until the memory's size is known.
    .if TOS_VERSION < $104
    move.b #TemporaryScreen >> 16,[ScreenHigh]
    .else
    move.b #TemporaryScreen >> 16,[ScreenHigh - ADDRESSES,a5]
    clr.b [ScreenMiddle - ADDRESSES,a5]
    .endif
    .if TOS_VERSION >= $106
    clr.b [ScreenLow - ADDRESSES,a5]
    .endif

    ; The memory's size stands if all marks are there.
    .if TOS_VERSION < $104
    move.b #0,[ScreenMiddle]
    suba.l a5,a5
    .endif
    move.b [memcntlr,a5],d6
    move.l [phystop,a5],d5
    lea [Tested,pc],a6
    bra.w TestMemoryMarks
    Tested:
    beq.w SetUpSystem
.endproc

;; Finds the size of the two banks of memory. With the memory controller set for two banks of 2 MB, a smaller bank
;; appears again and again in its 2 MB: a pattern at the bank's start shows again 512 bytes on in a bank of 128 KB, and
;; 1 KB on in a bank of 512 KB. An STE's memory controller repeats a bank after its own size instead, so TOS
;; looks 256 KB on and 512 KB on from 1.06 on. A second test then finds the end of the memory.
;; Out: d5 = the end of the memory, d6 = the memory controller's configuration
.proc SizeMemory
    clr.w d6
    .if TOS_VERSION < $104
    move.b #BANKS_2_MB,[MemoryConfiguration]
    .else
    move.b #BANKS_2_MB,[MemoryConfiguration - ADDRESSES,a5]
    .endif

    ; The pattern, at the start of both banks.
    movea.w #PATTERN_START,a0
    lea [BANK_BYTES + PATTERN_START],a1
    clr.w d0
    NextWord:
    move.w d0,[a0]+
    move.w d0,[a1]+
    add.w #PATTERN_STEP,d0
    cmpa.l #SMALLEST_REPEAT,a0
    bne NextWord

    ; Bank 1 first, and then bank 0, whose size goes in the configuration's higher bits.
    move.l #BANK_BYTES,d1
    NextBank:
    lsr.w #2,d6
    ; 128 KB?
    .if TOS_VERSION >= $106
    movea.l #STE_SMALLEST_REPEAT + PATTERN_START,a0
    .else
    movea.w #SMALLEST_REPEAT + PATTERN_START,a0
    .endif
    lea [After128K,pc],a5
    bra.w TestBank
    After128K:
    beq BankDone
    ; 512 KB?
    .if TOS_VERSION >= $106
    movea.l #2 * STE_SMALLEST_REPEAT + PATTERN_START,a0
    .else
    movea.w #2 * SMALLEST_REPEAT + PATTERN_START,a0
    .endif
    lea [After512K,pc],a5
    bra.w TestBank
    After512K:
    beq Is512K
    ; 2 MB, or no memory at all?
    movea.w #PATTERN_START,a0
    lea [After2MB,pc],a5
    bra.w TestBank
    After2MB:
    bne BankDone
    addq.w #4,d6
    Is512K:
    addq.w #4,d6
    BankDone:
    sub.l #BANK_BYTES,d1
    beq NextBank
    .if TOS_VERSION >= $106
    suba.l a5,a5
    move.b d6,[MemoryConfiguration - ADDRESSES,a5]
    .else
    move.b d6,[MemoryConfiguration]
    .endif
.endproc

;; Finds the end of the memory, in steps of 128 KB: a pattern is written below each end and read back, until it differs
;; or a bus error comes.
;; In: d0 = the pattern's first word, d6 = the memory controller's configuration, a5 = 0, needed from TOS 1.06 on
;; Out: d5 = the end of the memory
.proc FindMemoryEnd
    .if TOS_VERSION >= $102
    lea [TemporaryStack],a7
    .endif
    movea.l [BusErrorVector],a4

    ; A bus error ends the search too.
    lea [EndFound,pc],a0
    move.l a0,[BusErrorVector]
    move.w #END_PATTERN_STEP,d3
    move.l #SMALLEST_BANK,d7
    movea.l d7,a0
    NextStep:
    movea.l a0,a1
    move.w d0,d2
    moveq #END_PATTERN_WORDS - 1,d1
    NextWrite:
    move.w d2,-[a1]
    add.w d3,d2
    dbf d1,NextWrite
    movea.l a0,a1
    moveq #END_PATTERN_WORDS - 1,d1
    NextRead:
    cmp.w -[a1],d0
    bne EndFound
    clr.w [a1]
    add.w d3,d0
    dbf d1,NextRead
    adda.l d7,a0
    bra NextStep
    EndFound:
    suba.l d7,a0
    move.l a0,d5
    move.l a4,[BusErrorVector]

    .if TOS_VERSION < $106
    .if TOS_VERSION >= $104
    ; The screen goes to the top of the memory.
    suba.l a5,a5
    .endif
    .if TOS_VERSION >= $102
    move.l d5,d0
    sub.l #SCREEN_BYTES,d0
    lsr.w #8,d0
    .endif
    .if TOS_VERSION < $104
    .if TOS_VERSION >= $102
    move.b d0,[ScreenMiddle]
    .endif
    .else
    move.b d0,[ScreenMiddle - ADDRESSES,a5]
    .endif
    .if TOS_VERSION >= $102
    swap d0
    .endif
    .if TOS_VERSION < $104
    .if TOS_VERSION >= $102
    move.b d0,[ScreenHigh]
    .endif
    .else
    move.b d0,[ScreenHigh - ADDRESSES,a5]
    .endif

    ; Clears the memory from its end down to the system's variables.
    movea.l d5,a0
    move.l #FirstCleared,d4
    .if TOS_VERSION >= $102
    moveq #0,d0
    moveq #0,d1
    moveq #0,d2
    moveq #0,d3
    .endif
    .if TOS_VERSION < $102
    movem.l [ClearedLongs,pc],d0-d3
    .endif
    NextLongs:
    .if TOS_VERSION >= $102
    movem.l d0-d3,-[a0]
    movem.l d0-d3,-[a0]
    movem.l d0-d3,-[a0]
    .endif
    movem.l d0-d3,-[a0]
    cmpa.l d4,a0
    bne NextLongs
    suba.l a5,a5
    .else
    ; Clears the memory from the system's variables up.
    movea.l #FirstCleared,a0
    move.l d5,d4
    moveq #0,d0
    NextLongs:
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    cmpa.l d4,a0
    bne NextLongs
    .endif

    ; Marks the size as known.
    move.b d6,[memcntlr,a5]
    move.l d5,[phystop,a5]
    move.l #MEMORY_VALID,[memvalid,a5]
    move.l #MEMORY_VALID_2,[memval2,a5]
    .if TOS_VERSION >= $102
    move.l #$5555AAAA,[memval3,a5]
    .endif
    .if TOS_VERSION >= $106

    ; There is no more memory than the memory controller's.
    clr.l [ramtop]
    move.l #RAM_VALID,[ramvalid,a5]
    .endif
.endproc

;; Sets the system's variables and the exceptions' vectors, and starts the ports, the disks, the screen and the VDI's
;; lowest part. <StartPrograms> follows.
.proc SetUpSystem
    suba.l a5,a5

    ; Clears the system's own memory, but for its first part.
    .if TOS_VERSION < $102
    movea.w #$93A,a0
    .else
    movea.l #AutoReturn,a0
    .endif
    movea.l #SYSTEM_MEMORY_END,a1
    moveq #0,d0
    NextWord:
    move.w d0,[a0]+
    cmpa.l a0,a1
    bne NextWord

    ; Clears the screen, and shows it.
    movea.l [phystop,a5],a0
    suba.l #SCREEN_BYTES,a0
    .if TOS_VERSION < $104
    move.l a0,[_v_bas_ad,a5]
    move.b [_v_bas_ad + 1,a5],[ScreenHigh]
    move.b [_v_bas_ad + 2,a5],[ScreenMiddle]
    .endif
    move.w #SCREEN_BYTES / 16 - 1,d1
    .if TOS_VERSION >= $104
    move.l a0,[_v_bas_ad,a5]
    move.b [_v_bas_ad + 1,a5],[ScreenHigh - ADDRESSES,a5]
    move.b [_v_bas_ad + 2,a5],[ScreenMiddle - ADDRESSES,a5]
    .endif
    .if TOS_VERSION >= $106
    move.b [_v_bas_ad + 3,a5],[ScreenLow - ADDRESSES,a5]
    .endif
    NextLines:
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    dbf d1,NextLines

    ; The memory for programs starts after the system's: the AES's block says where, if there is one, and otherwise the
    ; ROM's header, whose fields are in the same order.
    movea.l [Header + 18,pc],a0
    cmpi.l #GEM_MAGIC,[a0]
    beq HasBlock
    lea [Header + 6,pc],a0
    HasBlock:
    .if TOS_VERSION < $104
    move.l [4,a0],[end_os]
    move.l [8,a0],[exec_os]
    .else
    move.l [4,a0],[end_os,a5]
    move.l [8,a0],[exec_os,a5]
    .endif

    ; The disks' vectors, and the printer's and the serial port's for printing a picture.
    move.l #FindDrives,[hdv_init,a5]
    move.l #TransferDisk,[hdv_rw,a5]
    move.l #GetDiskParameters,[hdv_bpb,a5]
    move.l #CheckMediaChange,[hdv_mediach,a5]
    move.l #LoadBootSector,[hdv_boot,a5]
    move.l #PrinterStatus,[prv_lsto,a5]
    move.l #PrinterOutput,[prv_lst,a5]
    move.l #SerialOutputStatus,[prv_auxo,a5]
    move.l #SerialOutput,[prv_aux,a5]
    move.l #DumpScreen,[scr_dump,a5]

    ; The memory for programs ends at the screen.
    move.l [_v_bas_ad,a5],[_memtop,a5]
    move.l [end_os,a5],[_membot,a5]

    ; The stack, and the variables that have a value at the start.
    lea [FirstStackEnd],a7
    move.w #BLANK_QUEUE_LONGS,[nvbls,a5]
    st [_fverify,a5]
    move.w #STEP_RATE_3_MS,[seekrate,a5]
    move.l #DiskBuffer,[_dskbufp,a5]
    move.w #$FFFF,[_prt_cnt,a5]
    move.l #RomStart,[_sysbase,a5]
    move.l #CallSavesEnd,[savptr,a5]
    move.l #DoNothing,[swv_vec,a5]
    .if TOS_VERSION < $104
    .if TOS_VERSION >= $102
    clr.l [_drvbits]
    .endif
    .else
    clr.l [_drvbits,a5]
    .endif
    .if TOS_VERSION >= $106
    move.l #PlayBell,[bell_hook,a5]
    move.l #ClickKey,[kcl_hook,a5]

    ; The STE's sound: none is played from the memory, and the volumes and the tone go to the chip on the Microwire
    ; bus. The data register is 0 again once a word is through.
    clr.w [SoundDmaControl - ADDRESSES,a5]
    lea [VolumeCommands,pc],a0
    move.w [a0]+,[MicrowireMask - ADDRESSES,a5]
    bra NextCommand
    VolumeCommands:
    Volumes
    SendCommand:
    move.w d0,[MicrowireData - ADDRESSES,a5]
    WaitForCommand:
    tst.w [MicrowireData - ADDRESSES,a5]
    bne WaitForCommand
    NextCommand:
    move.w [a0]+,d0
    bne SendCommand
    .elseif TOS_VERSION >= $104
    clr.w [longframe,a5]
    .endif
    .if TOS_VERSION >= $102
    bsr.w CopyHeader
    .endif
    .if TOS_VERSION >= $106

    ; The cookie jar. The first cookie is the processor, which is found by instructions that the older ones don't have:
    ; each illegal one leads to <ProcessorKnown>.
    lea [CookieJar],a0
    move.l a0,[p_cookies,a5]
    move.l #COOKIE_PROCESSOR,[a0]+
    moveq #0,d1
    movea.w #IllegalVector,a2
    movea.l [a2],a3
    movea.l a7,a1
    move.l #ProcessorKnown,[a2]
    .dbyt $42C0 ; move ccr,d0
    moveq #10,d1
    .dbyt $49C0 ; extb.l d0
    moveq #20,d1
    ; Only a 68030 keeps the bit that freezes the data cache.
    .dbyt $4E7A, $0002 ; movec cacr,d0
    bset #FREEZE_DATA_BIT,d0
    .dbyt $4E7B, $0002 ; movec d0,cacr
    .dbyt $4E7A, $0002 ; movec cacr,d0
    bclr #FREEZE_DATA_BIT,d0
    beq ProcessorKnown
    moveq #30,d1
    .dbyt $4E7B, $0002 ; movec d0,cacr
    ProcessorKnown:
    movea.l a1,a7
    move.l a3,[a2]
    move.l d1,[a0]+
    sne [longframe + 1]

    ; The Shifter and the machine: an STE's.
    move.l #COOKIE_SHIFTER,[a0]+
    move.l #STE_COOKIE,[a0]+
    move.l #COOKIE_MACHINE,[a0]+
    move.l #STE_COOKIE,[a0]+

    ; The sound: the sound chip, and the sound from the memory if the board's switch 7 says so. The switches, in the
    ; high byte of their word, are a cookie of their own.
    move.l #COOKIE_SOUND,[a0]+
    moveq #SOUND_CHIP,d1
    moveq #0,d0
    move.w [Switches - ADDRESSES,a5],d0
    lsr.w #8,d0
    btst #SOUND_SWITCH_BIT,d0
    sne d2
    and.b #SOUND_DMA,d2
    or.b d2,d1
    move.l d1,[a0]+
    move.l #COOKIE_SWITCHES,[a0]+
    move.l d0,[a0]+

    ; The end, with the jar's size in cookies.
    clr.l [a0]+
    move.l #COOKIES,[a0]+
    .endif

    ; The vectors. A diagnostic cartridge keeps those that it has set, but for the ones that the system uses itself.
    lea [Ignore,pc],a3
    lea [DoNothing,pc],a4
    cmpi.l #CARTRIDGE_DIAGNOSTIC,[Cartridge]
    beq HasDiagnostics

    ; From the bus error's on, each vector leads to <ReportCrash>, with its number in the high byte, which the 68000
    ; doesn't have on its bus.
    lea [ReportCrash,pc],a1
    adda.l #2 * VECTOR_NUMBER,a1
    lea [BusErrorVector],a0
    move.w #VECTORS - 1,d0
    NextVector:
    move.l a1,[a0]+
    adda.l #VECTOR_NUMBER,a1
    dbf d0,NextVector
    move.l a3,[DivideVector]
    HasDiagnostics:
    .if TOS_VERSION >= $102

    ; The interrupts' own vectors first go nowhere.
    moveq #7 - 1,d0
    lea [FirstInterruptVector,a5],a1
    NextInterrupt:
    move.l #Ignore,[a1]+
    dbf d0,NextInterrupt
    .endif
    move.l #BlankInterrupt,[BlankVector,a5]
    move.l #LineInterrupt,[LineVector,a5]
    move.l a3,[GemVector,a5]
    move.l #BiosTrap,[BiosVector,a5]
    move.l #XbiosTrap,[XbiosVector,a5]
    move.l #LineATrap,[LineAVector,a5]
    move.l a4,[etv_timer,a5]
    move.l #CriticAnswer,[etv_critic,a5]
    move.l a4,[etv_term,a5]

    ; The queue of the vertical blanking interrupt's routines is empty.
    lea [BlankQueue,a5],a0
    move.l a0,[_vblqueue,a5]
    move.w #BLANK_QUEUE_LONGS - 1,d0
    NextEntry:
    clr.l [a0]+
    dbf d0,NextEntry
    .if TOS_VERSION >= $102

    ; The character devices' routines.
    lea [CharacterRoutines],a0
    movea.w #xconstat,a1
    moveq #CHARACTER_VECTORS - 1,d0
    NextDevice:
    move.l [a0]+,[a1]+
    dbf d0,NextDevice
    .endif

    ; Starts the ports. From TOS 1.02 on the keyboard is reset here, with a wait for its answer; in TOS 1.00
    ; <SetUpPorts> does it.
    bsr.w SetUpPorts
    .if TOS_VERSION >= $102
    move.l #KeyboardReset,-[a7]
    move.w #RESET_COMMAND_BYTES - 1,-[a7]
    jsr [WriteKeyboard]
    addq.l #6,a7
    move.l #KEYBOARD_START_WAIT - 1,d0
    Wait:
    bsr.w Nothing
    dbf d0,Wait
    .endif

    ; The cartridges' applications that go before the screen is set up.
    moveq #CARTRIDGE_BEFORE_SCREEN,d0
    bsr.w RunCartridges

    ; The resolution: the high one if the monochrome monitor is there, and otherwise that which the Shifter has, with 3
    ; taken as 2.
    .if TOS_VERSION < $104
    move.b [Resolution],d0
    .else
    suba.l a5,a5
    move.b [Resolution - ADDRESSES,a5],d0
    .endif
    and.b #RESOLUTION_BITS,d0
    cmp.b #3,d0
    bne HasResolution
    moveq #2,d0
    HasResolution:
    .if TOS_VERSION < $104
    move.b d0,[sshiftmd]
    .else
    move.b d0,[sshiftmd,a5]
    .endif

    ; The monochrome monitor's line tells which is connected.
    .if TOS_VERSION < $104
    move.b [Mfp],d0
    .else
    move.b [Mfp - ADDRESSES,a5],d0
    .endif
    bmi HasMonitor
    lea [InHighResolution,pc],a6
    bra.w WaitForLine
    InHighResolution:
    .if TOS_VERSION < $104
    move.b #HIGH_RESOLUTION,[Resolution]
    move.b #HIGH_RESOLUTION,[sshiftmd]
    .else
    move.b #HIGH_RESOLUTION,[Resolution - ADDRESSES,a5]
    move.b #HIGH_RESOLUTION,[sshiftmd,a5]
    .endif

    ; The screen's text, and from TOS 1.02 on before it the blitter and the VDI's lowest part.
    HasMonitor:
    .if TOS_VERSION < $102
    jsr [StartScreenText]
    .else
    bsr.w FindBlitter
    jsr [StartDrawing]
    jsr [StartScreenText]
    .endif
    .if TOS_VERSION < $104
    cmpi.b #MEDIUM_RESOLUTION,[sshiftmd]
    .else
    cmpi.b #MEDIUM_RESOLUTION,[sshiftmd,a5]
    .endif
    bne HasColors
    ; Medium resolution has only four colors: the last, black, goes to the text's.
    .if TOS_VERSION < $104
    move.w [LastColor],[FourthColor]
    .else
    move.w [LastColor - ADDRESSES,a5],[FourthColor - ADDRESSES,a5]
    .endif

    ; A change of the monitor restarts the system.
    HasColors:
    move.l #Restart,[swv_vec,a5]

    ; Allows the interrupts.
    .if TOS_VERSION < $104
    move.w #1,[vblsem]
    .else
    move.w #1,[vblsem,a5]
    .endif
    ; The cartridges' applications that go before and after that.
    clr.w d0
    bsr.w RunCartridges
    move #INTERRUPTS_ON,sr
    moveq #CARTRIDGE_AFTER_START,d0
    bsr.w RunCartridges

    .if TOS_VERSION >= $106
    move.l #ReplaceStatusMove,[PrivilegeVector,a5]
    bra StartPrograms
    .endif
    ; Falls into StartPrograms up to TOS 1.04.
.endproc

.if TOS_VERSION >= $106
;; Empties the caches of a 68030's data and instructions. Nothing calls it.
;; Out: d0 = the caches' control register
;; Keeps: d1-d7, a0-a6
.proc EmptyCaches
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    .dbyt $4E7A, $0002 ; movec cacr,d0
    or.l #EMPTY_CACHES,d0
    .dbyt $4E7B, $0002 ; movec d0,cacr
    move [a7]+,sr
    rts
.endproc

;; The exception for a privileged instruction in user mode. `move sr,ea` is one from the 68010 on, where the 68000
;; allows it: the program's instruction is changed for good to `move ccr,ea`, which the 68000 doesn't have, and runs
;; again. Any other goes to <ReportCrash>.
;; In: a7 = the exception's frame
;; Keeps: d0-d7, a0-a6
.proc ReplaceStatusMove
    movem.l d0/a0,-[a7]
    ; The instruction's address, after the two registers and the status register.
    movea.l [2 * 4 + 2,a7],a0
    move.w [a0],d0
    and.w #EFFECTIVE_ADDRESS_MASK,d0
    cmp.w #MOVE_FROM_STATUS,d0
    bne IsOther
    move.b #MOVE_FROM_FLAGS >> 8,[a0]
    movem.l [a7]+,d0/a0
    rte
    IsOther:
    movem.l [a7]+,d0/a0
    jmp [ReportCrash + PRIVILEGE_ERROR * VECTOR_NUMBER]
.endproc
.endif

;; Starts GEMDOS, and then the programs: the start disk's own, those of its AUTO folder, and the first program.
.proc StartPrograms
    .if TOS_VERSION >= $106
    nop
    .endif

    ; GEMDOS. From TOS 1.02 on its date and time come from the clock chip, or else from the ROM's header. From TOS 1.04
    ; on the keyboard is never asked, though it was meant to be without a clock chip: <ReadClockAtStart> always leaves
    ; the carry flag clear.
    .if TOS_VERSION < $104
    bsr.w StartGemdos
    .else
    jsr [StartGemdos]
    .endif
    .if TOS_VERSION < $102

    ; The date is the ROM's own.
    move.w [Header + 28],-[a7]
    move.w #GEMDOS_TSETDATE,-[a7]
    trap #1
    addq.w #4,a7
    .elseif TOS_VERSION < $104
    move.w [Header + 28],[CurrentDate]
    bsr.w ReadClockAtStart
    .else
    move.w [Header + 28],[CurrentDate]
    jsr [ReadClockAtStart]
    bcc HasTime
    bsr.w GetKeyboardTime
    swap d0
    tst.b d0
    beq HasTime
    move.w d0,[CurrentDate]
    swap d0
    move.w d0,[CurrentTime]
    HasTime:
    .endif

    ; A disk's own program, a program that a reset keeps, and then the AUTO folder's.
    bsr.w StartFromDisk
    bsr.w StartFromHardDisk
    bsr.w RunResidentPrograms

    ; With <_cmdload>, the first program is COMMAND.PRG in the start disk's root.
    tst.w [_cmdload]
    beq RunDesktop
    .if TOS_VERSION < $102
    bsr.w ShowCursorNow
    .endif
    bsr.w RunAutoFolder
    .if TOS_VERSION >= $102
    move.l #RomStart,[_sysbase]
    .endif
    pea [EmptyText,pc]
    pea [EmptyText,pc]
    pea [CommandName,pc]
    clr.w -[a7]
    bra RunIt
    RunDesktop:
    bsr.w RunAutoFolder
    .if TOS_VERSION >= $102
    move.l #RomStart,[_sysbase]
    .endif

    ; The environment: `PATH=`, and the start disk's root, whose letter is to go in the place of the mark.
    lea [StartPath,pc],a0
    .if TOS_VERSION < $102
    movea.w #StartEnvironment,a1
    .else
    movea.l #StartEnvironment,a1
    .endif
    NextCharacter:
    cmpi.b #'#',[a0]
    bne NotMark
    movea.l a1,a2
    NotMark:
    move.b [a0]+,[a1]+
    bpl NextCharacter

    ; The mark was meant to become the start disk's letter, but this is the high byte of <_bootdev>, a word, and so it
    ; is always A.
    move.b [_bootdev],d0
    add.b #'A',d0
    move.b d0,[a2]

    ; The desktop: a program without a file, whose base page gets the ROM's address of the AES.
    pea [StartEnvironment]
    pea [EmptyText]
    pea [EmptyText,pc]
    move.w #5,-[a7]
    move.w #$4B,-[a7]
    trap #1
    adda.w #$E,a7
    movea.l d0,a0
    move.l [exec_os],[8,a0]
    pea [StartEnvironment]
    move.l a0,-[a7]
    pea [EmptyText,pc]
    move.w #4,-[a7]
    RunIt:
    move.w #$4B,-[a7]
    trap #1
    adda.w #$E,a7

    ; The first program has ended.
    jmp [Restart]
.endproc

;; The environment of the first program: `PATH=`, an entry whose mark is replaced by a drive's letter, and the end.
StartPath:
    .byte "PATH=", 0
    .byte "#:\", 0, 0
    .byte $FF

;; The program that runs in the desktop's place with <_cmdload>.
CommandName:
    .byte "COMMAND.PRG", 0

;; The desktop's name, which nothing uses.
DesktopName:
    .byte "GEM.PRG"

;; An empty text, for a name, a command line or an environment.
EmptyText:
    .byte 0
    .byte 0, 0

.if TOS_VERSION >= $102

;; The keyboard's command to reset itself.
KeyboardReset:
    .byte $80, $01

.endif

;; Starts the program in the start disk's boot sector, if it has one. <hdv_boot>'s routine reads the sector.
.proc StartFromDisk
    moveq #CARTRIDGE_BEFORE_BOOT,d0
    bsr.w RunCartridges
    movea.l [hdv_boot],a0
    jsr [a0]
    tst.w d0
    bne Nothing
    lea [DiskBuffer],a0
    jsr [a0]
.endproc

;; Does nothing: the shared `rts` of the start's waits.
.proc Nothing
    rts
.endproc

;; Looks for a hard disk's first sector, on each of the eight devices of its port, and runs its program if the sector's
;; words add up to <BOOT_CHECKSUM>. The disk's driver comes in this way.
;; Out: d7 = 0, if the programs keep D7, which has the device
.proc StartFromHardDisk
    ; The device's number, in the high three bits of the commands' first byte.
    moveq #0,d7
    .if TOS_VERSION >= $106
    ; The time, which nothing uses.
    move.l [_hz_200],-[a7]
    .endif
    NextDevice:
    .if TOS_VERSION >= $104
    suba.l a4,a4
    .endif
    bsr ReadHardDiskSector
    bne NotStartable

    ; The sum of the sector's words.
    .if TOS_VERSION < $104
    movea.l [_dskbufp],a0
    .else
    movea.l [_dskbufp,a4],a0
    .endif
    move.w #SECTOR_WORDS - 1,d1
    moveq #0,d0
    NextWord:
    add.w [a0]+,d0
    dbf d1,NextWord
    cmp.w #BOOT_CHECKSUM,d0
    bne NotStartable
    .if TOS_VERSION < $104
    movea.l [_dskbufp],a0
    .else
    movea.l [_dskbufp,a4],a0
    .endif
    jsr [a0]
    NotStartable:
    add.b #1 << 5,d7
    bne NextDevice
    .if TOS_VERSION >= $106
    addq.l #4,a7
    .endif
    rts
.endproc

;; Reads the first sector of a device on the hard disk's port into <_dskbufp>'s buffer. From TOS 1.04 on a bad status
;; gets a second try, but no answer doesn't.
;; In: d7 = the device, in the high three bits of the byte, a4 = 0, needed from TOS 1.04 on
;; Out: d0 = 0, or something else after an error; zero = set after none
.proc ReadHardDiskSector
    ; A5: the DMA chip's data. A6: its mode. From TOS 1.04 on, D5: the tries left.
    .if TOS_VERSION < $104
    lea [DmaMode],a6
    lea [DmaData],a5
    ; Keeps <WatchDrives> away from the DMA chip.
    st [flock]

    ; The buffer's address, the low byte first.
    move.l [_dskbufp],-[a7]
    move.b [3,a7],[DmaLow]
    move.b [2,a7],[DmaMiddle]
    move.b [1,a7],[DmaHigh]
    .else
    moveq #HARD_DISK_TRIES - 1,d5
    Again:
    lea [DmaMode - ADDRESSES,a4],a6
    lea [DmaData - ADDRESSES,a4],a5
    ; Keeps <WatchDrives> away from the DMA chip.
    st [flock,a4]

    ; The buffer's address, the low byte first.
    move.l [_dskbufp,a4],-[a7]
    move.b [3,a7],[DmaLow - ADDRESSES,a4]
    move.b [2,a7],[DmaMiddle - ADDRESSES,a4]
    move.b [1,a7],[DmaHigh - ADDRESSES,a4]
    .endif

    ; One sector is to come. The change of the direction clears the DMA chip.
    addq.w #4,a7
    move.w #DMA_DISK | DMA_COUNT,[a6]
    move.w #DMA_WRITE | DMA_DISK | DMA_COUNT,[a6]
    move.w #DMA_DISK | DMA_COUNT,[a6]
    move.w #1,[a5]

    ; The first byte of the command, with the line low that tells it from the others.
    move.w #DMA_DISK,[a6]
    move.b d7,d0
    or.b #HARD_DISK_READ,d0
    swap d0
    .if TOS_VERSION >= $102
    move.w #DMA_DISK | DMA_NOT_FIRST,d0
    .endif
    .if TOS_VERSION >= $106

    ; The disk may still be starting: a first byte has until ten seconds after the power came on to be answered, and
    ; at least <HARD_DISK_BYTE_PATIENCE> ticks. The other bytes get as long.
    move.l #HARD_DISK_START,d1
    sub.l [_hz_200],d1
    moveq #HARD_DISK_BYTE_PATIENCE,d2
    cmp.l d2,d1
    bgt HasBytePatience
    move.l d2,d1
    HasBytePatience:
    move.l d1,d2
    .endif
    .if TOS_VERSION < $102
    move.w #$88,d0
    .endif
    bsr SendHardDiskByte
    bne Failed

    ; The next four.
    moveq #4 - 1,d6
    lea [HardDiskCommand,pc],a0
    NextByte:
    move.l [a0]+,d0
    .if TOS_VERSION >= $106
    move.l d2,d1
    .endif
    bsr SendHardDiskByte
    bne Failed
    dbf d6,NextByte

    ; The last, which lets the DMA chip go, and the status.
    move.l #DMA_HARD_DISK_GO,[a5]
    .if TOS_VERSION >= $106
    ; The sector has until forty seconds after the power came on.
    move.l #HARD_DISK_DATA_START,d1
    sub.l [_hz_200],d1
    move.l #HARD_DISK_PATIENCE,d2
    cmp.l d2,d1
    bgt HasPatience
    move.l d2,d1
    HasPatience:
    .else
    move.w #HARD_DISK_PATIENCE,d1
    .endif
    bsr WaitForHardDisk
    bne Failed
    move.w #DMA_DISK | DMA_NOT_FIRST,[a6]
    move.w [a5],d0
    and.w #$FF,d0
    beq Done
    .if TOS_VERSION >= $104

    ; Another try, or none.
    dbf d5,Again
    .endif
    Failed:
    moveq #-1,d0
    Done:
    move.w #DMA_COMMAND,[a6]
    tst.b d0
    .if TOS_VERSION < $104
    sf [flock]
    .else
    sf [flock,a4]
    .endif
    rts
.endproc

;; The command's next four bytes, in the high words, each with the DMA chip's mode for what follows: sector 0, and one
;; sector.
HardDiskCommand:
    Long DMA_DISK | DMA_NOT_FIRST
    Long DMA_DISK | DMA_NOT_FIRST
    Long DMA_DISK | DMA_NOT_FIRST
    Long 1 << 16 | DMA_DISK | DMA_NOT_FIRST

;; Sends a byte of a command to the hard disk's port, and waits a moment for the answer.
;; In: d0 = the byte in the high word, and the DMA chip's next mode in the low one, a4 = 0, needed from TOS 1.04 on, a5
;;   = <DmaData>'s address; from TOS 1.06 on, d1 = how long to wait, in <_hz_200>'s ticks
;; Out: zero = set when the device has answered
.proc SendHardDiskByte
    move.l d0,[a5]
    .if TOS_VERSION < $106
    moveq #HARD_DISK_BYTE_PATIENCE,d1
    .endif
.endproc

;; Waits for the hard disk's answer.
;; In: d1 = how long, in <_hz_200>'s ticks, a4 = 0, needed from TOS 1.04 on
;; Out: zero = set when the device has answered
.proc WaitForHardDisk
    .if TOS_VERSION < $104
    add.l [_hz_200],d1
    .else
    add.l [_hz_200,a4],d1
    .endif
    Wait:
    .if TOS_VERSION < $104
    btst #DISK_DONE_BIT,[Mfp]
    .else
    btst #DISK_DONE_BIT,[Mfp - ADDRESSES,a4]
    .endif
    beq Done

    ; Too late when the two are the same. The -1 clears the zero flag.
    .if TOS_VERSION < $104
    cmp.l [_hz_200],d1
    .else
    cmp.l [_hz_200,a4],d1
    .endif
    .if TOS_VERSION >= $106
    bhi Wait
    .else
    bne Wait
    .endif
    moveq #-1,d1
    Done:
    rts
.endproc

;; Runs the applications of the cartridge that want to be called at this point. The registers are kept.
;; In: d0 = the bit of <Application::INITIALIZE> for this point
;; Keeps: d0-d7, a2-a6
.proc RunCartridges
    lea [Cartridge],a0
    cmpi.l #CARTRIDGE_APPLICATIONS,[a0]+
    bne Done
    NextApplication:
    btst d0,[4,a0]
    beq NotNow

    ; The registers are all kept for the start.
    movem.l d0-d7/a0-a6,-[a7]
    movea.l [4,a0],a0
    jsr [a0]
    movem.l [a7]+,d0-d7/a0-a6
    NotNow:
    tst.l [a0]
    movea.l [a0],a0
    bne NextApplication
    Done:
    rts
.endproc

;; Only returns: the routine of the calls and devices that don't exist, and at first that of <etv_timer>, <etv_term> and
;; <swv_vec>.
.proc DoNothing
    rts
.endproc

;; Looks for the pattern of <SizeMemory> in a bank.
;; In: a0 = where the pattern is to be, as a distance from the bank's start, d1 = the bank's address, a5 = the return
;;   address
;; Out: zero = set when the pattern is there
.proc TestBank
    adda.l d1,a0
    clr.w d0
    lea [$1F8,a0],a1
    RepeatTestIt:
    cmp.w [a0]+,d0
    bne Skip
    add.w #$FA54,d0
    cmpa.l a0,a1
    bne RepeatTestIt
    Skip:
    jmp [a5]
.endproc

;; Tests whether the memory's size is known from an earlier start.
;; In: a6 = the return address
;; Out: zero = set when it is
.proc TestMemoryMarks
    suba.l a5,a5
    cmpi.l #MEMORY_VALID,[memvalid,a5]
    bne Answer
    cmpi.l #MEMORY_VALID_2,[memval2,a5]
    .if TOS_VERSION >= $102
    bne Answer
    cmpi.l #$5555AAAA,[memval3,a5]
    .endif
    Answer:
    jmp [a6]
.endproc
