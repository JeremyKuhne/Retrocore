; retrocore: style=strict
;; TOS: THE PIECES OF A COPY WITHOUT THE BLITTER
;;
;; What <CopyPlanesPlain> puts together for a line: the routines that get the source's words, the ends of a line, and
;; the sixteen rules that write. Tos.PlainCopy.asm tells how they go on from one to the next. Tos.asm describes the
;; system as a whole.

;; Gets the line's word of the pattern, and goes on.
;; In: a5 = the routine that gets the source; a6 = <CopyJob>; d7 = the place in the pattern, in the high word
;; Out: d7 = the next line's place, in the high word, and the pattern's word
;; Uses: d0, d1
.proc TakePattern
    ; D1 keeps A6.
    swap d7
    move.w d7,d0
    add.w [CopyJob::PATTERN_LINE,a6],d7
    swap d7
    and.w [CopyJob::PATTERN_MASK,a6],d0
    move.l a6,d1
    movea.l [CopyJob::PATTERN,a6],a6
    move.w [0,a6,d0.w],d7
    movea.l d1,a6
    jmp [a5]
.endproc

;; Gets a line's only word, turned to the left.
;; In: a0 = the word; a2 = the rule's routine; d4 = how far to turn
;; Out: d0 = the word
.proc TakeWordRol
    move.w [a0],d0
    rol.w d4,d0
    jmp [LogicRoutine::FIRST,a2]
.endproc

;; Gets a line's only word, turned to the right.
;; In: a0 = the word; a2 = the rule's routine; d4 = how far to turn
;; Out: d0 = the word
.proc TakeWordRor
    move.w [a0],d0
    ror.w d4,d0
    jmp [LogicRoutine::FIRST,a2]
.endproc

;; Gets what a line's first word at the target needs, from the end to the start, for pixels that move to the right, or 8
;; or more to the left: two words of the source, or at `TakeFirstBackRor::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
.proc TakeFirstBackRor
    move.w [a0],d0
    adda.w d2,a0
    swap d0
    TakeOne:
    move.w [a0],d0
    swap d0
    move.l d0,d1
    ror.l d4,d0
    jmp [LogicRoutine::FIRST,a2]
.endproc

;; Gets what a line's first word at the target needs, from the end to the start, for pixels that move to the left, or 8
;; or more to the right: two words of the source, or at `TakeFirstBackRol::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
.proc TakeFirstBackRol
    move.w [a0],d0
    adda.w d2,a0
    swap d0
    TakeOne:
    move.w [a0],d0
    move.l d0,d1
    swap d1
    rol.l d4,d0
    jmp [LogicRoutine::FIRST,a2]
.endproc

;; Gets what a line's first word at the target needs, for pixels that move to the right, or 8 or more to the left: two
;; words of the source, or at `TakeFirstRor::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
.proc TakeFirstRor
    move.w [a0],d0
    adda.w d2,a0
    swap d0
    TakeOne:
    move.w [a0],d0
    move.l d0,d1
    swap d1
    ror.l d4,d0
    jmp [LogicRoutine::FIRST,a2]
.endproc

;; Gets what a line's first word at the target needs, for pixels that move to the left, or 8 or more to the right: two
;; words of the source, or at `TakeFirstRol::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
.proc TakeFirstRol
    move.w [a0],d0
    adda.w d2,a0
    swap d0
    TakeOne:
    move.w [a0],d0
    swap d0
    move.l d0,d1
    rol.l d4,d0
    jmp [LogicRoutine::FIRST,a2]
.endproc

;; Gets the next middle word, in the way of <TakeFirstBackRor>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
.proc CopyMiddleBackRor
    adda.w d2,a0
    adda.w d3,a1
    move.l d1,d0
    move.w [a0],d0
    swap d0
    move.l d0,d1
    ror.l d4,d0
    jmp [a2]
.endproc

;; Gets the next middle word, in the way of <TakeFirstBackRol>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
.proc CopyMiddleBackRol
    adda.w d2,a0
    adda.w d3,a1
    move.l d1,d0
    move.w [a0],d0
    move.l d0,d1
    swap d1
    rol.l d4,d0
    jmp [a2]
.endproc

