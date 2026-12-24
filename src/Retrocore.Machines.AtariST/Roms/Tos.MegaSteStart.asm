; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE START
;;
;; What TOS 2.05 and 2.06 run after power-on and after a reset, up to <StartPrograms>. It does what the start in
;; Tos.Start.asm does for the earlier versions, and is written anew, without 0 in A5. TOS 2.06 also runs on an ST and an
;; STE, so it finds out which machine it is on.

;; Starts the machine, after power-on, after a reset, after a change of the monitor and after an exception that nothing
;; handles. A cartridge can take over at once. Each routine gets its return address in A6, or <TestBank> in A4, as there
;; is no stack yet.
.proc Restart
    move #NO_INTERRUPTS,sr
    reset
    cmpi.l #CARTRIDGE_DIAGNOSTIC,[Cartridge]
    bne NoCartridge
    lea [NoCartridge,pc],a6
    jmp [CartridgeStart]

    ; A warm start keeps the memory controller's configuration.
    NoCartridge:
    lea [Known,pc],a6
    bra.w TestMemoryMarks
    Known:
    bne SetUpHardware
    move.b [memcntlr].w,[MemoryConfiguration].w
.endproc

;; Goes first to the program that has left its address in <resvector>, at an even address below 16 MB. It can come back
;; to the address in A6.
.proc TryResetVector
    cmpi.l #RESET_VALID,[resvalid].w
    bne SetUpHardware
    move.l [resvector].w,d0
    tst.b [resvector].w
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
    lea [SoundSelect].w,a0
    move.b #7,[a0]
    move.b #$C0,[SoundChip::WRITE,a0]
    move.b #$E,[a0]
    move.b #7,[SoundChip::WRITE,a0] ; no drive is selected
    .if TOS_VERSION < $206
    ; No sound is played from the memory, and the volumes and the tone go to the chip on the Microwire bus, as in
    ; <SetUpSystem> in the other versions.
    clr.w [SoundDmaControl].w
    lea [VolumeCommands,pc],a0
    move.w [a0]+,[MicrowireMask].w
    bra NextCommand
    VolumeCommands:
    Volumes
    SendCommand:
    move.w d0,[MicrowireData].w
    WaitForCommand:
    tst.w [MicrowireData].w
    bne WaitForCommand
    NextCommand:
    move.w [a0]+,d0
    bne SendCommand
    .endif

    ; A machine for a country with 50 Hz has an odd number in the header's configuration. Its picture is set to that
    ; once the picture's last line has gone by, or in TOS 2.05 as a picture starts.
    btst #0,[Header + 27]
    beq SetColors
    lea [InStep,pc],a6
    bra.w WaitForLine
    InStep:
    move.b #PICTURES_50,[SyncMode].w

    ; The colors are the usual ones.
    SetColors:
    lea [Palette].w,a1
    move.w #16 - 1,d0
    lea [StartColors,pc],a0
    NextColor:
    move.w [a0]+,[a1]+
    dbf d0,NextColor
    ; The screen is at $10000 until the memory's size is known.
    move.b #TemporaryScreen >> 16,[ScreenHigh].w
    clr.b [ScreenMiddle].w
    .if TOS_VERSION < $206
    clr.b [ScreenLow].w
    .endif

    ; The memory's size stands if all marks are there.
    move.b [memcntlr].w,d6
    .if TOS_VERSION >= $206
    move.b d6,[MemoryConfiguration].w
    .endif
    move.l [phystop].w,d5
    lea [Tested,pc],a6
    bra.w TestMemoryMarks
    Tested:
    beq.w SetUpSystem
.endproc

