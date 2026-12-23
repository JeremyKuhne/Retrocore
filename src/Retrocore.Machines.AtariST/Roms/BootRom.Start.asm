; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE START
;;
;; What runs after power-on and after a reset: the memory's size, the system's variables, the exceptions' vectors and
;; the screen, and then the attempt to start from a disk. BootRom.asm describes the program as a whole.

;; The start of the ROM, whose first eight bytes the 68000 also sees at address 0 as it is reset: the long at 4 is where
;; it starts, <Start>. The first is no useful stack pointer, so <ClearMemory> sets one.
.proc RomStart
    bra Start
    .dbyt 0
    Long Start
.endproc

;; Starts the machine, after power-on, after a reset and after an exception that nothing handles. A cartridge can take
;; over at once, and then a program that left its address in <resvector>. Each gets its return address in A6, as there
;; is no stack yet.
.proc Start
    move #NO_INTERRUPTS,sr
    reset
    cmpi.l #CARTRIDGE_DIAGNOSTIC,[Cartridge]
    bne NoCartridge
    lea [NoCartridge,pc],a6
    jmp [CartridgeStart]

    ; A program can have asked to go first, at an even address below 16 MB.
    NoCartridge:
    cmpi.l #RESET_VALID,[resvalid]
    bne SetUpHardware
    move.l [resvector],d0
    tst.b [resvector]
    bne SetUpHardware
    btst #0,d0
    bne SetUpHardware
    movea.l d0,a0
    lea [SetUpHardware,pc],a6
    jmp [a0]
    ; Falls into SetUpHardware.
.endproc

;; Sets the sound chip's ports, the picture's timing and the colors. Memory that a start has already sized keeps its
;; size and is not tested.
;; Out: D5 = the end of the memory, when it is known; D6 = the memory controller's configuration, when it is known
.proc SetUpHardware
    lea [SoundSelect],a0
    move.b #MIXER,[a0]
    move.b #PORTS_ARE_OUTPUTS,[SOUND_WRITE,a0]
    move.b #PORT_A,[a0]
    move.b #DRIVE_LINES,[SOUND_WRITE,a0] ; no drive is selected
    move.b #0,[SyncMode]

    ; All 16 colors are black.
    lea [Palette],a1
    move.w #16 - 1,d0
    lea [StartColors,pc],a0
    NextColor:
    move.w [a0]+,[a1]+
    dbf d0,NextColor

    ; The memory's size stands if both marks are there.
    move.b [memcntlr],d6
    move.l [phystop],d5
    cmpi.l #MEMORY_VALID_2,[memval2]
    bne SizeMemory
    cmpi.l #MEMORY_VALID,[memvalid]
    beq.w ClearMemory
    ; Falls into SizeMemory.
.endproc

;; Finds the size of the two banks of memory. With the memory controller set for two banks of 2 MB, a smaller bank
;; appears again and again in its 2 MB: a pattern at the bank's start shows again 512 bytes on in a bank of 128 KB, and
;; 1 KB on in a bank of 512 KB.
;; Out: D5 = the end of the memory; D6 = the memory controller's configuration
.proc SizeMemory
    clr.w d6
    clr.l d5
    move.b #BANKS_2_MB,[MemoryConfiguration]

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
    beq Is128K

    ; 512 KB?
    movea.w #2 * SMALLEST_REPEAT + PATTERN_START,a0
    lea [After512K,pc],a5
    bra.w TestBank
    After512K:
    beq Is512K

    ; 2 MB?
    movea.w #PATTERN_START,a0
    lea [After2MB,pc],a5
    bra.w TestBank
    ; 2 MB, or no memory at all. The size added for 2 MB is 128 KB too small: 1,920 KB with the two below.
    After2MB:
    bne BankDone
    add.l #MORE_THAN_512_KB,d5
    addq.w #4,d6
    Is512K:
    add.l #MORE_THAN_128_KB,d5
    addq.w #4,d6
    Is128K:
    add.l #SMALLEST_BANK,d5
    BankDone:
    sub.l #BANK_BYTES,d1
    beq NextBank
    ; Falls into ClearMemory.
.endproc

;; Clears the memory from its end down to <FirstCleared>, and sets the system's variables and the stack.
;; In: D5 = the end of the memory; D6 = the memory controller's configuration
.proc ClearMemory
    move.b d6,[MemoryConfiguration]
    moveq #0,d0
    movea.l d5,a0
    NextLongs:
    move.l d0,-[a0]
    move.l d0,-[a0]
    move.l d0,-[a0]
    move.l d0,-[a0]
    cmpa.l #FirstCleared,a0
    bgt NextLongs

    ; The system's variables. The screen is at the end of the memory.
    move.b d6,[MemoryConfiguration]
    move.b d6,[memcntlr]
    move.l d5,[phystop]
    move.l #MEMORY_VALID,[memvalid]
    move.l #MEMORY_VALID_2,[memval2]
    suba.l a5,a5
    sub.l #SCREEN_BYTES,d5
    move.l d5,[_v_bas_ad,a5]
    move.l d5,[_memtop,a5]
    move.l #FirstFree,[_membot,a5]
    lea [SectorBuffer],a7
    move.w #BLANK_QUEUE_LONGS,[nvbls,a5]
    st [_fverify]

    ; An application of a cartridge can run before anything else is set up.
    clr.w d0
    bsr.w RunApplications
    ; Falls into SetVectors.
