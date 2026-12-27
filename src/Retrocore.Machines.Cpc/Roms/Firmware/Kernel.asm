; retrocore: style=strict

;; The kernel's part that stays in the ROM: the clock, the events, the external commands and the ROMs with them.
;;
;; An event is something that a program wants done when something else happens. Its <Event> block has the routine to
;; call and its class, and counts how often the event was kicked and has not been dealt with. An asynchronous event's
;; routine runs at the end of the interrupt that kicked it. A synchronous one waits in <Kernel::SynchronousEvents> until
;; the program asks with <Kernel::PollSynchronous> and runs it with <Kernel::DoSync>.
;;
;; The interrupt comes 300 times a second. It kicks the events in <Kernel::FastTickerChain> each time, those in
;; <Kernel::FrameFlyChain> at each frame flyback, 50 or 60 times a second, and those in <Kernel::TickerChain> when their
;; count of fiftieths of a second is up. A frame flyback or fast ticker block is a chain address and an event block; a
;; ticker block is a <Ticker>.

.scope Kernel continued

;; Clears the kernel's variables: the events, the clock, the external commands and the background ROMs.
;; Out: B = the foreground ROM's number; DE = its entry; C = $FF; zero = set if the number was $FF, for a program in
;;   the RAM with both ROMs off, and then DE = 0, and B = 0, or on a 464 C = 0 and B = $FF
;; Keeps: IX, IY
;; Also: KL_CHOKE_OFF (SOFT968)
.proc ChokeOff
    DI
    LD A,[ForegroundRom]
    LD DE,[ForegroundEntry]
    LD B,KERNEL_VARIABLES_SIZE
    LD HL,KERNEL_VARIABLES
    Clear:
    LD [HL],0
    INC HL
    DJNZ Clear
    LD B,A
    LD C,$FF
    XOR C
    RET NZ
.if MODEL = 464
    LD C,A
.else
    LD B,A
.endif
    LD E,A
    LD D,A
    RET
.endproc

;; Enters the foreground program, with nearly all of the memory for it, and starts the computer afresh when it returns.
;;
;; The program gets the first and last bytes of the memory that it can use in DE and HL, and in BC the last byte below
;; the stack and the firmware's variables.
;; In: HL = the program's entry, or 0 for the ROM 0; C = its ROM's number
.proc StartForeground
    LD A,H
    OR L
    LD A,C
    JR NZ,Start
    LD A,L                              ; ROM 0, as there is no entry
    LD HL,ROM_ENTRY
    Start:
    LD [UpperRom],A
    LD [ForegroundRom],A
    LD [ForegroundEntry],HL
    LD HL,MEMORY_TOP                    ; the program's memory: its last byte
    LD DE,MEMORY_START                  ; and its first
    LD BC,FIRMWARE_VARIABLES-1
    LD SP,STACK_TOP
    RST $18
    .word ForegroundEntry
    RST $00
.endproc

;; Gets the time since the computer was started or the time was set.
;; Out: DE, HL = the time, in 300ths of a second, with the high half in DE
;; Keeps: A, F, BC, IX, IY
;; Also: KL_TIME_PLEASE (SOFT968)
.proc GetTime
    DI
    LD DE,[TimeHigh]
    LD HL,[TimeLow]
    EI
    RET
.endproc

;; Sets the time.
;; In: DE, HL = the time, in 300ths of a second, with the high half in DE
;; Keeps: BC, DE, HL, IX, IY
;; Also: KL_TIME_SET (SOFT968)
.proc SetTime
    DI
    XOR A
    LD [TimeOverflow],A
    LD [TimeHigh],DE
    LD [TimeLow],HL
    EI
    RET
.endproc

;; The interrupt's work, 300 times a second: counts the time, kicks the events that are due, keeps the sound going, and
;; at every sixth interrupt reads the keyboard.
.proc ScanTimers
    LD HL,TimeLow
    Count:
    INC [HL]
    INC HL
    JR Z,Count                          ; on to the next byte while there is a carry
    LD B,>Port::PPI_B
    IN A,[C]
    RRA                                 ; bit 0 is the frame flyback
    JR NC,FastTickers
    LD HL,[FrameFlyChain]
    LD A,H
    OR A
    CALL NZ,KickChain
    FastTickers:
    LD HL,[FastTickerChain]
    LD A,H
    OR A
    CALL NZ,KickChain
    CALL Sound::CountPauses             ; the sound's queues

    ; Every sixth time, which is 50 times a second.
    LD HL,InterruptsToTick
    DEC [HL]
    RET NZ
    LD [HL],INTERRUPTS_PER_TICK
