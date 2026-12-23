; retrocore: style=strict
;; TOS 1.04: THE START
;;
;; What runs after power-on and after a reset: the hardware, the memory's size, the system's variables, the exceptions'
;; vectors and the screen; then a disk's own program, the programs of its AUTO folder, and the desktop. Tos.asm
;; describes the system as a whole.

;; The start of the ROM, whose first eight bytes the 68000 also sees at address 0 as it is reset: the long at 4 is where
;; it starts, <Restart>. The first is no useful stack pointer, so <SetUpSystem> sets one. The rest is the header that
;; <_sysbase> leads programs to.
.proc RomStart
    bra Restart
.endproc

;; The header after its first instruction: the version, and where things are.
Header:
    .dbyt $0104 ; the version
    Long Restart
    Long RomStart
    Long SystemEnd
    Long Restart
    Long GemBlock
    Long $04061989 ; the date, as its digits: the month, the day and the year
    .dbyt 0 ; twice the number of the country, and in bit 0 whether its television has 50 pictures a second
    .dbyt $1286 ; the date as GEMDOS keeps it
    Long OwnMemoryRoot
    Long ShiftKeys
    Long CurrentProgram
    Long 0

;; Starts the machine, after power-on, after a reset, after a change of the monitor and after an exception that nothing
;; handles. A cartridge can take over at once. Each routine gets its return address in A6, or <TestBank> in A5, as there
;; is no stack yet.
.proc Restart
    move #NO_INTERRUPTS,sr
    reset
    suba.l a5,a5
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
    move.b [memcntlr,a5],[MemoryConfiguration - ADDRESSES,a5]
.endproc

;; Goes first to the program that has left its address in <resvector>, at an even address below 16 MB. It can come back
;; to the address in A6.
.proc TryResetVector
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
    suba.l a5,a5
    lea [SoundSelect - ADDRESSES,a5],a0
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
    move.b #2,[SyncMode - ADDRESSES,a5]

    ; The colors are the usual ones.
    SetColors:
    lea [Palette - ADDRESSES,a5],a1
    move.w #16 - 1,d0
    lea [StartColors,pc],a0
    NextColor:
    move.w [a0]+,[a1]+
    dbf d0,NextColor
    ; The screen is at $10000 until the memory's size is known.
    move.b #TemporaryScreen >> 16,[ScreenHigh - ADDRESSES,a5]
    clr.b [ScreenMiddle - ADDRESSES,a5]

    ; The memory's size stands if all marks are there.
    move.b [memcntlr,a5],d6
    move.l [phystop,a5],d5
    lea [Tested,pc],a6
    bra.w TestMemoryMarks
    Tested:
    beq.w SetUpSystem
.endproc

;; Finds the size of the two banks of memory. With the memory controller set for two banks of 2 MB, a smaller bank
;; appears again and again in its 2 MB: a pattern at the bank's start shows again 512 bytes on in a bank of 128 KB, and
;; 1 KB on in a bank of 512 KB. A second test then finds the end of the memory.
;; Out: d5 = the end of the memory, d6 = the memory controller's configuration
.proc SizeMemory
    clr.w d6
    move.b #BANKS_2_MB,[MemoryConfiguration - ADDRESSES,a5]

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
    movea.w #SMALLEST_REPEAT + PATTERN_START,a0
    lea [After128K,pc],a5
    bra.w TestBank
    After128K:
    beq BankDone
    ; 512 KB?
    movea.w #2 * SMALLEST_REPEAT + PATTERN_START,a0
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
    move.b d6,[MemoryConfiguration]
.endproc

;; Finds the end of the memory, in steps of 128 KB: a pattern is written below each end and read back, until it differs
;; or a bus error comes.
;; In: d0 = the pattern's first word, d6 = the memory controller's configuration
;; Out: d5 = the end of the memory
.proc FindMemoryEnd
    lea [TemporaryStack],a7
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

    ; The screen goes to the top of the memory.
    suba.l a5,a5
    move.l d5,d0
    sub.l #SCREEN_BYTES,d0
    lsr.w #8,d0
    move.b d0,[ScreenMiddle - ADDRESSES,a5]
    swap d0
    move.b d0,[ScreenHigh - ADDRESSES,a5]

    ; Clears the memory from its end down to the system's variables.
    movea.l d5,a0
    move.l #FirstCleared,d4
    moveq #0,d0
    moveq #0,d1
    moveq #0,d2
    moveq #0,d3
    NextLongs:
    movem.l d0-d3,-[a0]
    movem.l d0-d3,-[a0]
    movem.l d0-d3,-[a0]
    movem.l d0-d3,-[a0]
    cmpa.l d4,a0
    bne NextLongs

    ; Marks the size as known.
    suba.l a5,a5
    move.b d6,[memcntlr,a5]
    move.l d5,[phystop,a5]
    move.l #MEMORY_VALID,[memvalid,a5]
    move.l #MEMORY_VALID_2,[memval2,a5]
    move.l #$5555AAAA,[memval3,a5]