;; Finds the size of the two banks of memory, as <SizeMemory> does in the other versions. An ST's memory controller, set
;; for two banks of 2 MB, repeats a smaller bank's pattern in it, and an STE's repeats a bank after its own size. TOS
;; 2.05 only knows the STE's.
;; Out: d5 = the end of the memory, d6 = the memory controller's configuration
.proc SizeMemory
    clr.w d6
    move.b #BANKS_2_MB,[MemoryConfiguration].w

    ; The pattern, at the start of both banks.
    movea.w #PATTERN_START,a0
    lea [BANK_BYTES + PATTERN_START],a1
    clr.w d0
    NextWord:
    move.w d0,[a0]+
    move.w d0,[a1]+
    add.w #PATTERN_STEP,d0
    cmpa.w #SMALLEST_REPEAT,a0
    bne NextWord
    .if TOS_VERSION >= $206

    ; An STE has the screen address's low byte, which a write to the middle byte clears, or here a write of 0, and an ST
    ; has nothing there. The other read takes the value off the bus that may still be on it.
    move.b #$5A,[ScreenLow].w
    tst.b [ScreenMiddle].w
    move.b [ScreenLow].w,d0
    cmp.b #$5A,d0
    bne IsSt
    clr.b [ScreenLow].w
    tst.w [Palette].w
    tst.b [ScreenLow].w
    bne IsSt
    move.l #STE_SMALLEST_REPEAT,d7
    bra HasRepeat
    IsSt:
    move.l #SMALLEST_REPEAT,d7
    .endif

    ; Bank 1 first, and then bank 0, whose size goes in the configuration's higher bits.
    HasRepeat:
    move.l #BANK_BYTES,d1
    NextBank:
    lsr.w #2,d6
    .if TOS_VERSION >= $206
    ; 128 KB, or on an STE 256 KB?
    movea.l d7,a0
    addq.l #PATTERN_START,a0
    .else
    movea.l #STE_SMALLEST_REPEAT + PATTERN_START,a0
    .endif
    lea [AfterFirst,pc],a4
    bra.w TestBank
    AfterFirst:
    beq BankDone
    .if TOS_VERSION >= $206
    ; 512 KB?
    movea.l d7,a0
    adda.l d7,a0
    addq.l #PATTERN_START,a0
    .else
    movea.l #2 * STE_SMALLEST_REPEAT + PATTERN_START,a0
    .endif
    lea [After512K,pc],a4
    bra.w TestBank
    After512K:
    beq Is512K
    ; 2 MB, or no memory at all?
    movea.w #PATTERN_START,a0
    lea [After2MB,pc],a4
    bra.w TestBank
    After2MB:
    bne BankDone
    addq.w #4,d6
    Is512K:
    addq.w #4,d6
    BankDone:
    sub.l #BANK_BYTES,d1
    beq NextBank
    move.b d6,[MemoryConfiguration].w
.endproc

;; Finds the end of the memory, in steps of 128 KB: a pattern is written below each end and read back, until it differs
;; or a bus error comes.
;; In: d0 = the pattern's first word, d6 = the memory controller's configuration
;; Out: d5 = the end of the memory
.proc FindMemoryEnd
    lea [TemporaryStack],a7
    movea.l [BusErrorVector].w,a4

    ; A bus error ends the search too.
    lea [EndFound,pc],a0
    move.l a0,[BusErrorVector].w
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
    move.l a4,[BusErrorVector].w

    ; Clears the memory from the system's variables up.
    movea.w #FirstCleared,a0
    move.l d5,d4
    moveq #0,d0
    NextLongs:
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    cmpa.l d4,a0
    bne NextLongs

    ; Marks the size as known.
    move.b d6,[memcntlr].w
    move.l d5,[phystop].w
    move.l #MEMORY_VALID,[memvalid].w
    move.l #MEMORY_VALID_2,[memval2].w
    move.l #$5555AAAA,[memval3].w

    ; There is no more memory than the memory controller's.
    clr.l [ramtop]
    move.l #RAM_VALID,[ramvalid].w
.endproc

