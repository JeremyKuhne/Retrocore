; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the trap dispatcher ($401F4A-$40202F and $402CB6-$402DB3)
;;
;; A trap word starts with $A, which the 68000 has no instruction for: it takes an exception, whose vector the startup
;; points here. The dispatcher finds the routine in <SystemTable> or <ToolboxTable>. A Toolbox routine starts as if the
;; program had called it, with its parameters on the stack. For an Operating System routine, whose parameters are in
;; registers, the dispatcher keeps D1, D2, A1 and A2, and A0 unless the word says otherwise.
;;
;; *Inside Macintosh*, Volumes I and IV (INSIDEMAC4), describes the trap words.

;; The first trap word that calls the Toolbox.
TOOLBOX_TRAPS_START = $A800

;; The first trap word that has a Toolbox routine return to its caller's caller, by bit 10.
AUTO_POP_TRAPS_START = $AC00

;; Of a trap word of the Operating System's, set to have A0 as the routine leaves it.
RETURNS_A0_BIT = 8

;; Of the trap words of <GetTrapAddress> and <SetTrapAddress>, set to say in <TOOLBOX_NUMBER_BIT> which table the number
;; is for. The 64K ROM's traps didn't have the same number in both.
;; Also: NEWOS (INSIDEMAC4)
NEW_NUMBERS_BIT = 9

;; Of those trap words, set for the Toolbox's table and clear for the Operating System's.
;; Also: NEWTOOL (INSIDEMAC4)
TOOLBOX_NUMBER_BIT = 10


;; Of the 68020's register for its cache, set to empty the cache.
CLEAR_CACHE_BIT = 3
.if SE_ROM

;; The trap dispatcher's entry on a 68020, whose exceptions put another word on the stack, above the program counter:
;; moves the program counter there. It also empties the processor's cache of instructions at each trap, so that a
;; program that has changed its own code can go on as on a 68000. The Macintosh SE never uses it.
.proc TrapDispatcher68020
    move.l [2,a7],[4,a7]
    movem.l d1-d2/a2,-[a7]
    .dbyt $4E7A, $1002 ; movec cacr,d1
    bset #CLEAR_CACHE_BIT,d1
    .dbyt $4E7B, $1002 ; movec d1,cacr
    bra TrapDispatcher::Saved
.endproc
.endif
;; The trap dispatcher's entry on a 68010 or later, whose exceptions put another word on the stack, above the program
;; counter: moves the program counter there.
.proc TrapDispatcher68010
    move.l [2,a7],[4,a7]
    bra TrapDispatcher::Dispatch
.endproc

;; The trap dispatcher's entry on a 68000. It doesn't return from the exception: a Toolbox routine returns straight to
;; the program, and after an Operating System routine the condition codes are D0's low word's.
;; In: (a7) = the status register, 2(a7) = the trap word's address
.proc TrapDispatcher
    ; Makes a word of room, for the routine's address, a long, to go under the program counter and over the status.
    subq.l #2,a7
    Dispatch:
    movem.l d1-d2/a2,-[a7]
    .if SE_ROM
    Saved:
    .endif
    movea.l [3 * 4 + 4,a7],a2
    move.w [a2]+,d2
    move.l a2,[3 * 4 + 4,a7]
    move.w d2,d1
    andi.w #TOOLBOX_TRAPS - 1,d2
    cmpi.w #TOOLBOX_TRAPS_START,d1
    bcs System
    lea [ToolboxTable].w,a2
    lsl.w #2,d2
    move.l [0,a2,d2.w],[3 * 4,a7]
    cmpi.w #AUTO_POP_TRAPS_START,d1
    movem.l [a7]+,d1-d2/a2
    bcs Go

    ; The routine's address goes over the return address.
    move.l [a7]+,[a7]
    Go:
    rts

    ; The routine has the trap word in D1, for its other bits.
    System:
    lea [SystemTable].w,a2
    bclr #RETURNS_A0_BIT,d2
    bne ReturnsA0
    lsl.w #2,d2
    movea.l [0,a2,d2.w],a2
    movem.l a0-a1,-[a7]
    jsr [a2]
    movem.l [a7]+,a0-a1
    Return:
    movem.l [a7]+,d1-d2/a2
    addq.w #4,a7
    tst.w d0
    rts
    ReturnsA0:
    lsl.w #2,d2
    movea.l [0,a2,d2.w],a2
    move.l a1,-[a7]
    jsr [a2]
    movea.l [a7]+,a1
    bra Return
.endproc

;; Sets the address of a trap's routine: the SetTrapAddress trap.
;; In: d0 = the trap's number, or the trap word, a0 = the routine, d1 = the trap word that called this
;; (<NEW_NUMBERS_BIT>)
;; Out: d0 = 0
;; Keeps: d1-d7, a0, a2-a7
.proc SetTrapAddress
    btst #NEW_NUMBERS_BIT,d1
    beq OldNumber
    andi.w #TOOLBOX_TRAPS - 1,d0
    lea [ToolboxTable].w,a1
    btst #TOOLBOX_NUMBER_BIT,d1
    bne Set
    andi.w #SYSTEM_TRAPS - 1,d0
    lea [SystemTable].w,a1
    Set:
    lsl.w #2,d0
    move.l a0,[0,a1,d0.w]
    moveq #0,d0
    rts
    OldNumber:
    bsr FindOldTrap
    bra Set
.endproc

;; Finds which table a trap of the 64K ROM's is in by its number: the Operating System's for 0 to $4F, $54 and $57.
;; In: d0 = the trap's number, or the trap word
;; Out: a1 = the table, d0 = the trap's number
;; Keeps: d1-d7, a0, a2-a7
.proc FindOldTrap
    andi.w #TOOLBOX_TRAPS - 1,d0
    lea [ToolboxTable].w,a1
    cmpi.w #$0057,d0
    bhi Done
    beq System
    cmpi.w #$004F,d0
    bls System
    cmpi.w #$0054,d0
    bne Done
    System:
    lea [SystemTable].w,a1
    Done:
    rts
.endproc

;; Gets the address of the routine of a trap of the 64K ROM's, for <GetTrapAddress>.
;; In: d0 = the trap's number, or the trap word
;; Out: a0 = the routine, d0 = 0
;; Keeps: d1-d7, a2-a7
.proc GetOldTrapAddress
    bsr FindOldTrap
    bra GetTrapAddress::Get
.endproc

;; Gets the address of a trap's routine: the GetTrapAddress trap.
;; In: d0 = the trap's number, or the trap word, d1 = the trap word that called this (<NEW_NUMBERS_BIT>)
;; Out: a0 = the routine, d0 = 0
;; Keeps: d1-d7, a2-a7
.proc GetTrapAddress
    btst #NEW_NUMBERS_BIT,d1
    beq GetOldTrapAddress
    andi.w #TOOLBOX_TRAPS - 1,d0
    lea [ToolboxTable].w,a1
    btst #TOOLBOX_NUMBER_BIT,d1
    bne Get
    andi.w #SYSTEM_TRAPS - 1,d0
    lea [SystemTable].w,a1
    Get:
    lsl.w #2,d0
    movea.l [0,a1,d0.w],a0
    moveq #0,d0
    rts
.endproc