.endproc

;; Sets the system's variables and the exceptions' vectors, starts the ports, the disks, the screen, the VDI's lowest
;; part and GEMDOS, and starts the first program.
.proc SetUpSystem
    suba.l a5,a5

    ; Clears the system's own memory, but for its first part.
    movea.l #AutoReturn,a0
    movea.l #SYSTEM_MEMORY_END,a1
    moveq #0,d0
    NextWord:
    move.w d0,[a0]+
    cmpa.l a0,a1
    bne NextWord

    ; Clears the screen, and shows it.
    movea.l [phystop,a5],a0
    suba.l #SCREEN_BYTES,a0
    move.w #SCREEN_BYTES / 16 - 1,d1
    move.l a0,[_v_bas_ad,a5]
    move.b [_v_bas_ad + 1,a5],[ScreenHigh - ADDRESSES,a5]
    move.b [_v_bas_ad + 2,a5],[ScreenMiddle - ADDRESSES,a5]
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
    move.l [4,a0],[end_os,a5]
    move.l [8,a0],[exec_os,a5]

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
    lea [CurrentTime],a7
    move.w #BLANK_QUEUE_LONGS,[nvbls,a5]
    st [_fverify,a5]
    move.w #STEP_RATE_3_MS,[seekrate,a5]
    move.l #DiskBuffer,[_dskbufp,a5]
    move.w #$FFFF,[_prt_cnt,a5]
    move.l #RomStart,[_sysbase,a5]
    move.l #CallSavesEnd,[savptr,a5]
    move.l #DoNothing,[swv_vec,a5]
    clr.l [_drvbits,a5]
    clr.w [longframe,a5]
    bsr.w CopyHeader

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

    ; The interrupts' own vectors first go nowhere.
    HasDiagnostics:
    moveq #7 - 1,d0
    lea [FirstInterruptVector,a5],a1
    NextInterrupt:
    move.l #Ignore,[a1]+
    dbf d0,NextInterrupt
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

    ; The character devices' routines.
    lea [CharacterRoutines],a0
    movea.w #xconstat,a1
    moveq #CHARACTER_VECTORS - 1,d0
    NextDevice:
    move.l [a0]+,[a1]+
    dbf d0,NextDevice

    ; Starts the ports, and resets the keyboard. The wait gives it time to answer.
    bsr.w SetUpPorts
    move.l #KeyboardReset,-[a7]
    move.w #RESET_COMMAND_BYTES - 1,-[a7]
    jsr [WriteKeyboard]
    addq.l #6,a7
    move.l #KEYBOARD_START_WAIT - 1,d0
    Wait:
    bsr.w Nothing
    dbf d0,Wait

    ; The cartridges' applications that go before the screen is set up.
    moveq #CARTRIDGE_BEFORE_SCREEN,d0
    bsr.w RunCartridges

    ; The resolution: the high one if the monochrome monitor is there, and otherwise that which the Shifter has, with 3
    ; taken as 2.
    suba.l a5,a5
    move.b [Resolution - ADDRESSES,a5],d0
    and.b #RESOLUTION_BITS,d0
    cmp.b #3,d0
    bne HasResolution
    moveq #2,d0
    HasResolution:
    move.b d0,[sshiftmd,a5]

    ; The monochrome monitor's line tells which is connected.
    move.b [Mfp - ADDRESSES,a5],d0
    bmi HasMonitor
    lea [InHighResolution,pc],a6
    bra.w WaitForLine
    InHighResolution:
    move.b #HIGH_RESOLUTION,[Resolution - ADDRESSES,a5]
    move.b #HIGH_RESOLUTION,[sshiftmd,a5]

    ; The blitter, the VDI's lowest part and the screen's text.
    HasMonitor:
    bsr.w FindBlitter
    jsr [StartDrawing]
    jsr [StartScreenText]
    cmpi.b #MEDIUM_RESOLUTION,[sshiftmd,a5]
    bne HasColors
    ; Medium resolution has only four colors: the last, black, goes to the text's.
    move.w [LastColor - ADDRESSES,a5],[FourthColor - ADDRESSES,a5]

    ; A change of the monitor restarts the system.
    HasColors:
    move.l #Restart,[swv_vec,a5]

    ; Allows the interrupts.
    move.w #1,[vblsem,a5]
    ; The cartridges' applications that go before and after that.
    clr.w d0
    bsr.w RunCartridges
    move #INTERRUPTS_ON,sr
    moveq #CARTRIDGE_AFTER_START,d0
    bsr.w RunCartridges

    ; GEMDOS, whose date and time come from the clock chip, or else from the ROM's header. The keyboard is never asked,
    ; though it was meant to be without a clock chip: <ReadClockAtStart> always leaves the carry flag clear.
    jsr [StartGemdos]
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

    ; A disk's own program, a program that a reset keeps, and then the AUTO folder's.
    HasTime:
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
    NextDevice:
    suba.l a4,a4
    bsr ReadHardDiskSector
    bne NotStartable

    ; The sum of the sector's words.
    movea.l [_dskbufp,a4],a0
    move.w #SECTOR_WORDS - 1,d1
    moveq #0,d0
    NextWord:
    add.w [a0]+,d0
    dbf d1,NextWord
    cmp.w #BOOT_CHECKSUM,d0
    bne NotStartable
    movea.l [_dskbufp,a4],a0
    jsr [a0]
    NotStartable:
    add.b #1 << 5,d7
    bne NextDevice
    rts
