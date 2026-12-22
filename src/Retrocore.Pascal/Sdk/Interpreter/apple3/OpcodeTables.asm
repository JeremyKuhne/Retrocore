; retrocore: style=strict
;; The dispatch tables: the routine for each opcode from <FIRST_TABLE_OPCODE> up, and for each standard procedure.

;; An entry of <OpcodeTable> for an opcode that works on real numbers, which the later System Utilities' interpreter
;; does not have.
;; Parameters:
;;   number = the opcode
;;   routine = the routine that runs it
.macro RealOpcode number, routine
    .if SYSTEM_UTILITIES
        Opcode number, NoRealMath
    .else
        Opcode number, routine
    .endif
.endmacro

;; An entry of <CspTable> for a standard procedure that works on real numbers, which the later System Utilities'
;; interpreter does not have.
;; Parameters:
;;   number = the standard procedure's number
;;   routine = the routine that runs it
.macro RealProcedure number, routine
    .if SYSTEM_UTILITIES
        StandardProcedure number, NoRealMath
    .else
        StandardProcedure number, routine
    .endif
.endmacro

    ; Fetch puts an opcode's offset in the low byte of its JMP's address, so the table starts a page. Before 1.1
    ; what was in memory before Apple built them is in the space before it, and nothing uses it.
.if VERSION >= 110
    .align 256
.elseif VERSION < 100
    ; The end of an older GraphicsWrite's table, its GraphicsInit's start, and the BIOS's name, with Sara, the
    ; Apple III's code name.
    .byte $00, $05, $01, $01, $01, $00, $00, $04, $04, $04, $00, $00, $00, $00, $00
    .byte $A9, $00, $8D, $5A, $8C
    .byte "SARABIOS", $0B, $00, $01, $00, $00, $00, $00, $00, $53
.elseif SYSTEM_UTILITIES
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $44, $0B, $00, $00, $02, $00, $01
    .byte $01, $86, $A9, $00, $85, $01, $4C, $E4, $86, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $68, $85, $04
    .byte $68, $85, $05, $68, $8D, $6A, $86, $68, $8D, $6B, $86, $68, $8D, $68, $86, $68
    .byte $8D, $69, $86, $68, $85, $FC, $68, $85, $FD, $AD, $99, $16, $8D, $FD, $16, $A9
    .byte $FC, $8D, $66, $86, $A9, $00, $8D, $67, $86, $68, $29, $7F, $CD, $93, $83, $10
    .byte $15, $AA, $BD, $9F, $83, $8D, $65, $86, $68, $68, $68, $20, $41, $86, $AA, $A5
    .byte $05, $48, $A5, $04, $48, $60, $68, $68, $68, $A2, $02, $D0, $F2, $68, $85, $04
    .byte $68, $85, $05, $68, $8D, $97, $86, $68, $8D, $98, $86, $68, $85, $08, $68, $85
    .byte $09, $68, $85, $0A, $68, $85, $0B, $AD, $99, $16, $8D, $0B, $16, $AD, $99, $16
    .byte $8D, $FD, $16, $A9, $FC, $8D, $93, $86, $A9, $00, $8D, $94, $86, $68, $29, $7F
    .byte $CD, $93, $83, $10, $00, $85, $0C, $AA, $BD, $9F, $83, $8D, $92, $86, $68, $68
    .byte $AA, $68, $8A, $29, $0C
.else
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $44, $0B, $00, $00, $02, $00, $01
    .byte $01, $79, $A9, $00, $85, $01, $4C, $E4, $79, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $68, $85, $04
    .byte $68, $85, $05, $68, $8D, $6A, $79, $68, $8D, $6B, $79, $68, $8D, $68, $79, $68
    .byte $8D, $69, $79, $68, $85, $FC, $68, $85, $FD, $AD, $99, $16, $8D, $FD, $16, $A9
    .byte $FC, $8D, $66, $79, $A9, $00, $8D, $67, $79, $68, $29, $7F, $CD, $93, $76, $10
    .byte $15, $AA, $BD, $9F, $76, $8D, $65, $79, $68, $68, $68, $20, $41, $79, $AA, $A5
    .byte $05, $48, $A5, $04, $48, $60, $68, $68, $68, $A2, $02, $D0, $F2, $68, $85, $04
    .byte $68, $85, $05, $68, $8D, $97, $79, $68, $8D, $98, $79, $68, $85, $08, $68, $85
    .byte $09, $68, $85, $0A, $68, $85, $0B, $AD, $99, $16, $8D, $0B, $16, $AD, $99, $16
    .byte $8D, $FD, $16, $A9, $FC, $8D, $93, $79, $A9, $00, $8D, $94, $79, $68, $29, $7F
    .byte $CD, $93, $76, $10, $32, $85, $0C, $AA, $BD, $9F, $76, $8D, $92, $79, $68, $68
    .byte $AA, $68, $8A, $29, $0C
.endif