;; Sets the system's variables and the exceptions' vectors, makes the cookies, and starts the ports, the screen and the
;; VDI's lowest part. <StartPrograms> follows.
.proc SetUpSystem
    movea.l #FirstStackEnd,a7
    .if TOS_VERSION >= $206

    ; The sound from the memory: none is played, and the volumes and the tone go to the chip on the Microwire bus. The
    ; data register is 0 again once a word is through. A bus error means that there is no such sound.
    clr.b [HasSoundDma]
    movea.l a7,a6
    move.l #NoSound,[BusErrorVector].w
    clr.w [SoundDmaControl].w
    st [HasSoundDma]
    lea [VolumeCommands,pc],a0
    move.w [a0]+,[MicrowireMask].w
    bra NextCommand
    VolumeCommands:
    Volumes
    SendCommand:
    move.w d0,[MicrowireData].w
    WaitForCommand:
    tst.w [MicrowireData].w
    bne WaitForCommand
    NextCommand:
    move.w [a0]+,d0
    bne SendCommand
    NoSound:
    movea.l a6,a7

    ; An ST has no low byte for the screen's address, as in <SizeMemory>.
    move.b #$5A,[ScreenLow].w
    tst.b [ScreenMiddle].w
    move.b [ScreenLow].w,d0
    cmp.b #$5A,d0
    bne HasMachine
    clr.b [ScreenLow].w
    tst.w [Palette].w
    tst.b [ScreenLow].w
    HasMachine:
    sne [IsPlainSt]
    .endif

    ; Clears the system's own memory, but for its first part.
    movea.l #GemMemoryEnd,a1
    movea.l #StatusMove,a0
    moveq #0,d0
    NextWord:
    move.w d0,[a0]+
    cmpa.l a0,a1
    bne NextWord

    ; Clears the screen, and shows it.
    movea.l [phystop].w,a0
    suba.l #SCREEN_BYTES,a0
    move.w #SCREEN_BYTES / 16 - 1,d1
    move.l a0,[_v_bas_ad].w
    move.b [_v_bas_ad + 1].w,[ScreenHigh].w
    move.b [_v_bas_ad + 2].w,[ScreenMiddle].w
    .if TOS_VERSION < $206
    move.b [_v_bas_ad + 3].w,[ScreenLow].w
    .endif
    moveq #0,d0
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
    lea [Header + 6],a0
    HasBlock:
    move.l [4,a0],[end_os].w
    move.l [8,a0],[exec_os].w

    ; The disks' vectors, and the printer's and the serial port's for printing a picture.
    move.l #FindDrives,[hdv_init].w
    move.l #TransferDisk,[hdv_rw].w
    move.l #GetDiskParameters,[hdv_bpb].w
    move.l #CheckMediaChange,[hdv_mediach].w
    move.l #LoadBootSector,[hdv_boot].w
    move.l #PrinterStatus,[prv_lsto].w
    move.l #PrinterOutput,[prv_lst].w
    move.l #SerialOutputStatus,[prv_auxo].w
    move.l #SerialOutput,[prv_aux].w
    move.l #DumpScreen,[scr_dump].w

    ; The memory for programs ends at the screen.
    move.l [_v_bas_ad].w,[_memtop].w
    move.l [end_os].w,[_membot].w

    ; The variables that have a value at the start.
    move.w #BLANK_QUEUE_LONGS,[nvbls].w
    st [_fverify].w
    move.w #STEP_RATE_3_MS,[seekrate].w
    move.l #DiskBuffer,[_dskbufp].w
    move.w #$FFFF,[_prt_cnt].w
    move.l #RomStart,[_sysbase].w
    move.l #CallSavesEnd,[savptr].w
    move.l #DoNothing,[swv_vec].w
    clr.l [_drvbits].w
    move.l #PlayBell,[bell_hook].w
    move.l #ClickKey,[kcl_hook].w
    bsr.w CopyHeader

    ; The cookie jar. The first cookie is the processor, which is found by instructions that the older ones don't have:
    ; each illegal one leads to <ProcessorKnown>.
    lea [CookieJar],a0
    move.l a0,[p_cookies].w
    move.l #COOKIE_PROCESSOR,[a0]+
    moveq #0,d1
    movea.w #IllegalVector,a2
    movea.l [a2],a3
    movea.l a7,a1
    move.l #ProcessorKnown,[a2]
    .dbyt $42C0 ; move.w ccr,d0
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
    sne [longframe + 1].w
    .if TOS_VERSION >= $206

    ; The Shifter and the machine. In TOS 2.06 both are 0 for an ST.
    tst.b [IsPlainSt]
    beq IsSte
    move.l #COOKIE_SHIFTER,[a0]+
    clr.l [a0]+
    move.l #COOKIE_MACHINE,[a0]+
    clr.l [a0]+
    bra SetSwitches
    .endif
    IsSte:
    move.l #COOKIE_SHIFTER,[a0]+
    move.l #STE_COOKIE,[a0]+
    ; The machine: a Mega STE has the system control unit, whose registers otherwise give a bus error. TOS 2.06 takes a
    ; machine with an IDE port for a kind of its own.
    move.l #STE_COOKIE,d0
    movea.l [BusErrorVector].w,a1
    movea.l a7,a2
    .if TOS_VERSION >= $206
    move.l #NoSystemControl,[BusErrorVector].w
    .else
    move.l #HasMachineCookie,[BusErrorVector].w
    .endif
    tst.b [ControlUnitNote].w
    move.w #MACHINE_MEGA_STE,d0
    .if TOS_VERSION >= $206
    bra HasMachineCookie
    NoSystemControl:
    clr.w d0
    movea.l a2,a7
    move.l #HasMachineCookie,[BusErrorVector].w
    tst.b [IdeControl]
    move.w #MACHINE_IDE,d0
    .endif
    HasMachineCookie:
    move.l a1,[BusErrorVector].w
    movea.l a2,a7
    move.l #COOKIE_MACHINE,[a0]+
    move.l d0,[a0]+
    .if TOS_VERSION >= $206

    ; The board's switches, in the high byte of their word, are a cookie of their own. An ST has none, and gets values
    ; for what follows.
    SetSwitches:
    move.b #NO_SWITCHES,d0
    tst.b [IsPlainSt]
    bne SoundCookie
    .endif
    move.l #COOKIE_SWITCHES,[a0]+
    moveq #0,d0
    move.w [Switches].w,d0
    lsr.w #8,d0
    move.l d0,[a0]+

    ; The sound: the sound chip, and the sound from the memory if switch 7 says so.
    SoundCookie:
    .if TOS_VERSION >= $206
    moveq #SOUND_CHIP | SOUND_DMA,d1
    move.l #COOKIE_SOUND,[a0]+
    btst #SOUND_SWITCH_BIT,d0
    bne HasSound
    bclr #1,d1
    .else
    move.l #COOKIE_SOUND,[a0]+
    moveq #SOUND_CHIP,d1
    btst #SOUND_SWITCH_BIT,d0
    sne d2
    and.b #SOUND_DMA,d2
    or.b d2,d1
    .endif
    HasSound:
    move.l d1,[a0]+
    .if TOS_VERSION >= $206

    ; Switch 6 on, a 0, means a floppy controller for disks with 18 sectors in a track.
    btst #FLOPPY_SWITCH_BIT,d0
    bne CoprocessorCookie
    move.b #8,[DriveStates]
    move.l #COOKIE_FLOPPIES,[a0]+
    move.l #FLOPPIES_1_44_MB,[a0]+
    .endif

    ; The coprocessor: a 68881 or 68882 that answers the processor's own instructions, which without one lead to
    ; <NoCoprocessor>, and in bit 16 one on the bus.
    CoprocessorCookie:
    move.l #COOKIE_COPROCESSOR,[a0]+
    movea.l [LineFVector].w,a1
    movea.l [CoprocessorVector].w,a2
    movea.l a7,a3
    move.l #NoCoprocessor,[LineFVector].w
    move.l #NoCoprocessor,[CoprocessorVector].w
    .dbyt $F200, $6000 ; fmove.l fp0,d0
    move.l #COPROCESSOR_ON_LINE_F,[a0]+
    bra HasCoprocessor
    NoCoprocessor:
    clr.l [a0]+
    HasCoprocessor:
    move.l a1,[LineFVector].w
    move.l a2,[CoprocessorVector].w
    movea.l a3,a7
    movea.l [BusErrorVector].w,a1
    movea.l a7,a2
    move.l #NoCoprocessorOnBus,[BusErrorVector].w
    move.w [PeripheralCoprocessor].w,d0
    bset #0,[-3,a0] ; the high word of <COOKIE_COPROCESSOR>'s value
    NoCoprocessorOnBus:
    move.l a1,[BusErrorVector].w
    movea.l a2,a7

    ; The end, with the jar's size in cookies.
    clr.l [a0]+
    move.l #MEGA_STE_COOKIES,[a0]+

    ; The vectors.
    lea [Ignore,pc],a3
    lea [DoNothing,pc],a4
    .if TOS_VERSION < $206
    ; A diagnostic cartridge keeps those that it has set, but for the ones that the system uses itself.
    cmpi.l #CARTRIDGE_DIAGNOSTIC,[Cartridge]
    beq HasDiagnostics
    .endif

    ; From the bus error's on, each vector leads to <ReportCrash>, with its number in the high byte, which the 68000
    ; doesn't have on its bus.
    lea [ReportCrash,pc],a1
    adda.l #2 * VECTOR_NUMBER,a1
    lea [BusErrorVector].w,a0
    move.w #VECTORS - 1,d0
    NextVector:
    move.l a1,[a0]+
    adda.l #VECTOR_NUMBER,a1
    dbf d0,NextVector
    move.l a3,[DivideVector].w
    .if TOS_VERSION >= $206
    move.l a3,[Level7Vector].w
    .endif

    ; The interrupts' own vectors first go nowhere.
    HasDiagnostics:
    moveq #7 - 1,d0
    lea [FirstInterruptVector].w,a1
    NextInterrupt:
    move.l #Ignore,[a1]+
    dbf d0,NextInterrupt
    move.l #BlankInterrupt,[BlankVector].w
    move.l #LineInterrupt,[LineVector].w
    move.l a3,[GemVector].w
    move.l #BiosTrap,[BiosVector].w
    move.l #XbiosTrap,[XbiosVector].w
    move.l #LineATrap,[LineAVector].w
    move.l a4,[etv_timer].w
    move.l #CriticAnswer,[etv_critic].w
    move.l a4,[etv_term].w

    ; The queue of the vertical blanking interrupt's routines is empty.
    lea [BlankQueue].w,a0
    move.l a0,[_vblqueue].w
    move.w #BLANK_QUEUE_LONGS - 1,d0
    NextEntry:
    clr.l [a0]+
    dbf d0,NextEntry

    ; The character devices' routines.
    lea [CharacterRoutines],a0
    movea.w #xconstat,a1
    moveq #CHARACTER_VECTORS - 1,d0
    NextDevice:
    move.l [a0]+,[a1]+
    dbf d0,NextDevice

    ; The Mega STE's system control unit lets the MFP's interrupts through, and those of the levels 2 and 4. Without it
    ; the bus error leads on.
    movea.l [BusErrorVector].w,a0
    movea.l a7,a1
    move.l #HasInterrupts,[BusErrorVector].w
    move.b #MFP_LEVEL,[BusLevels].w
    move.b #BLANKING_LEVELS,[SystemLevels].w
    HasInterrupts:
    move.l a0,[BusErrorVector].w
    movea.l a1,a7

    ; Starts the ports, and resets the keyboard. The waits give it time to answer.
    bsr.w SetUpPorts
    move.w #WAIT_BEFORE_RESET,d0
    bsr.w WaitForTimerA
    move.l #KeyboardReset,-[a7]
    move.w #RESET_COMMAND_BYTES - 1,-[a7]
    jsr [WriteKeyboard]
    addq.l #6,a7
    move.w #WAIT_AFTER_RESET,d0
    move.w #WAITS_AFTER_RESET - 1,d1
    Wait:
    bsr.w WaitForTimerA
    dbf d1,Wait

    ; The cartridges' applications that go before the screen is set up.
    moveq #CARTRIDGE_BEFORE_SCREEN,d0
    bsr.w RunCartridges

    ; The resolution: the high one if the monochrome monitor is there, and otherwise the low one.
    moveq #0,d1
    btst #MONOCHROME_BIT,[Mfp].w
    bne HasResolution
    moveq #HIGH_RESOLUTION,d1
    HasResolution:
    .if TOS_VERSION >= $206
    lea [InStep,pc],a6
    bra.w WaitForLine
    .else
    bsr.w WaitForLine2
    .endif
    InStep:
    move.b d1,[Resolution].w
    move.b d1,[sshiftmd].w

    ; The blitter, the VDI's lowest part and the screen's text. A change of the monitor restarts the system from then
    ; on.
    bsr.w FindBlitter
    jsr [StartDrawing]
    jsr [StartScreenText]
    move.l #Restart,[swv_vec].w

    ; Allows the interrupts.
    move.w #1,[vblsem].w
    ; The cartridges' applications that go before and after that.
    clr.w d0
    bsr.w RunCartridges
    move #INTERRUPTS_ON,sr
    moveq #CARTRIDGE_AFTER_START,d0
    bsr.w RunCartridges
    move.l #ReplaceStatusMove,[PrivilegeVector].w
    bra.w StartPrograms