.endproc

;; Reads the first sector of a device on the hard disk's port into <_dskbufp>'s buffer. A bad status gets a second try,
;; but no answer doesn't.
;; In: d7 = the device, in the high three bits of the byte, a4 = 0
;; Out: d0 = 0, or something else after an error; zero = set after none
.proc ReadHardDiskSector
    ; D5: the tries left. A5: the DMA chip's data. A6: its mode.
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
    move.w #DMA_DISK | DMA_NOT_FIRST,d0
    bsr SendHardDiskByte
    bne Failed

    ; The next four.
    moveq #4 - 1,d6
    lea [HardDiskCommand,pc],a0
    NextByte:
    move.l [a0]+,d0
    bsr SendHardDiskByte
    bne Failed
    dbf d6,NextByte

    ; The last, which lets the DMA chip go, and the status.
    move.l #DMA_HARD_DISK_GO,[a5]
    move.w #HARD_DISK_PATIENCE,d1
    bsr WaitForHardDisk
    bne Failed
    move.w #DMA_DISK | DMA_NOT_FIRST,[a6]
    move.w [a5],d0
    and.w #$FF,d0
    beq Done

    ; Another try, or none.
    dbf d5,Again
    Failed:
    moveq #-1,d0
    Done:
    move.w #DMA_COMMAND,[a6]
    tst.b d0
    sf [flock,a4]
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
;; In: d0 = the byte in the high word, and the DMA chip's next mode in the low one, a4 = 0, a5 = <DmaData>'s address
;; Out: zero = set when the device has answered
.proc SendHardDiskByte
    move.l d0,[a5]
    moveq #HARD_DISK_BYTE_PATIENCE,d1
.endproc

;; Waits for the hard disk's answer.
;; In: d1 = how long, in <_hz_200>'s ticks, a4 = 0
;; Out: zero = set when the device has answered
.proc WaitForHardDisk
    add.l [_hz_200,a4],d1
    Wait:
    btst #DISK_DONE_BIT,[Mfp - ADDRESSES,a4]
    beq Done

    ; Too late when the two are the same. The -1 clears the zero flag.
    cmp.l [_hz_200,a4],d1
    bne Wait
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
    bne Skip
    cmpi.l #MEMORY_VALID_2,[memval2,a5]
    bne Skip
    cmpi.l #$5555AAAA,[memval3,a5]
    Skip:
    jmp [a6]
.endproc