;; The routine that runs each opcode from <FIRST_TABLE_OPCODE> ($80) up, in opcode order.
OpcodeTable:
    Opcode $80, Pcodes::AbsoluteInteger
    RealOpcode $81, Pcodes::AbsoluteReal
    Opcode $82, Pcodes::AddIntegers
    RealOpcode $83, Pcodes::AddReals
    Opcode $84, Pcodes::LogicalAnd
    Opcode $85, Pcodes::SetDifference
    Opcode $86, Pcodes::DivideIntegers
    RealOpcode $87, Pcodes::DivideReals
    Opcode $88, Pcodes::CheckRange
    RealOpcode $89, Pcodes::FloatNextToTop
    RealOpcode $8A, Pcodes::FloatTop
    Opcode $8B, Pcodes::InSet
    Opcode $8C, Pcodes::SetIntersection
    Opcode $8D, Pcodes::LogicalOr
    Opcode $8E, Pcodes::ModuloIntegers
    Opcode $8F, Pcodes::MultiplyIntegers
    RealOpcode $90, Pcodes::MultiplyReals
    Opcode $91, Pcodes::NegateInteger
    RealOpcode $92, Pcodes::NegateReal
    Opcode $93, Pcodes::LogicalNot
    Opcode $94, Pcodes::SubrangeSet
    Opcode $95, Pcodes::SubtractIntegers
    RealOpcode $96, Pcodes::SubtractReals
    Opcode $97, Pcodes::SingletonSet
    Opcode $98, Pcodes::SquareInteger
    RealOpcode $99, Pcodes::SquareReal
    Opcode $9A, Pcodes::StoreIndirect
    Opcode $9B, Pcodes::IndexString
    Opcode $9C, Pcodes::SetUnion
    Opcode $9D, Pcodes::LoadExtended
    Opcode $9E, Pcodes::CallStandardProcedure
    Opcode $9F, Pcodes::LoadNil
    Opcode $A0, Pcodes::AdjustSet
    Opcode $A1, Jump::IfFalse
    Opcode $A2, Pcodes::IncrementField
    Opcode $A3, Pcodes::LoadIndirect
    Opcode $A4, Pcodes::IndexArray
    Opcode $A5, Pcodes::LoadGlobalAddress
    Opcode $A6, Pcodes::LoadStringAddress
    Opcode $A7, Pcodes::LoadExtendedAddress
    Opcode $A8, Pcodes::MoveWords
    Opcode $A9, Pcodes::LoadGlobal
    Opcode $AA, Pcodes::AssignString
    Opcode $AB, Pcodes::StoreGlobal
    Opcode $AC, Pcodes::CaseJump
    Opcode $AD, Pcodes::ReturnFromProcedure
    Opcode $AE, Pcodes::CallIntermediateProcedure
    Opcode $AF, Pcodes::Equal
    Opcode $B0, Pcodes::GreaterOrEqual
    Opcode $B1, Pcodes::Greater
    Opcode $B2, Pcodes::LoadIntermediateAddress
    Opcode $B3, Pcodes::LoadMultipleConstant
    Opcode $B4, Pcodes::LessOrEqual
    Opcode $B5, Pcodes::Less
    Opcode $B6, Pcodes::LoadIntermediate
    Opcode $B7, Pcodes::NotEqual
    Opcode $B8, Pcodes::StoreIntermediate
    Opcode $B9, Jump::Always
    Opcode $BA, Pcodes::LoadPackedField
    Opcode $BB, Pcodes::StorePackedField
    Opcode $BC, Pcodes::LoadMultiple
    Opcode $BD, Pcodes::StoreMultiple
    Opcode $BE, Pcodes::LoadByte
    Opcode $BF, Pcodes::StoreByte
    Opcode $C0, Pcodes::IndexPackedArray
    Opcode $C1, Pcodes::ReturnFromBaseProcedure
    Opcode $C2, Pcodes::CallBaseProcedure
    Opcode $C3, Pcodes::EqualIntegers
    Opcode $C4, Pcodes::GreaterOrEqualIntegers
    Opcode $C5, Pcodes::GreaterIntegers
    Opcode $C6, Pcodes::LoadLocalAddress
    Opcode $C7, Pcodes::LoadConstantWord
    Opcode $C8, Pcodes::LessOrEqualIntegers
    Opcode $C9, Pcodes::LessIntegers
    Opcode $CA, Pcodes::LoadLocal
    Opcode $CB, Pcodes::NotEqualIntegers
    Opcode $CC, Pcodes::StoreLocal
    Opcode $CD, Pcodes::CallExternalProcedure
    Opcode $CE, Pcodes::CallLocalProcedure
    Opcode $CF, Pcodes::CallGlobalProcedure
    Opcode $D0, Pcodes::LoadPackedArrayAddress
    Opcode $D1, Pcodes::StoreExtended
    ; NOP, $D2 and $D7: Fetch::Skip1 steps over it.
    Opcode $D2, Fetch::Skip1
