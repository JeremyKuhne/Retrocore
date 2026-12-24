; retrocore: style=strict
;; TOS: GEMDOS'S DATA
;;
;; What GEMDOS starts with. Tos.GemdosTables.asm has its calls.

.if TOS_VERSION >= $200
;; The address <GemdosStackEnd>, a long.
GemdosStack:
    Long GemdosStackEnd
.endif

;; The keys that <EditLine> has a routine for: eight longs, the last 0.
LineKeys:
    Long BACKSPACE
    Long LINE_FEED
    Long RETURN
    Long $12 ; Control with R
    Long $15 ; Control with U
    Long $18 ; Control with X
    Long DELETE
    Long 0

;; The addresses of the routines, the last for all other keys.
LineKeyRoutines:
    Long EditLine::RemoveOne
    Long EditLine::EndLine
    Long EditLine::EndLine
    Long EditLine::ShowAgain
    Long EditLine::StartAgain
    Long EditLine::RemoveAll
    Long EditLine::RemoveOne
    Long EditLine::AddCharacter

;; For each number of bits from 0 to 15, a word with so many low bits set.
BitMasks:
    .dbyt 0, $0001, $0003, $0007, $000F, $001F, $003F, $007F
    .dbyt $00FF, $01FF, $03FF, $07FF, $0FFF, $1FFF, $3FFF, $7FFF

;; The long -1, for <FindEntry>.
FromTheStart:
    Long $FFFFFFFF

;; The start of a directory's entry for itself, up to the time: the name, and 0 for the rest.
DotEntry:
    .byte ".          "
    .res 11, 0

;; The start of its entry for the directory that it is in, in the same way.
DotDotEntry:
    .byte "..         "
    .res 11, 0

;; The pattern `*.*`.
AllNames:
    .byte "*.*", 0

;; What <HaltOutOfMemory> says.
OutOfMemoryText:
    .byte ESCAPE, "H*** OUT OF INTERNAL MEMORY:", ESCAPE, "K", RETURN, LINE_FEED, "*** USE FOLDR100.PRG TO GET MORE."
    .byte ESCAPE, "K", RETURN, LINE_FEED, ESCAPE, "K", LINE_FEED, ESCAPE, "K", LINE_FEED, "*** SYSTEM HALTED ***"
    .byte ESCAPE, "K", 0

.if TOS_VERSION >= $162
;; The two lists of <Memory> for <MoveBlockRecord>: the free blocks' and the used ones'.
BlockLists:
    Long Memory + MemoryPool::FREE
    Long Memory + MemoryPool::USED
.endif

.if TOS_VERSION < $200
;; The address <GemdosStackEnd>, a long.
GemdosStack:
    Long GemdosStackEnd
.endif