.endproc

;; Shows the screen at the end of the memory, and sets the exceptions' vectors. An exception that nothing handles starts
;; the machine again: every vector has <Start>'s address, with the exception's number in the high byte that the 68000
;; doesn't put out. A cartridge that took over at the start has set its own.
.proc SetVectors
    move.l [_v_bas_ad],d0
    lsr.l #8,d0
    move.b d0,[ScreenMiddle]
    lsr.l #8,d0
    move.b d0,[ScreenHigh]

    ; The vectors that do nothing.
    lea [IgnoreInterrupt,pc],a3
    lea [Nothing,pc],a4
    suba.l a5,a5
    cmpi.l #CARTRIDGE_DIAGNOSTIC,[Cartridge]
    beq SystemVectors

    ; The vectors of the 68000 that restart the machine.
    lea [Start,pc],a1
    adda.l #2 * VECTOR_NUMBER,a1
    lea [BusErrorVector],a0
    move.w #VECTORS - 1,d0
    NextVector:
    move.l a1,[a0]+
    adda.l #VECTOR_NUMBER,a1
    dbf d0,NextVector

    ; A division by zero only gives a wrong result.
    move.l a3,[DivideVector]

    ; The vectors that the program uses, and the BIOS's.
    SystemVectors:
    move.l #BlankInterrupt,[BlankVector,a5]
    move.l a3,[LineVector,a5]
    move.l a3,[GemVector,a5]
    move.l #BiosTrap,[BiosVector,a5]
    move.l #XbiosTrap,[XbiosVector,a5]
    move.l a4,[etv_timer,a5]
    move.l #IgnoreDiskError,[etv_critic,a5]
    move.l a4,[etv_term,a5]
    ; Falls into StartScreen.
.endproc

;; Makes the queue of the vertical blanking interrupt's routines, sets the resolution after the monitor, and lets the
;; interrupts through. Then the title picture has the machine.
.proc StartScreen
    move.l #CallSaves,[savptr,a5]

    ; The queue goes at the end of the free memory, and is empty.
    suba.l a5,a5
    move.w [nvbls,a5],d0
    lsl.w #2,d0
    move.w d0,d1
    bsr.w TakeMemory
    move.l a0,[_vblqueue,a5]
    subq.w #1,d1
    NextByte:
    clr.b [a0]+
    dbf d1,NextByte

    ; The screen's address is taken over at a vertical blanking.
    subq.l #4,[_memtop,a5]
    bsr.w WaitForBlank
    bsr.w WaitForBlank

    ; A monochrome monitor needs the high resolution, and any other a lower one.
    move.b #HIGH_RESOLUTION,d0
    btst #MONOCHROME_BIT,[MfpInputs]
    beq HasResolution
    move.b [defshiftmd,a5],d0
    cmp.b #HIGH_RESOLUTION,d0
    blt HasResolution
    clr.b d0
    HasResolution:
    move.b d0,[sshiftmd,a5]
    move.b d0,[Resolution]
    cmp.b #MEDIUM_RESOLUTION,d0
    bne ResolutionSet

    ; The medium resolution shows its text in color 3.
    move.w [LastColor],[FourthColor]
    ResolutionSet:
    nop

    ; Now the vertical blanking interrupt does its work.
    move.w #1,[vblsem]
    andi #-1 - INTERRUPT_BITS,sr
    moveq #CARTRIDGE_AFTER_START,d0
    bsr RunApplications
    bra.w ShowTitle
.endproc

;; Tries to start from a floppy disk. The boot sector's program may return, and then this does.
;; Out: D0 = what the boot sector's program left there, or <LoadBootSector>'s answer if none ran
.proc StartFromDisk
    moveq #CARTRIDGE_BEFORE_BOOT,d0
    bsr RunApplications
    bsr.w LoadBootSector
    tst.w d0
    bne Done
    lea [SectorBuffer],a0
    jsr [a0]
    Done:
    rts
.endproc