.if MODEL = 464
    CALL Keyboard::ScanKeys
.else
    CALL Keyboard::ScanKeysJump         ; reads the keyboard
.endif
    LD HL,[TickerChain]
    LD A,H
    OR A
    RET Z
    LD HL,InterruptFlags
    SET TICKER_DUE,[HL]                 ; the tickers are counted after the interrupt
    RET
.endproc

;; Puts an asynchronous event at the end of the queue that <RunPendingEvents> goes through, and says that it is there.
;; In: HL = the block's count, <Event::COUNT>
;; Keeps: BC, IX, IY
.proc AddPendingEvent
    DEC HL
    LD [HL],0
    DEC HL
    LD A,[PendingEvents+1]
    OR A
    JR NZ,Append
    LD [PendingEvents],HL               ; the queue is empty
    LD [LastPendingEvent],HL
    LD HL,InterruptFlags
    SET EVENTS_PENDING,[HL]
    RET
    Append:
    LD DE,[LastPendingEvent]
    LD [LastPendingEvent],HL
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; Runs the asynchronous events that the interrupt has put in the queue, and counts the tickers, on a stack of its own.
;;
;; Interrupts are on while an event's routine runs, and one that comes in then only adds to the queue: <EVENTS_RUNNING>
;; says so.
;; Keeps: BC, DE, HL, IX, IY
.proc RunPendingEvents
    LD [SavedStack],SP
    LD SP,EventStackTop
    PUSH HL
    PUSH DE
    PUSH BC
    LD HL,InterruptFlags
    BIT EVENTS_PENDING,[HL]
    JR Z,CountTickers                   ; only the tickers
    NextRound:
    SET EVENTS_RUNNING,[HL]
    NextEvent:
    LD HL,[PendingEvents]
    LD A,H
    OR A
    JR Z,TestTickers                    ; none is left
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD [PendingEvents],DE
    INC HL                              ; HL = the event's count
    CALL RunAsynchronous::Run
    DI
    JR NextEvent
    TestTickers:
    LD HL,InterruptFlags
    BIT TICKER_DUE,[HL]
    JR Z,Done
    CountTickers:
    LD [HL],0
    SCF
    ; carry of AF' is set, as in an interrupt, so that <KickEvent> puts events in the queue
    EX AF,AF'
    CALL Kernel::CountTickers
    OR A
    EX AF,AF'
    LD HL,InterruptFlags
    LD A,[HL]
    OR A
    JR NZ,NextRound                     ; the tickers have kicked some
    Done:
    LD [HL],0
    POP BC
    POP DE
    POP HL
    LD SP,[SavedStack]
    RET
.endproc

;; Kicks all the events of a chain of frame flyback or fast ticker blocks.
;; In: HL = the first block
;; Keeps: IX, IY
.proc KickChain
    LD E,[HL]
    INC HL
    LD A,[HL]                           ; A and E are the next block
    INC HL
    OR A
    JP Z,KickEvent                      ; this one is the last
    LD D,A
    PUSH DE
    CALL KickEvent
    POP HL
    JR KickChain
.endproc

;; Sets up a frame flyback block and puts it in the chain.
;; In: HL = the block; B = the event's class; C = the routine's ROM; DE = the routine
;; Keeps: BC, IX, IY
;; Also: KL_NEW_FRAME_FLY (SOFT968)
.proc NewFrameFly
    PUSH HL
    INC HL
    INC HL
    CALL InitializeEvent
    POP HL
    ; Falls into AddFrameFly.
.endproc

;; Puts a frame flyback block in the chain, unless it is there.
;; In: HL = the block, its event set up
;; Keeps: BC, IX, IY
;; Also: KL_ADD_FRAME_FLY (SOFT968)
.proc AddFrameFly
    LD DE,FrameFlyChain
    JP AddToChain
.endproc

;; Takes a frame flyback block out of the chain.
;; In: HL = the block
;; Keeps: BC, IX, IY
;; Also: KL_DEL_FRAME_FLY (SOFT968)
.proc DeleteFrameFly
    LD DE,FrameFlyChain
    JP RemoveFromChain