;; Gets the next middle word, in the way of <TakeFirstRor>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
.proc CopyMiddleRor
    adda.w d2,a0
    adda.w d3,a1
    move.l d1,d0
    move.w [a0],d0
    move.l d0,d1
    swap d1
    ror.l d4,d0
    jmp [a2]
.endproc

;; Gets the next middle word, in the way of <TakeFirstRol>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
.proc CopyMiddleRol
    adda.w d2,a0
    adda.w d3,a1
    move.l d1,d0
    move.w [a0],d0
    swap d0
    move.l d0,d1
    rol.l d4,d0
    jmp [a2]
.endproc

;; What comes after a line's first word and its middle words, in the way of <TakeFirstBackRor>: the next one, or the
;; last, for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleBackRor>
;; Uses: d0, d5, a0
.proc GoOnBackRor
    dbf d5,CopyMiddleBackRor
    adda.w d2,a0
    move.l d1,d0
    move.w [a0],d0
    ror.l d4,d0
    bra WriteLast
.endproc

;; What comes after a line's first word and its middle words, in the way of <TakeFirstBackRol>: the next one, or the
;; last, for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleBackRol>
;; Uses: d0, d5, a0
.proc GoOnBackRol
    dbf d5,CopyMiddleBackRol
    adda.w d2,a0
    move.l d1,d0
    move.w [a0],d0
    rol.l d4,d0
    bra WriteLast::Write
.endproc

;; What comes after a line's first word and its middle words, in the way of <TakeFirstRor>: the next one, or the last,
;; for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleRor>
;; Uses: d0, d5, a0
.proc GoOnRor
    dbf d5,CopyMiddleRor
    adda.w d2,a0
    move.l d1,d0
    move.w [a0],d0
    ror.l d4,d0
    bra WriteLast::Write
.endproc

;; What comes after a line's first word and its middle words, in the way of <TakeFirstRol>: the next one, or the last,
;; for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleRol>
;; Uses: d0, d5, a0
.proc GoOnRol
    dbf d5,CopyMiddleRol
    adda.w d2,a0
    move.l d1,d0
    move.w [a0],d0
    rol.l d4,d0
    bra WriteLast
.endproc

;; <GoOnBackRor> when all of the last word has been read already. It takes what <GoOnBackRor> does.
;; Uses: d5
.proc GoOnReadBackRor
    dbf d5,CopyMiddleBackRor
    bra WriteLast
.endproc

;; <GoOnBackRol> when all of the last word has been read already. It takes what <GoOnBackRol> does.
;; Uses: d5
.proc GoOnReadBackRol
    dbf d5,CopyMiddleBackRol
    bra WriteLast
.endproc

;; <GoOnRor> when all of the last word has been read already. It takes what <GoOnRor> does.
;; Uses: d5
.proc GoOnReadRor
    dbf d5,CopyMiddleRor
    bra WriteLast
.endproc

;; <GoOnRol> when all of the last word has been read already. It takes what <GoOnRol> does.
;; Uses: d5
.proc GoOnReadRol
    dbf d5,CopyMiddleRol
    ; It goes on in <WriteLast>.
.endproc

;; Has a line's last word written.
;; In: a2 = the rule's routine; d0 = what the last turn gave, whose high word is the one to write; at `WriteLast::Write`
;;   the low word is; d3 = the bytes to the target's next word; d6 = the masks
;; Uses: d0, d6, a1
.proc WriteLast
    swap d0
    Write:
    adda.w d3,a1
    swap d6
    jmp [LogicRoutine::LAST,a2]
.endproc

;; Where a line's last word leads to.
;; In: d6 = the masks, exchanged; the rest as for <EndLine>
;; Out: d6 = the masks; d5 = the number of middle words again
.proc EndLongLine
    swap d6
    move.w [CopyJob::MIDDLE_WORDS,a6],d5
    ; It goes on in <EndLine>.
.endproc

;; Goes on with the next line, or returns when that was the last.
;; In: a0, a1 = the last words; a4 = the routine that starts a line; a6 = <CopyJob>; d5 = the lines that are left, in
;;   the high word
.proc EndLine
    swap d5
    subq.w #1,d5
    beq Return
    swap d5
    adda.w [CopyJob::SOURCE_SKIP,a6],a0
    adda.w [CopyJob::TARGET_SKIP,a6],a1
    jmp [a4]
    Return:
    rts