;; Calls the applications of a cartridge that want to be set up at this moment.
;; In: D0 = the moment, a bit of <Application::INITIALIZE>
.proc RunApplications
    lea [Cartridge],a0
    cmpi.l #CARTRIDGE_APPLICATIONS,[a0]+
    bne Done
    NextApplication:
    btst d0,[Application::INITIALIZE,a0]
    beq Skip
    movem.l d0-d7/a0-a6,-[a7]
    movea.l [Application::INITIALIZE,a0],a0
    jsr [a0]
    movem.l [a7]+,d0-d7/a0-a6
    Skip:
    tst.l [a0]
    movea.l [a0],a0
    bne NextApplication
    Done:
    rts
.endproc

;; The XBIOS call `Ssbrk`, which takes memory from the end of what is free.
;; In: A7 = the stack, which after the return address has the number of bytes, a word
;; Out: D0 = the address of the memory
.proc SetSystemBreak
    move.w [4,a7],d0
    ; Falls into TakeMemory.
.endproc

;; Takes memory from the end of what is free, an even number of bytes.
;; In: D0 = the number of bytes, a word
;; Out: A0, D0 = the address of the memory
.proc TakeMemory
    and.l #$FFFF,d0
    btst #0,d0
    beq IsEven
    addq.w #1,d0
    IsEven:
    movea.l [_memtop],a0
    suba.l d0,a0
    move.l a0,[_memtop]
    move.l a0,d0
    ; Falls into Nothing.
.endproc

;; What a vector or a call that has no routine leads to.
.proc Nothing
    rts
.endproc

;; Looks for <SizeMemory>'s pattern.
;; In: A0 = the distance in the bank to look at; D1 = the bank's start; A5 = the address to return to
;; Out: zero = set if the pattern is there
.proc TestBank
    adda.l d1,a0
    clr.w d0
    lea [PATTERN_BYTES,a0],a1
    NextWord:
    cmp.w [a0]+,d0
    bne Done
    add.w #PATTERN_STEP,d0
    cmpa.l a0,a1
    bne NextWord
    Done:
    jmp [a5]
.endproc

;; The 16 colors at the start: all black.
StartColors:
    .dbyt 0, 0, 0, 0, 0, 0, 0, 0
    .dbyt 0, 0, 0, 0, 0, 0, 0, 0

;; The vertical blanking interrupt: it counts, watches the monitor, and does the title picture's work (<DoPictureWork>)
;; and the floppy drives' (<WatchDrives>). <vblsem> keeps it from running inside itself.
.proc BlankInterrupt
    addq.l #1,[_frclock]
    subq.w #1,[vblsem]
    bmi Skip
    movem.l d0-d7/a0-a6,-[a7]

    ; It is this one's turn.
    addq.l #1,[_vbclock]
    suba.l a5,a5
    move.b [Resolution],d0
    and.b #RESOLUTION_BITS,d0
    cmp.b #HIGH_RESOLUTION,d0
    bge IsMonochrome

    ; The picture is for a color monitor: has a monochrome one been plugged in?
    btst #MONOCHROME_BIT,[MfpInputs]
    bne SameMonitor
    move.b #HIGH_RESOLUTION,d0
    bra Restart

    ; The picture is for a monochrome monitor: has a color one been plugged in?
    IsMonochrome:
    btst #MONOCHROME_BIT,[MfpInputs]
    beq SameMonitor
    move.b [defshiftmd,a5],d0
    cmp.b #HIGH_RESOLUTION,d0
    blt Restart
    clr.b d0

    ; Another monitor starts the machine again.
    Restart:
    move.b d0,[sshiftmd,a5]
    jmp [Start]

    ; Nothing comes here: it would set the resolution without a restart.
    move.b d0,[Resolution]

    ; The work.
    SameMonitor:
    bsr.w DoPictureWork
    bsr.w WatchDrives
    movem.l [a7]+,d0-d7/a0-a6
    Skip:
    addq.w #1,[vblsem]
    ; Falls into IgnoreInterrupt.
.endproc

;; What an interrupt or a trap that has no routine leads to.
.proc IgnoreInterrupt
    rte
.endproc

;; Waits for the next vertical blanking interrupt.
.proc WaitForBlank
    move sr,-[a7]
    andi #-1 - INTERRUPT_BITS,sr
    move.l [_frclock],d0
    Wait:
    cmp.l [_frclock],d0
    beq Wait
    move [a7]+,sr
    rts
.endproc

;; Has <etv_critic>'s routine handle a disk's error. The routine returns to this one's caller.
;; In: A7 = the stack, which after the return address has the error and the drive, words
;; Out: D0 = that routine's answer: an error's code, or <RETRY> to try again
.proc ReportDiskError
    move.l [etv_critic],-[a7]
    ; Falls into IgnoreDiskError.
.endproc

;; <etv_critic>'s routine at the start: every error stands.
;; Out: D0 = <ERROR_GENERAL>
.proc IgnoreDiskError
    moveq #ERROR_GENERAL,d0
    rts
.endproc
