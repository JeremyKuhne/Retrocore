; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE BIOS'S AND THE XBIOS'S CALLS
;;
;; The two traps, with the few calls that a disk's boot sector needs to read more of its disk. The calls that have no
;; routine have no answer either: D0 comes back with what <RunCall> left there. BootRom.asm describes the program as a
;; whole.

;; The XBIOS's calls, `trap #14`.
;; In: A7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: D0 = the call's answer
.proc XbiosTrap
    lea [XbiosCalls,pc],a0
    bra RunCall
.endproc

;; The BIOS's calls, `trap #13`.
;; In: A7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: D0 = the call's answer
.proc BiosTrap
    lea [BiosCalls,pc],a0
    ; Falls into RunCall.
.endproc

;; Runs a call, with the caller's registers and return address saved where <savptr> says, not on the stack, so that a
;; call's routine can itself make calls.
;; In: A0 = the calls' table: their number, a word, and then their routines' addresses
.proc RunCall
    movea.l [savptr],a1
    move.w [a7]+,d0
    move.w d0,-[a1]
    move.l [a7]+,-[a1]
    movem.l d3-d7/a3-a7,-[a1]
    move.l a1,[savptr]
    ; The arguments are on the user's stack if the caller was in user mode.
    btst #SUPERVISOR_BIT,d0
    bne HasStack
    move usp,a7
    HasStack:
    move.w [a7]+,d0
    cmp.w [a0]+,d0
    bge Finish
    lsl.w #2,d0
    movea.l [0,a0,d0.w],a0
    jsr [a0]

    ; The saved registers, whatever stack the call has left.
    Finish:
    movea.l [savptr],a1
    movem.l [a1]+,d3-d7/a3-a7
    move.l [a1]+,-[a7]
    move.w [a1]+,-[a7]
    move.l a1,[savptr]
    rte
.endproc

;; The BIOS's calls, by their numbers. A disk can be read, but not checked for a change, and there is no character
;; device.
BiosCalls:
    .dbyt 8
    Long Nothing
    Long Nothing
    Long Nothing
    Long Nothing
    Long ReadWriteSectors
    Long Nothing
    Long Nothing
    Long GetParameters

;; The XBIOS's calls, by their numbers. Atari's documents name call 11 `Dbmsg`; here it is <GetDriveState>.
XbiosCalls:
    .dbyt 12
    Long Nothing
    Long SetSystemBreak
    Long Nothing
    Long Nothing
    Long Nothing
    Long Nothing
    Long Nothing
    Long Nothing
    Long ReadFloppy
    Long Nothing
    Long Nothing
    Long GetDriveState

;; Copies a sector a byte at a time, as one of its addresses can be odd.
.proc CopySector
    movea.l [CopyFrame::SOURCE,a7],a0
    movea.l [CopyFrame::TARGET,a7],a1
    move.w #SECTOR_BYTES / 8 - 1,d0
    NextBytes:
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    dbf d0,NextBytes
    rts
.endproc

;; Where TOS writes sectors: this ROM can't, and says that it failed.
;; Out: D0 = <ERROR_GENERAL>
.proc WriteFloppy
    moveq #ERROR_GENERAL,d0
    rts
.endproc