.endproc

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
;; allows it: a routine is made in <StatusMove> that writes the status register from the exception's frame to the same
;; operand, and the program goes on after its instruction. An operand with an index register, and any other instruction,
;; goes to <ReportCrash>.
;; In: a7 = the exception's frame
;; Keeps: d0-d7, a0-a6
.proc ReplaceStatusMove
    ; D0: the instruction, and the parts of the new one. D1: the instruction. D2: its bytes. A0: its address.
    movem.l d0-d2,-[a7]
    move.l a1,-[a7]
    move.l a0,-[a7]
    movea.l [$16,a7],a0
    move.w [a0],d0
    move.w d0,d1
    and.w #EFFECTIVE_ADDRESS_MASK,d0
    cmp.w #MOVE_FROM_STATUS,d0
    bne.w IsOther

    ; The routine is `move.w d0,` with the operand still to come, two `nop`, whose places the operand's words can take,
    ; and `rts`. The operand's register goes in bits 9 to 11, and its mode in bits 6 to 8.
    move.l #MOVE_AND_NOP,[StatusMove].w
    move.l #NOP_AND_RTS,[StatusMove + 4].w
    move.w d1,d0
    and.w #7,d0
    lsl.w #8,d0
    lsl.w #1,d0
    or.w d0,[StatusMove].w
    move.w d1,d0
    and.w #$38,d0
    lsl.w #3,d0
    or.w d0,[StatusMove].w
    moveq #2,d2

    ; The operand's further words, by its mode.
    cmp.w #6 << 6,d0
    beq.w IsOther
    tst.w d0
    beq DataRegister
    cmp.w #5 << 6,d0
    beq HasDistance
    cmp.w #7 << 6,d0
    bne OtherModes
    ; An address in one word has the register's number 0, and one in two words 1.
    and.w #7,d1
    beq OneWord
    addq.w #2,d2
    move.w [4,a0],[StatusMove + 4].w
    OneWord:
    addq.w #2,d2
    move.w [2,a0],[StatusMove + 2].w
    bra Usual
    HasDistance:
    addq.w #2,d2
    move.w [2,a0],[StatusMove + 2].w

    ; A7 is the program's own stack: A1 stands for it, and takes back its new value.
    OtherModes:
    and.w #7,d1
    cmp.w #7,d1
    bne Usual
    move usp,a1
    andi.w #~(6 << 9) & $FFFF,[StatusMove].w
    add.l d2,[$16,a7]
    move.w [$14,a7],d0
    jsr [StatusMove].w
    move a1,usp
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    movem.l [a7]+,d0-d2
    rte

    ; A data register may be one of those that are saved here: `move.w [a0],` a register, with A0 at the frame's status
    ; register, writes to it after they are back.
    DataRegister:
    add.l d2,[$16,a7]
    ori.w #1 << 4,[StatusMove].w
    lea [$14,a7],a0
    movem.l [8,a7],d0-d2
    jsr [StatusMove].w
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    adda.w #3 * 4,a7
    rte
    Usual:
    add.l d2,[$16,a7]
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.w [$C,a7],d0
    jsr [StatusMove].w
    movem.l [a7]+,d0-d2
    rte
    IsOther:
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    movem.l [a7]+,d0-d2
    jmp [ReportCrash + PRIVILEGE_ERROR * VECTOR_NUMBER]