.endproc

;; Starts a line for a rule that doesn't look at the source.
;; In: a2 = the rule's routine
.proc WriteFirst
    jmp [LogicRoutine::FIRST,a2]
.endproc

;; Has the next middle word written, without a source.
;; In: a1 = the word before; a2 = the rule's routine; d3 = the bytes to the next
.proc WriteMiddle
    adda.w d3,a1
    jmp [a2]
.endproc

;; What comes after a line's first word and its middle words, without a source.
;; In: d5 = the middle words that are left; the rest as for <WriteLast>
.proc GoOnWriting
    dbf d5,WriteMiddle
    adda.w d3,a1
    swap d6
    jmp [LogicRoutine::LAST,a2]
.endproc

;; <EndLongLine> without a source.
.proc EndLongWrittenLine
    swap d6
    move.w [CopyJob::MIDDLE_WORDS,a6],d5
    ; It goes on in <EndWrittenLine>.
.endproc

;; <EndLine> without a source.
.proc EndWrittenLine
    swap d5
    subq.w #1,d5
    beq EndLine::Return
    swap d5
    adda.w [CopyJob::TARGET_SKIP,a6],a1
    jmp [a4]
.endproc

;; Writes a word with the rule <LogicRules::CLEAR>: clears the bits. The three entries are as <LogicRoutine> says, and
;; each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic0
    and.w d7,d0
    Whole:
    move.w #0,[a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    not.w d6
    and.w d6,[a1]
    not.w d6
    jmp [a3]
    .dbyt $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    not.w d6
    and.w d6,[a1]
    not.w d6
    bra EndLongWrittenLine
.endproc

;; Writes a word with the rule <LogicRules::AND>: keeps the target's bits that are set in the source. The three entries
;; are as <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic1
    and.w d7,d0
    Whole:
    and.w d0,[a1]
    jmp [a3]
    .dbyt $0000
    PatternedFirst:
    and.w d7,d0
    First:
    not.w d6
    or.w d6,d0
    not.w d6
    and.w d0,[a1]
    jmp [a3]
    .dbyt $0000
    PatternedLast:
    and.w d7,d0
    Last:
    not.w d6
    or.w d6,d0
    not.w d6
    and.w d0,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::AND_INVERTED_TARGET>: takes the source without what is set in the target.