.endproc

;; Sets up a fast ticker block and puts it in the chain.
;; In: HL = the block; B = the event's class; C = the routine's ROM; DE = the routine
;; Keeps: BC, IX, IY
;; Also: KL_NEW_FAST_TICKER (SOFT968)
.proc NewFastTicker
    PUSH HL
    INC HL
    INC HL
    CALL InitializeEvent
    POP HL
    ; Falls into AddFastTicker.
.endproc

;; Puts a fast ticker block in the chain, unless it is there.
;; In: HL = the block, its event set up
;; Keeps: BC, IX, IY
;; Also: KL_ADD_FAST_TICKER (SOFT968)
.proc AddFastTicker
    LD DE,FastTickerChain
    JP AddToChain
.endproc

;; Takes a fast ticker block out of the chain.
;; In: HL = the block
;; Keeps: BC, IX, IY
;; Also: KL_DEL_FAST_TICKER (SOFT968)
.proc DeleteFastTicker
    LD DE,FastTickerChain
    JP RemoveFromChain
.endproc

;; Counts all the tickers down, and kicks the events of those that come to 0. A count of 0 stands still.
;; Keeps: IX, IY
.proc CountTickers
    LD HL,[TickerChain]
    Next:
    LD A,H
    OR A
    RET Z
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,B                              ; BC = the count
    OR C
    JR Z,Skip                           ; it stands still
    DEC BC
    LD A,B
    OR C
    JR NZ,Store
    PUSH DE
    INC HL
    INC HL
    PUSH HL                             ; the count's high byte is at the recharge's address less 1
    INC HL
    CALL KickEvent
    POP HL
    LD B,[HL]                           ; the new count is <Ticker::RECHARGE>
    DEC HL
    LD C,[HL]
    DEC HL
    POP DE
    Store:
    LD [HL],B
    DEC HL
    LD [HL],C
    Skip:
    EX DE,HL
    JR Next
.endproc

;; Sets a ticker's counts and puts it in the chain, unless it is there.
;; In: HL = the <Ticker>, its event set up; DE = the count, in fiftieths of a second; BC = the count after that one, or
;;   0 for none
;; Keeps: BC, IX, IY
;; Also: KL_ADD_TICKER (SOFT968)
.proc AddTicker
    PUSH HL
    INC HL
    INC HL
    DI
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    POP HL
    LD DE,TickerChain
    JP AddToChain
.endproc

;; Takes a ticker out of the chain.
;; In: HL = the <Ticker>
;; Out: carry = set if it was there; DE = the count that was left then
;; Keeps: BC, IX, IY
;; Also: KL_DEL_TICKER (SOFT968)
.proc DeleteTicker
    LD DE,TickerChain
    CALL RemoveFromChain
    RET NC
    EX DE,HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    RET
.endproc

;; Sets up an <Event> block, with a count of 0.
;; In: HL = the block; B = the class; C = the routine's ROM; DE = the routine
;; Out: HL = the byte after the block
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_INIT_EVENT (SOFT968)
.proc InitializeEvent
    DI
    INC HL
    INC HL
    LD [HL],0
    INC HL
    LD [HL],B
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL
    EI
    RET
.endproc

;; Kicks an event: runs its routine, or puts it in a queue for later.
;;
;; An asynchronous event's routine is called at once, when this isn't done in an interrupt. In one, an express
;; asynchronous event's routine is called at once too, always as a near one, so it can't be in a ROM, and another waits
;; for the interrupt's end. The 464 doesn't take an express event's kick in an interrupt off the
;; count, so later ones only add to it.
;; A synchronous event waits for <DoSync>. If the event was kicked before and still waits, only its count goes up.
;; In: HL = the block; carry of AF' = set in an interrupt
;; Also: KL_EVENT (SOFT968)
.proc KickEvent
    INC HL
    INC HL
    DI
    LD A,[HL]
    INC [HL]
    JP M,Undo                           ; it is disarmed, or has 127 kicks
    OR A
    JR NZ,Done                          ; it waits already
    INC HL
    LD A,[HL]
    DEC HL
    OR A
    JP P,AddSync                        ; <CLASS_ASYNCHRONOUS> is clear
    EX AF,AF'
    JR NC,RunAsynchronous               ; not in an interrupt
    EX AF,AF'
    ADD A,A
    JP P,AddPendingEvent                ; not <CLASS_EXPRESS>