.endproc

;; Starts GEMDOS, and then the programs: the start disk's own, those of its AUTO folder, and the first program.
.proc StartPrograms
    jsr [StartGemdos]
    move.w [Header + 28],[CurrentDate]
    jsr [ReadClockAtStart]
    beq ClearTimerA
    bsr.w GetKeyboardTime
    swap d0
    tst.b d0
    beq ClearTimerA
    move.w d0,[CurrentDate]
    swap d0
    move.w d0,[CurrentTime]

    ; Timer A, with which the start has waited, stops.
    ClearTimerA:
    clr.b [Mfp + MfpRegister::TIMER_A].w
    bclr #5,[MfpEnableA].w
    .if TOS_VERSION >= $206

    ; The Atari logo, near the top of the screen: 96 dots by 86 lines. In high resolution its bytes go to the screen as
    ; they are, and otherwise each word goes to all four planes. Medium resolution has only two, so in it each 16 dots
    ; of the logo would come twice, side by side.
    movea.l #AtariLogo,a0
    movea.l [_v_bas_ad].w,a1
    move.b [sshiftmd].w,d0
    cmp.b #HIGH_RESOLUTION,d0
    beq IsMonochrome
    cmp.b #6,d0
    beq IsMonochrome
    adda.w #4 * 160,a1
    move.w #LOGO_LINES - 1,d0
    NextLine:
    moveq #LOGO_WORDS - 1,d1
    NextWord:
    move.w [a0]+,d2
    move.w d2,[a1]+
    move.w d2,[a1]+
    move.w d2,[a1]+
    move.w d2,[a1]+
    dbf d1,NextWord
    adda.w #160 - LOGO_WORDS * 8,a1
    dbf d0,NextLine
    bra HasLogo
    IsMonochrome:
    adda.w #4 * 80,a1
    move.w #LOGO_LINES - 1,d0
    NextMonochromeLine:
    moveq #LOGO_WORDS * 2 - 1,d1
    NextByte:
    move.b [a0]+,[a1]+
    dbf d1,NextByte
    adda.w #80 - LOGO_WORDS * 2,a1
    dbf d0,NextMonochromeLine

    ; The cursor goes below it, to the start of a row, with `Esc Y`: the row and the column count from a space.
    HasLogo:
    moveq #' ' + 7,d7
    tst.b [sshiftmd].w
    bne HasRow
    moveq #' ' + 12,d7
    HasRow:
    move.l #SHOW_ON_CONSOLE,d6
    move.w #ESCAPE,-[a7]
    move.l d6,-[a7]
    trap #13
    move.w #'Y',[4,a7]
    move.l d6,[a7]
    trap #13
    move.w d7,[4,a7]
    move.l d6,[a7]
    trap #13
    move.w #' ',[4,a7]
    move.l d6,[a7]
    trap #13
    addq.w #6,a7

    ; After the power came on, the ROM's two chips are tested: the even bytes, and then the odd ones. The last two bytes
    ; of each are its checksum.
    cmpi.l #COLD_START_TICKS,[_hz_200]
    bcc.w StartThem
    move.l #ROM_CHIP_BYTES - 2,d7
    move.w #2 - 1,d6
    movea.l #RomStart,a5
    NextChip:
    move.w #2,-[a7]
    move.l d7,-[a7]
    move.l a5,-[a7]
    bsr.w Checksum
    adda.w #10,a7
    movea.l a5,a0
    adda.l #ROM_CHIP_BYTES * 2 - 4,a0
    move.b [a0],d1
    lsl.w #8,d1
    move.b [2,a0],d1
    cmp.w d1,d0
    bne IsBad
    addq.l #1,a5
    dbf d6,NextChip
    bra StartThem
    WarningText:
    .byte "WARNING: BAD ROM CRC IN CHIP ", 0
    WarningEnd:
    .byte ".", 13, 10, 0

    ; A chip with a wrong checksum is named by the letter of its bytes, even or odd, and the start goes on.
    IsBad:
    move.l a5,d5
    pea [WarningText]
    move.w #GEMDOS_CCONWS,-[a7]
    trap #1
    move.b #'E',d0
    btst #0,d5
    beq HasLetter
    move.b #'O',d0
    HasLetter:
    move.w d0,[2,a7]
    move.w #GEMDOS_CCONOUT,[a7]
    trap #1
    move.l #WarningEnd,[2,a7]
    move.w #GEMDOS_CCONWS,[a7]
    trap #1
    addq.w #6,a7
    addq.l #1,a5
    dbf d6,NextChip
    .endif
    StartThem:
    bsr.w StartFromDisk
    bsr.w StartFromHardDisk
    bsr.w RunResidentPrograms

    ; With <_cmdload>, the first program is COMMAND.PRG in the start disk's root.
    tst.w [_cmdload]
    beq RunDesktop
    bsr.w RunAutoFolder
    move.l #RomStart,[_sysbase]
    pea [EmptyText,pc]
    pea [EmptyText,pc]
    pea [CommandName,pc]
    clr.w -[a7]
    bra RunIt
    RunDesktop:
    bsr.w RunAutoFolder
    move.l #RomStart,[_sysbase]

    ; The environment: `PATH=`, and the start disk's root, whose letter is to go in the place of the mark.
    lea [StartPath,pc],a0
    movea.l #StartEnvironment,a1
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