;; The three entries are as <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic2
    and.w d7,d0
    Whole:
    not.w [a1]
    and.w d0,[a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    not.w d0
    and.w d6,d0
    or.w d0,[a1]
    eor.w d6,[a1]
    jmp [a3]
    .dbyt $0000
    PatternedLast:
    and.w d7,d0
    Last:
    not.w d0
    and.w d6,d0
    or.w d0,[a1]
    eor.w d6,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::COPY>: takes the source. The three entries are as <LogicRoutine> says, and
;; each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0, d1
.proc Logic3
    and.w d7,d0
    Whole:
    move.w d0,[a1]
    jmp [a3]
    .dbyt $0000
    PatternedFirst:
    and.w d7,d0
    First:
    move.w [a1],d1
    eor.w d1,d0
    and.w d6,d0
    eor.w d1,d0
    move.w d0,[a1]
    jmp [a3]
    PatternedLast:
    and.w d7,d0
    Last:
    move.w [a1],d1
    eor.w d1,d0
    and.w d6,d0
    eor.w d1,d0
    move.w d0,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::ERASE>: clears the target's bits that are set in the source. The three
;; entries are as <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic4
    and.w d7,d0
    Whole:
    not.w d0
    and.w d0,[a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    and.w d6,d0
    not.w d0
    and.w d0,[a1]
    jmp [a3]
    .dbyt $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    and.w d6,d0
    not.w d0
    and.w d0,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::XOR>: inverts the target's bits that are set in the source. The three
;; entries are as <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic6
    and.w d7,d0
    Whole:
    eor.w d0,[a1]
    jmp [a3]
    .dbyt $0000
    PatternedFirst:
    and.w d7,d0
    First:
    and.w d6,d0
    eor.w d0,[a1]
    jmp [a3]
    .dbyt $0000, $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    and.w d6,d0
    eor.w d0,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::OR>: sets the bits of the source. The three entries are as <LogicRoutine>
;; says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic7
    and.w d7,d0
    Whole:
    or.w d0,[a1]
    jmp [a3]
    .dbyt $0000
    PatternedFirst:
    and.w d7,d0
    First:
    and.w d6,d0
    or.w d0,[a1]
    jmp [a3]
    .dbyt $0000, $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    and.w d6,d0
    or.w d0,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::NOR>: sets the bits that are set in neither. The three entries are as
;; <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic8
    and.w d7,d0
    Whole:
    or.w d0,[a1]
    not.w [a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    and.w d6,d0
    or.w d0,[a1]
    eor.w d6,[a1]
    jmp [a3]
    .dbyt $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    and.w d6,d0
    or.w d0,[a1]
    eor.w d6,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::EQUAL>: sets the bits that are equal in both. The three entries are as
;; <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic9
    and.w d7,d0
    Whole:
    not.w d0
    eor.w d0,[a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    and.w d6,d0
    eor.w d0,[a1]
    eor.w d6,[a1]
    jmp [a3]
    .dbyt $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    and.w d6,d0
    eor.w d0,[a1]
    eor.w d6,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::INVERT>: inverts the target. The three entries are as <LogicRoutine> says,
;; and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic10
    and.w d7,d0
    Whole:
    not.w [a1]
    jmp [a3]
    .dbyt $0000
    PatternedFirst:
    and.w d7,d0
    First:
    eor.w d6,[a1]
    jmp [a3]
    .dbyt $0000, $0000, $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    eor.w d6,[a1]
    bra.w EndLongWrittenLine
.endproc

;; Writes a word with the rule <LogicRules::OR_INVERTED_TARGET>: inverts the target and sets the bits of the source. The
;; three entries are as <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic11
    and.w d7,d0
    Whole:
    not.w [a1]
    or.w d0,[a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    eor.w d6,[a1]
    and.w d6,d0
    or.w d0,[a1]
    jmp [a3]
    .dbyt $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    eor.w d6,[a1]
    and.w d6,d0
    or.w d0,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::COPY_INVERTED>: takes the inverted source. The three entries are as
;; <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic12
    and.w d7,d0
    Whole:
    not.w d0
    move.w d0,[a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    or.w d6,[a1]
    and.w d6,d0
    eor.w d0,[a1]
    jmp [a3]
    .dbyt $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    or.w d6,[a1]
    and.w d6,d0
    eor.w d0,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::OR_INVERTED>: sets the bits that are clear in the source. The three entries
;; are as <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic13
    and.w d7,d0
    Whole:
    not.w d0
    or.w d0,[a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    not.w d0
    and.w d6,d0
    or.w d0,[a1]
    jmp [a3]
    .dbyt $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    not.w d0
    and.w d6,d0
    or.w d0,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::NAND>: clears the bits that are set in both, and sets the others. The three
;; entries are as <LogicRoutine> says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic14
    and.w d7,d0
    Whole:
    and.w d0,[a1]
    not.w [a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    not.w d0
    eor.w d6,[a1]
    and.w d6,d0
    or.w d0,[a1]
    jmp [a3]
    .dbyt $0000
    PatternedLast:
    and.w d7,d0
    Last:
    not.w d0
    eor.w d6,[a1]
    and.w d6,d0
    or.w d0,[a1]
    bra.w EndLongLine
.endproc

;; Writes a word with the rule <LogicRules::SET>: sets the bits. The three entries are as <LogicRoutine> says, and each
;; starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
.proc Logic15
    and.w d7,d0
    Whole:
    move.w #$FFFF,[a1]
    jmp [a3]
    PatternedFirst:
    and.w d7,d0
    First:
    or.w d6,[a1]
    jmp [a3]
    .dbyt $0000, $0000, $0000, $0000
    PatternedLast:
    and.w d7,d0
    Last:
    or.w d6,[a1]
    bra.w EndLongWrittenLine
.endproc
