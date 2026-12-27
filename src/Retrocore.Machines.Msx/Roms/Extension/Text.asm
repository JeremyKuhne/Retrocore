; retrocore: style=strict

;; Fetches BASIC's text, as the main ROM's <GetNextCharacter> does: with this ROM in the page there, the main ROM's
;; restarts aren't.

;; Checks the character at HL against the byte after the call, and fetches the next one.
;; In: HL = the text at the character
;; Out: HL, A, carry, zero = as from <GetNextCharacter>
;; Errors: a different character: syntax error
.proc CheckNextCharacter
    LD A,[HL]
    EX [SP],HL
    CP [HL]
    JP NZ,SyntaxError
    INC HL
    EX [SP],HL
.endproc

;; Fetches the next character of the program text, skipping blanks and reading embedded constants.
;;
;; An embedded constant comes back as its token, with HL at the main ROM's `ConstantStandIn`.
;; In: HL = the text, just before the character
;; Out: HL = the text at the character, A = the character, carry = set for a digit, zero = set for the end of a
;;   statement
.proc GetNextCharacter
    CALL HookNextCharacter
    INC HL
    CurrentCharacter:
    LD A,[HL]
    CP ':'
    RET NC
    CP ' '
    JR Z,GetNextCharacter
    JR NC,SkipLayout::ClassifyCharacter
    OR A
    RET Z
    CP OCTAL_CONSTANT
    JR C,SkipLayout
    CP CONSTANT_REREAD
    JR NZ,ReadConstant
    LD A,[ConstantToken]
    OR A
    RET
    ReadConstant:
    CP CONSTANT_SCANNED
    JR Z,LoadSavedConstant::ResumeText
    PUSH AF
    INC HL
    LD [ConstantToken],A
    SUB INTEGER_CONSTANT
    JR NC,SaveEmbedded
    SUB (SMALL_INTEGER-INTEGER_CONSTANT) & $FF
    JR NC,SmallInteger
    CP (SHORT_INTEGER-SMALL_INTEGER) & $FF
    JR NZ,ReadTwoBytes
    LD A,[HL]
    INC HL
    SmallInteger:
    LD [ConstantText],HL
    LD H,0
    StoreSmallInteger:
    LD L,A
    LD [ConstantValue],HL
    LD A,2                              ; an integer
    LD [ConstantType],A
    LD HL,Basic::ConstantStandIn
    POP AF
    OR A
    RET
    ReadTwoBytes:
    LD A,[HL]
    INC HL
    INC HL
    LD [ConstantText],HL
    DEC HL
    LD H,[HL]
    JR StoreSmallInteger
.endproc

;; Moves the constant last read into the <Accumulator> and fetches the character after it. Nothing here calls this.
.proc LoadSavedConstant
    CALL LoadConstant
    ResumeText:
    LD HL,[ConstantText]
    JR GetNextCharacter::CurrentCharacter
.endproc

;; Copies an integer, single or double constant into <ConstantValue>, for <GetNextCharacter>.
.proc SaveEmbedded
    INC A                               ; 0, 1 or 3 become the type: 2, 4 or 8
    RLCA
    LD [ConstantType],A
    PUSH DE
    PUSH BC
    LD DE,ConstantValue
    CALL LoadConstant::CopyBytes
    POP BC
    POP DE
    LD [ConstantText],HL
    POP AF
    LD HL,Basic::ConstantStandIn
    OR A
    RET
.endproc

;; Skips tabs and line feeds, for <GetNextCharacter>.
.proc SkipLayout
    CP CHAR_TAB
    JP NC,GetNextCharacter
    ;; Sets carry for a digit and zero for a zero byte.
    ClassifyCharacter:
    CP '0'
    CCF
    INC A
    DEC A
    RET
.endproc

;; Moves the constant last read into the <Accumulator>, for <LoadSavedConstant>.
.proc LoadConstant
    LD A,[ConstantToken]
    CP SHORT_INTEGER
    JR NC,Number
    CP LINE_POINTER
    JR C,Number
    LD HL,[ConstantValue]
    JR NZ,LineNumber

    ; A pointer to a line: its number is 3 bytes on.
    INC HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LineNumber:
    JP UnsignedToSingle
    Number:
    LD A,[ConstantType]
    LD [ValueType],A
    CP 2
    JR NZ,CopyValue
    LD HL,[ConstantValue]
    LD [Accumulator+2],HL
    CopyValue:
    LD HL,ConstantValue
    LD DE,Accumulator
    LD A,[ValueType]
    CP 4
    JR NC,CopyBytes
    INC DE
    INC DE
    ;; Copies A bytes from HL to DE.
    CopyBytes:
    LD C,A
    LD B,0
    LDIR
    RET
.endproc
