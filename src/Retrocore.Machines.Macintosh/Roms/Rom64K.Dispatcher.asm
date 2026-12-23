; retrocore: style=strict
;; Macintosh 64K ROM: the trap dispatcher ($401018-$4010C3)
;;
;; A trap word starts with $A, which the 68000 has no instruction for: it takes an exception, whose vector the startup
;; points here. The dispatcher finds the routine in <TrapTable>, which has one entry for each number, so that a number
;; is either the Toolbox's or the Operating System's. A Toolbox routine starts as if the program had called it, with its
;; parameters on the stack. For an Operating System routine, whose parameters are in registers, the dispatcher keeps D1,
;; D2, A1 and A2, and A0 unless the word says otherwise.
;;
;; An entry is a word. With bit 15 clear it says how many words the routine is from <ROMBase>, and with bit 15 set, in
;; its other bits, how many it is from <RAMBase>. So a routine in memory can be up to 64K after that.
;;
;; *Inside Macintosh*, Volume I (INSIDEMAC1), describes the trap words.

;; The first trap word that calls the Toolbox.
TOOLBOX_TRAPS_START = $A800

;; The first trap word that has a Toolbox routine return to its caller's caller, by bit 10.
AUTO_POP_TRAPS_START = $AC00

;; Of a trap word of the Operating System's, set to have A0 as the routine leaves it.
RETURNS_A0_BIT = 8

;; The trap dispatcher's entry on a 68000. It doesn't return from the exception: a Toolbox routine returns straight to
;; the program, and after an Operating System routine the condition codes are D0's low word's.
;; In: (a7) = the status register, 2(a7) = the trap word's address
.proc TrapDispatcher
    ; Makes a word of room, for the routine's address, a long, to go under the program counter and over the status.
    subq.l #2,a7
    movem.l d1-d2/a2,-[a7]
    movea.l [3 * 4 + 4,a7],a2
    move.w [a2]+,d2
    move.l a2,[3 * 4 + 4,a7]
    move.w d2,d1
    cmpi.w #TOOLBOX_TRAPS_START,d2
    bcs SystemTrap
    bsr DecodeTrapAddress
    move.l d2,[3 * 4,a7]
    cmpi.w #AUTO_POP_TRAPS_START,d1
    movem.l [a7]+,d1-d2/a2
    bcs Go

    ; The routine's address goes over the return address.
    move.l [a7]+,[a7]
    Go:
    rts
.endproc

;; Finds a trap's routine.
;; In: d2 = the trap's number, or the trap word
;; Out: d2 = the routine, a2 = <TrapTable>
;; Keeps: d0, d1, d3-d7, a0, a1, a3-a7
.proc DecodeTrapAddress
    andi.w #TRAPS - 1,d2
    ext.l d2
    add.w d2,d2
    lea [TrapTable].w,a2
    move.w [0,a2,d2.w],d2
    add.w d2,d2
    bcs InMemory
    add.l [ROMBase].w,d2
    rts
    InMemory:
    add.l [RAMBase].w,d2
    rts
.endproc

;; Goes on from <TrapDispatcher> for an Operating System trap.
;; In: d1 = the trap word, d2 = as d1, (a7) = what <TrapDispatcher> keeps
.proc SystemTrap
    ; The routine has the trap word in D1, for its other bits.
    bclr #RETURNS_A0_BIT,d2
    bne ReturnsA0
    bsr DecodeTrapAddress
    movea.l d2,a2
    movem.l a0-a1,-[a7]
    jsr [a2]
    movem.l [a7]+,a0-a1
    Return:
    movem.l [a7]+,d1-d2/a2
    addq.w #4,a7
    tst.w d0
    rts
    ReturnsA0:
    bsr DecodeTrapAddress
    movea.l d2,a2
    move.l a1,-[a7]
    jsr [a2]
    movea.l [a7]+,a1
    bra Return
.endproc

;; Gets the address of a trap's routine: the GetTrapAddress trap.
;; In: d0 = the trap's number, or the trap word
;; Out: a0 = the routine, d0 = 0, d2 = as a0
;; Keeps: d1, d3-d7, a1-a7
.proc GetTrapAddress
    move.l a2,-[a7]
    move.w d0,d2
    bsr DecodeTrapAddress
    movea.l d2,a0
    movea.l [a7]+,a2
    moveq #0,d0
    rts
.endproc

;; Sets the address of a trap's routine: the SetTrapAddress trap. A routine before <ROMBase> has to be at <RAMBase> or
;; after it, and by less than 64K.
;; In: d0 = the trap's number, or the trap word, a0 = the routine
;; Out: d0 = 0
;; Keeps: d2-d7, a1-a7
.proc SetTrapAddress
    move.l a0,d1
    cmp.l [ROMBase].w,d1
    blt InMemory
    sub.l [ROMBase].w,d1

    ; Half of the distance, with bit 0, which is set for a routine in memory, in bit 15.
    Set:
    ror.w #1,d1
    andi.w #TRAPS - 1,d0
    add.w d0,d0
    lea [TrapTable].w,a0
    move.w d1,[0,a0,d0.w]
    moveq #0,d0
    rts
    InMemory:
    sub.l [RAMBase].w,d1
    addq.w #1,d1
    bra Set
.endproc
