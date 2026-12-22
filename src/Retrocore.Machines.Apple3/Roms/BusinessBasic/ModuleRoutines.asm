; retrocore: style=strict
; The table of routines for invokable modules.

; ---------------------------------------------------------------------------------------------------------------------
; Routines for invokable modules
; ---------------------------------------------------------------------------------------------------------------------

;; What an address in BASIC's banked memory, $2000-$9FFF, is above the same byte's address as a pointer through a
;; bank pair, as BASIC gives modules its data.
BANK_PAIR_OFFSET = $2000

;; One entry of <ModuleRoutines>: a routine's address, or a table's, at its number.
;; Parameters:
;;   number = the number modules call it by
;;   address = the routine or the table
.macro ModuleRoutine number, address
    .assert * - ModuleRoutines = 2 * number, "Each routine's entry is at twice its number in ModuleRoutines."
    .word address
.endmacro

;; The routines BASIC lends invokable modules and `PERFORM`, by number: <Modules::CallBasic> calls entry n for routine
;; n.
;;
;; Modules use the numbers, so no entry may move, though entries 11, 20, 22 and 35 were other routines in 1.0. Four
;; entries are data rather than routines: the two keyword lists, <ReservedWords> and <ExtendedReservedWords>, and
;; <NumberBuffer>, given <BANK_PAIR_OFFSET> lower than BASIC's own addresses, and the last, the table's own address. The
;; table must end where <Modules::CallBasic> starts, as <Modules::CallBasic> takes that for the table's end and refuses
;; a number past it (1.0 doesn't check).
;; Also: JMPRTAB (BB13)
ModuleRoutines:
    ModuleRoutine 0, EvaluateSubexpression
    ModuleRoutine 1, FindVariable
    ModuleRoutine 2, OpenGap
    ModuleRoutine 3, CloseGap
    ModuleRoutine 4, MoveRangeUp::Unchecked
    ModuleRoutine 5, RejectDirectMode
    ModuleRoutine 6, ReadLineNumber
    ModuleRoutine 7, Statements::GoTo::ToLineNumber
    ModuleRoutine 8, ConvertToAddress
    ModuleRoutine 9, FindLine::FromLine
    ModuleRoutine 10, FindLine
    .if VERSION = 100
    ModuleRoutine 11, MatchTwoByteToken
    .else
    ModuleRoutine 11, Console::Initialize
    .endif
    ModuleRoutine 12, ReservedWords-BANK_PAIR_OFFSET
    ModuleRoutine 13, Strings::FindFromDescriptor
    ModuleRoutine 14, ReportError
    ModuleRoutine 15, ReportSosError
    ModuleRoutine 16, Segments::Shrink
    ModuleRoutine 17, Segments::Grow
    ModuleRoutine 18, Strings::ReleaseFac
    ModuleRoutine 19, Strings::FreeSpaceIfReleased
    .if VERSION = 100
    ModuleRoutine 20, Strings::ReleaseDescriptor
    .else
    ModuleRoutine 20, Strings::FreeFacTemporary
    .endif
    ModuleRoutine 21, Strings::FreeSpace
    .if VERSION = 100
    ModuleRoutine 22, Files::OpenNamed
    .else
    ModuleRoutine 22, Files::OpenOfType
    .endif
    ModuleRoutine 23, SosCalls::Call
    ModuleRoutine 24, Files::CloseAll
    ModuleRoutine 25, ReturnSignedWord
    ModuleRoutine 26, FacToNonnegativeInteger
    ModuleRoutine 27, Float::ReadNumber
    ModuleRoutine 28, NextStatement::SavePlace
    ModuleRoutine 29, FindVariable::ValidFirst
    ModuleRoutine 30, Variables::SimpleVariableOffset
    ModuleRoutine 31, Variables::VariableOffset::ArrayElement
    ModuleRoutine 32, FindStatementEnd
    ModuleRoutine 33, Strings::CopyText
    ModuleRoutine 34, AssignString
    .if VERSION = 100
    ModuleRoutine 35, PushGoSubEntry
    .else
    ModuleRoutine 35, AssignFac
    .endif
    ModuleRoutine 36, Float::FormatFac
    ModuleRoutine 37, ExecuteStatement::StatementReturn
    ModuleRoutine 38, Modules::CallModule
    ModuleRoutine 39, Functions::Int
    ModuleRoutine 40, NumberBuffer-BANK_PAIR_OFFSET
    ModuleRoutine 41, ExtendedReservedWords-BANK_PAIR_OFFSET
    ModuleRoutine 42, SosCalls::SetUp
    ModuleRoutine 43, SosCalls::MakeFileCall
    ModuleRoutine 44, Functions::ConvString
    ModuleRoutine 45, ModuleRoutines
.assert * = Modules::CallBasic, "ModuleRoutines must end where Modules::CallBasic starts, which takes that as its end."