.if VERSION >= 120
    Opcode $D3, Jump::IfNotEqual
    Opcode $D4, Jump::IfEqual
.else
    ; EFJ and NFJ, which came with 1.2.
    Opcode $D3, ExecutionError::Unimplemented
    Opcode $D4, ExecutionError::Unimplemented
.endif
    Opcode $D5, Pcodes::Breakpoint
    Opcode $D6, Pcodes::ExitSystem
    Opcode $D7, Fetch::Skip1
    ; SLDL 1-16: one routine, which works out the local from the opcode.
    Opcodes $D8, $E7, Pcodes::ShortLoadLocal
    ; SLDO 1-16: one routine, which works out the global from the opcode.
    Opcodes $E8, $F7, Pcodes::ShortLoadGlobal
    Opcode $F8, Pcodes::ShortLoadIndirect::Zero
    ; SIND 1-7 (SIND 0 has its own entry point in the same routine).
    Opcodes $F9, $FF, Pcodes::ShortLoadIndirect

;; The routine that runs each standard procedure, by the number <CSP at Pcodes::CallStandardProcedure> gives it.
;; It is a page after <OpcodeTable>.
CspTable:
    StandardProcedure CSP::IOC, StandardProcedures::IoCheck
    StandardProcedure CSP::NEW, StandardProcedures::New
    ; MVL and MVR: one routine, which tells them apart by the number.
    StandardProcedure CSP::MVL, StandardProcedures::MoveLeftOrRight
    StandardProcedure CSP::MVR, StandardProcedures::MoveLeftOrRight
    StandardProcedure CSP::EXIT, StandardProcedures::ExitProcedure
    StandardProcedure CSP::UREAD, StandardProcedures::UnitRead
    StandardProcedure CSP::UWRITE, StandardProcedures::UnitWrite
.if SYSTEM_UTILITIES
    ; The Compiler's searches, which the later System Utilities do not have.
    StandardProcedure CSP::IDS, NoIdentifierSearch
    StandardProcedure CSP::TRS, NoTreeSearch
.else
    StandardProcedure CSP::IDS, StandardProcedures::IdentifierSearch
    StandardProcedure CSP::TRS, StandardProcedures::TreeSearch
.endif
    StandardProcedure CSP::TIM, StandardProcedures::Time
    StandardProcedure CSP::FLC, StandardProcedures::FillCharacters
    StandardProcedure CSP::SCN, StandardProcedures::Scan
    StandardProcedure CSP::USTAT, StandardProcedures::UnitStatus
    ; Apple III Pascal's own.
    StandardProcedure 13, StandardProcedures::AllocateVariable
.if VERSION >= 120
    StandardProcedure 14, StandardProcedures::LanguageError
    StandardProcedure 15, StandardProcedures::DuplicateWord
    StandardProcedure 16, StandardProcedures::SetLoopWords
    StandardProcedure 17, StandardProcedures::PushStaticLink
    StandardProcedure 18, StandardProcedures::CallWithStaticLink
    NoStandardProcedures 19, 20
.else
    NoStandardProcedures 14, 20
.endif
    StandardProcedure CSP::GSEG, StandardProcedures::GetSegment
    StandardProcedure CSP::RSEG, StandardProcedures::ReleaseSegment
    RealProcedure CSP::TNC, StandardProcedures::Truncate
    RealProcedure CSP::RND, StandardProcedures::Round
    ; SIN, COS, LOG, ATAN, LN, EXP and SQT: the TRANSCEND unit, in SYSTEM.LIBRARY, has these. Before 1.0, SIN's number
    ; is another procedure's.
.if VERSION >= 100
    StandardProcedure CSP::SIN, ExecutionError::Unimplemented
.else
    StandardProcedure CSP::SIN, StandardProcedures::SetSegmentFile
.endif
    StandardProcedure CSP::COS, ExecutionError::Unimplemented
    StandardProcedure CSP::LOG, ExecutionError::Unimplemented
    StandardProcedure CSP::ATAN, ExecutionError::Unimplemented
    StandardProcedure CSP::LN, ExecutionError::Unimplemented
    StandardProcedure CSP::EXP, ExecutionError::Unimplemented
    StandardProcedure CSP::SQT, ExecutionError::Unimplemented
    StandardProcedure CSP::MRK, StandardProcedures::MarkHeap
    StandardProcedure CSP::RLS, StandardProcedures::ReleaseHeap
    StandardProcedure CSP::IOR, StandardProcedures::IoResult
    StandardProcedure CSP::UBUSY, StandardProcedures::UnitBusy
    RealProcedure CSP::POT, StandardProcedures::PowerOfTen
    StandardProcedure CSP::UWAIT, StandardProcedures::UnitWait
    StandardProcedure CSP::UCLEAR, StandardProcedures::UnitClear
    StandardProcedure CSP::HLT, StandardProcedures::Halt
    StandardProcedure CSP::MEMA, StandardProcedures::MemoryAvailable