.if MODEL != 464
    DEC [HL]                            ; it is dealt with
.endif
    INC HL
    INC HL                              ; HL = the address of the routine's address
    JR DoSync::CallNear
.if MODEL != 464
    Undo:
    DEC [HL]
.endif
    Done:
    EX AF,AF'
    JR C,Return
    EI
    Return:
    EX AF,AF'
    RET
.if MODEL = 464
    Undo:
    DEC [HL]
    JR Done
.endif
.endproc

;; Runs an asynchronous event's routine once for each kick, with interrupts on.
;; In: HL = the block's count
;; Keeps: HL
.proc RunAsynchronous
    EX AF,AF'
    Run:
    EI
    LD A,[HL]
.if MODEL = 464
    OR A
.else
    DEC A
.endif
    RET M                               ; it is disarmed
    Next:
    PUSH HL
    CALL DoSync::AtCount
    POP HL
    DEC [HL]
    RET Z
    JP P,Next                           ; there is another kick
    INC [HL]                            ; the routine disarmed it: the count goes back
    RET
.endproc

;; Calls an event's routine.
;; In: HL = the block
;; Keeps: IX, IY
;; Also: KL_DO_SYNC (SOFT968)
.proc DoSync
    INC HL
    INC HL
    AtCount:
    INC HL
    LD A,[HL]
    INC HL
    RRA                                 ; bit 0 is <CLASS_NEAR>
    JP NC,FarCallIndirect               ; in a ROM: <FarCallIndirect> calls it
    CallNear:
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    JP [HL]
.endproc

;; Empties the queue of synchronous events, and lets events of any priority run.
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_SYNC_RESET (SOFT968)
.proc ResetSync
    LD HL,0                             ; the queue's high byte and <CurrentPriority>
    LD [SynchronousEvents+1],HL
    RET
.endproc

;; Puts a synchronous event in the queue, after those of its priority or a higher one.
;; In: HL = the block's count; A = its class, or from <DoneSync> the priority before
;; Keeps: C, IX, IY
.proc AddSync
    PUSH HL
    LD B,A
    LD DE,SynchronousEvents+3
    Next:
    EX DE,HL
    DEC HL
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    LD A,D
    OR A
    JR Z,Insert                         ; the end of the queue
    INC DE
    INC DE
    INC DE
    LD A,[DE]
    CP B
    JR NC,Next
    Insert:
    POP DE
    DEC DE
    INC HL                              ; HL is at the high byte of the address of the event after
    LD A,[HL]
    LD [DE],A
    DEC DE
    LD [HL],D
    DEC HL
    LD A,[HL]
    LD [DE],A
    LD [HL],E
    EX AF,AF'
    JR C,Done
    EI                                  ; not in an interrupt
    Done:
    EX AF,AF'
    RET
.endproc

;; Takes the first synchronous event out of the queue, if its priority is higher than that of the one that runs.
;; Out: carry = set if there is one; HL = its block; A = the priority before, for <DoneSync>
;; Keeps: BC, IX, IY
;; Also: KL_NEXT_SYNC (SOFT968)
.proc NextSync
    DI
    LD HL,[SynchronousEvents]
    LD A,H
    OR A
    JR Z,Done
    PUSH HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    INC HL                              ; HL = the class
    LD A,[CurrentPriority]
    CP [HL]
    JR NC,None
    PUSH AF                             ; the carry is set here
    LD A,[HL]
    LD [CurrentPriority],A
    LD [SynchronousEvents],DE
    POP AF
    None:
    POP HL
    Done:
    EI
    RET
.endproc

;; Ends a synchronous event after its routine: takes one from its count, and puts it in the queue again if it has more.
;;
;; There it goes by the priority before, not by its own: to the end if that is 0.
;; In: HL = the block; A = the priority before, from <NextSync>
;; Keeps: C, IX, IY
;; Also: KL_DONE_SYNC (SOFT968)
.proc DoneSync
    LD [CurrentPriority],A
    INC HL
    INC HL
    DEC [HL]
    RET Z
    DI
    JP P,AddSync
    INC [HL]
    EI
    RET
.endproc

;; Disarms a synchronous event and takes it out of the queue.
;; In: HL = the block
;; Keeps: BC, IX, IY
;; Also: KL_DEL_SYNCHRONOUS (SOFT968)
.proc DeleteSync
    CALL DisarmEvent
    LD DE,SynchronousEvents
    JP RemoveFromChain