;; The keyboard's command to reset itself.
KeyboardReset:
    .byte $80, $01

;; Starts the program in the start disk's boot sector, if it has one. <hdv_boot>'s routine reads the sector.
.proc StartFromDisk
    moveq #CARTRIDGE_BEFORE_BOOT,d0
    bsr.w RunCartridges
    .if TOS_VERSION >= $206
    movea.l [hdv_boot].w,a0
    .else
    movea.l [hdv_boot],a0
    .endif
    jsr [a0]
    tst.w d0
    bne Return
    .if TOS_VERSION >= $206
    movea.l [_dskbufp].w,a0
    .else
    lea [DiskBuffer],a0
    .endif
    jsr [a0]
    Return:
    rts
.endproc

;; Looks for a hard disk's first sector, first on the devices 16 to 23 in TOS 2.06, of which only 16 exists, the IDE
;; port's, and then on the eight devices of the DMA port. It runs the sector's program if its words add up to
;; <BOOT_CHECKSUM>. The disk's driver comes in this way. After the power came on it first waits for the disks to start,
;; until a key is pressed.
.proc StartFromHardDisk
    ; D7: the time to wait until. In TOS 2.06, A5: 0 while the memory is being tested, D6: when the bar gets shorter,
    ; and D5: how often.
    move.l #COLD_START_TICKS,d7
    .if TOS_VERSION >= $206
    cmp.l [_hz_200],d7
    bcs.w HasWaited
    movea.w #0,a5

    ; The wait goes with the memory's test, which does a step each time. After the test, a bar shows how long the wait
    ; still is.
    NextTest:
    cmpa.w #0,a5
    bne.w TestSecond
    bsr.w TestMemory
    movea.w d0,a5
    beq.w TestTime
    move.w #ESCAPE,-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    move.w #'p',[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    move.w #ESCAPE,[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    move.w #'w',[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    move.l #200,d5
    move.w #80 - 1,d4
    tst.b [sshiftmd]
    bne HasColumns
    move.l #400,d5
    moveq #40 - 1,d4
    HasColumns:
    move.l d5,d6
    move.l d4,d3
    NextSpace:
    move.w #' ',[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    dbf d4,NextSpace
    ; The same again with one space less, for a reason that isn't clear.
    move.w #RETURN,[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    subq.l #1,d3
    NextSpace2:
    move.w #' ',[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    dbf d3,NextSpace2
    move.w #ESCAPE,[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    move.w #'q',[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    addq.l #6,a7

    ; A second is over, or two in low resolution, which has half the columns: the bar loses its last column.
    TestSecond:
    cmp.l [_hz_200],d6
    bhi TestTime
    move.w #ESCAPE,-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    move.w #'K',[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    move.w #BACKSPACE,[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    addq.w #6,a7
    add.l d5,d6

    ; A key ends the wait, and the test too if it still runs.
    TestTime:
    cmpa.w #0,a5
    beq TestKeyboard
    .else

    ; A key ends the wait too.
    NextTest:
    .endif
    cmp.l [_hz_200],d7
    bls EndWait
    TestKeyboard:
    move.l #BIOS_INPUT_STATUS << 16 | 2,-[a7]
    trap #13
    addq.l #4,a7
    tst.l d0
    .if TOS_VERSION >= $206
    beq.w NextTest
    .else
    beq NextTest
    .endif
    move.l #BIOS_INPUT << 16 | 2,-[a7]
    trap #13
    addq.l #4,a7
    .if TOS_VERSION >= $206
    cmpa.w #0,a5
    bne EndWait
    bsr.w AbortMemoryTest
    .endif
    move.l d7,[_hz_200]
    .if TOS_VERSION >= $206
    bra HasWaited

    ; The bar's line is cleared.
    EndWait:
    move.l d7,[_hz_200]
    move.w #RETURN,-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    move.w #ESCAPE,[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    move.w #'K',[4,a7]
    move.l #SHOW_ON_CONSOLE,[a7]
    trap #13
    addq.l #6,a7
    .else
    EndWait:
    .endif

    ; The devices: in TOS 2.06 first 16 to 23, of which <ReadHardDisk> only takes 16, the IDE port's.
    HasWaited:
    .if TOS_VERSION >= $206
    moveq #IDE_DEVICE,d4
    .else
    moveq #0,d4
    .endif
    clr.w [BootPreference].w
    NextDevice:
    move.w #HARD_DISK_TRIES - 1,d1
    Again:
    move.w d1,-[a7]
    move.w d4,-[a7]
    move.l [_dskbufp].w,-[a7]
    move.w #1,-[a7]
    clr.l -[a7]
    jsr [ReadHardDisk]
    adda.w #12,a7
    move.w [a7]+,d1
    tst.l d0
    beq HasSector
    addq.l #1,d0
    dbeq d1,Again
    bra NotStartable

    ; The sum of the sector's words.
    HasSector:
    movea.l [_dskbufp].w,a0
    move.w #SECTOR_WORDS - 1,d0
    moveq #0,d1
    NextWord:
    add.w [a0]+,d1
    dbf d0,NextWord
    cmp.w #BOOT_CHECKSUM,d1
    beq IsStartable

    ; In TOS 2.06, after the devices from 16 on come those of the DMA port.
    NotStartable:
    addq.w #1,d4
    move.w d4,d0
    and.w #7,d0
    bne NextDevice
    cmp.w #8,d4
    beq Done
    moveq #0,d4
    bra NextDevice
    Done:
    rts

    ; The program gets the device in D4, and in bits 5 to 7 of D7. It is the last one if it has put its own routine in
    ; <hdv_rw>.
    IsStartable:
    movea.l [_dskbufp].w,a0
    move.l #DISK_CODE,d3
    move.w d4,d7
    asl.w #5,d7
    move.w [BootPreference].w,d5
    move.l d4,-[a7]
    move.l [hdv_rw],-[a7]
    jsr [a0]
    move.l [a7]+,d0
    move.l [a7]+,d4
    cmp.l [hdv_rw].w,d0
    beq NotStartable
    rts
.endproc

.proc RunCartridges
    lea [Cartridge],a0
    cmpi.l #$ABCDEF42,[a0]+
    bne Return
    RepeatTestIt:
    btst d0,[4,a0]
    beq TestIt
    movem.l d0-d7/a0-a6,-[a7]
    move.l [4,a0],d0
    and.l #BUS_LINES,d0
    movea.l d0,a0
    jsr [a0]
    movem.l [a7]+,d0-d7/a0-a6
    TestIt:
    tst.l [a0]
    movea.l [a0],a0
    bne RepeatTestIt
    Return:
    rts
.endproc

.proc DoNothing
    rts
.endproc

.proc TestBank
    adda.l d1,a0
    clr.w d0
    lea [$1F8,a0],a1
    TestPattern:
    cmp.w [a0]+,d0
    bne BankTested
    add.w #PATTERN_STEP,d0
    cmpa.l a0,a1
    bne TestPattern
    BankTested:
    jmp [a4]
.endproc

.proc TestMemoryMarks
    cmpi.l #$752019F3,[memvalid].w
    bne MarksTested
    cmpi.l #$237698AA,[memval2].w
    bne MarksTested
    cmpi.l #$5555AAAA,[memval3].w
    MarksTested:
    jmp [a6]
.endproc