.endproc

; retrocore: ignore=keeps:HL -- it is counted up and down again
;; Disarms an event: kicks do nothing to it until its count is set to 0.
;; In: HL = the block
;; Keeps: A, BC, DE, HL, IX, IY
;; Also: KL_DISARM_EVENT (SOFT968)
.proc DisarmEvent
    INC HL
    INC HL
    LD [HL],DISARMED
    DEC HL
    DEC HL
    RET
.endproc

;; Keeps normal synchronous events waiting. Express ones still run.
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_EVENT_DISABLE (SOFT968)
.proc DisableEvents
    LD HL,CurrentPriority
    SET EVENTS_DISABLED,[HL]
    RET
.endproc

;; Lets normal synchronous events run again.
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_EVENT_ENABLE (SOFT968)
.proc EnableEvents
    LD HL,CurrentPriority
    RES EVENTS_DISABLED,[HL]
    RET
.endproc

;; Adds external commands, which BASIC has after a `|`, in front of those that are there.
;; In: BC = the table: the address of the names, and a jump for each; HL = four bytes for the kernel's use, not below a
;;   ROM
;; Keeps: A, F, BC, HL, IX, IY
;; Also: KL_LOG_EXT (SOFT968)
.proc LogExtension
    PUSH HL
    LD DE,[ExtensionChain]
    LD [ExtensionChain],HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    POP HL
    RET
.endproc

;; Finds an external command: in the tables of <LogExtension>, and then in the foreground ROMs,
;; from ROM 0 on.
;;
;; A command that is in a foreground ROM starts that program at once.
;; In: HL = the name in the RAM, with bit 7 set in its last character
;; Out: carry = set if it is found; HL = its routine; C = the routine's ROM
;; Keeps: IX, IY
;; Also: KL_FIND_COMMAND (SOFT968)
.proc FindCommand
    LD DE,CommandName
    LD BC,COMMAND_NAME_SIZE
    CALL CopyUp                         ; the name may be under a ROM
    EX DE,HL
    DEC HL
    SET 7,[HL]                          ; a longer name ends here
    LD HL,[ExtensionChain]
    LD A,L
    JR TestExtension
    NextExtension:
    PUSH HL
    INC HL
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]                           ; BC = the table
    CALL SearchTable
    POP DE
    RET C
    EX DE,HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    TestExtension:
    OR H
    JR NZ,NextExtension

    ; The ROMs, by their numbers.
    LD C,$FF
    NextRom:
    INC C
    CALL ProbeRom
    PUSH AF
    AND 3                               ; the ROM's kind: 0 is a foreground ROM
    LD B,A
    CALL Z,SearchTable                  ; B = 0 for the table in the ROM
.if MODEL = 464
    JR C,StartProgram
.else
    CALL C,Machine::StartProgram
.endif
    POP AF
    ; bit 7 is set in the ROM in the computer, which answers for every number that no other ROM has
    ADD A,A
    JR NC,NextRom
    LD A,C
.if MODEL = 464
    OR A
    JR Z,NextRom
    RET
    StartProgram:
    POP AF
    JP Machine::StartProgram
.else
    CP ROM_COUNT
    JR C,NextRom
    RET
.endif
.endproc

;; Looks for <CommandName> in a table of external commands.
;; In: BC = the table, or for one in a ROM B = 0 and C = the ROM
;; Out: carry = set if it is there; HL = the jump of the command; C = the ROM, or $FF
;; Keeps: IX, IY
.proc SearchTable
    LD HL,ROM_COMMANDS
    LD A,B
    OR A
    JR Z,Select
    LD H,B
    LD L,C
    LD C,ROMS_UPPER_LOWER+3             ; for the caller: both ROMs off
    Select:
    CALL SelectRom
    PUSH BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL                            ; DE = the first jump, HL = the first name
    JR Test
    NextName:
    LD BC,CommandName
    Compare:
    LD A,[BC]
    CP [HL]
    JR NZ,SkipName
    INC HL
    INC BC
    ADD A,A                             ; bit 7 is set in the last character
    JR NC,Compare
    EX DE,HL                            ; the carry is set
    JR Done
    SkipName:
    LD A,[HL]
    INC HL
    ADD A,A
    JR NC,SkipName
    INC DE
    INC DE
    INC DE
    Test:
    LD A,[HL]
    OR A
    JR NZ,NextName
    Done:
    POP BC
    JP DeselectRom
.endproc

;; Lets all the background ROMs set themselves up, from the highest number down.
;; In: DE = the first byte that can be used; HL = the last
;; Out: DE, HL = the same, less what the ROMs took
;; Keeps: IX
;; Also: KL_ROM_WALK (SOFT968)
.proc WalkRoms
    LD C,ROM_COUNT-1
    Next:
    CALL InitializeRom
    DEC C
.if MODEL = 464
    JR NZ,Next
.else
    JP P,Next
.endif
    RET
.endproc

;; Lets a background ROM set itself up, and adds its commands. Nothing happens if it is another kind of ROM.
;; In: C = the ROM's number, below <ROM_COUNT>; DE = the first byte that can be used; HL = the last
;; Out: DE, HL = the same, less what the ROM took
;; Keeps: IX
;; Also: KL_INIT_BACK (SOFT968)
.proc InitializeRom
.if MODEL != 464
    LD A,[ForegroundRom]
    CP C                                ; the program's own ROM is in use
    RET Z
.endif
    LD A,C
    CP ROM_COUNT
    RET NC
    CALL SelectRom
    LD A,[ROM_KIND]
    AND 3
    DEC A
    JR NZ,Done                          ; the kind isn't 1, background
    PUSH BC
.if MODEL = 464
    CALL ROM_ENTRY
.else
    SCF                                 ; on a 664 and 6128 the ROM clears the carry if it can't work
    CALL ROM_ENTRY
    JR NC,Failed
.endif
    PUSH DE

    ; The ROM's memory starts after the last byte that is left. IY has that address whenever the ROM is called.
    INC HL
    EX DE,HL
.if MODEL = 464
    LD HL,BackgroundMemory-2            ; number 1 is the first
.else
    LD HL,BackgroundMemory
.endif
    LD BC,[UpperRom]
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D

    ; The four bytes below it are for the ROM's commands.
    LD HL,-4 & $FFFF
    ADD HL,DE
    CALL LogExtension                   ; B = 0: the table is in the ROM
    DEC HL
    POP DE
.if MODEL != 464
    Failed:
.endif
    POP BC
    Done:
    JP DeselectRom
.endproc

;; Looks for a block in a chain.
;; In: HL = the chain's address; DE = the block
;; Out: carry = set if it is there; HL = the address of the address of the block, or of the 0 at the end
;; Keeps: BC, DE, IX, IY
.proc FindInChain
    LD A,[HL]
    CP E
    INC HL
    LD A,[HL]
    DEC HL
    JR NZ,NotThis
    CP D
    SCF
    RET Z
    NotThis:
    OR A
    RET Z                               ; the end
    LD L,[HL]
    LD H,A
    JR FindInChain
.endproc

;; Puts a block at the end of a chain, unless it is there.
;; In: HL = the block; DE = the chain's address
;; Keeps: BC, IX, IY
.proc AddToChain
    EX DE,HL
    DI
    CALL FindInChain
    JR C,Done
    LD [HL],E
    INC HL
    LD [HL],D
    INC DE
    XOR A
    LD [DE],A
    Done:
    EI
    RET
.endproc

;; Takes a block out of a chain.
;; In: HL = the block; DE = the chain's address
;; Out: carry = set if it was there, and then DE = the block + 1; clear if not, and DE = the block
;; Keeps: BC, IX, IY
.proc RemoveFromChain
    EX DE,HL
    DI
    CALL FindInChain
    JR NC,Done
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    LD A,[DE]
    LD [HL],A
    Done:
    EI
    RET
.endproc

.if MODEL = 6128

; retrocore: ignore=keeps:BC|DE|HL -- EXX takes the other registers for the work, and gives them back
;; Chooses which of the 6128's 16K blocks of RAM are where.
;; In: A = one of the eight arrangements, 0 to 7
;; Out: A = the one before
;; Keeps: BC, DE, HL, IX, IY
;; Also: KL_BANK_SWITCH (SOFT968)
.proc SetBanks
    DI
    EXX
    LD HL,RamBanks
    LD D,[HL]
    LD [HL],A
    OR GateArray::BANKS
    OUT [C],A
    LD A,D
    EXX
    EI
    RET
.endproc

.endif

.endscope
