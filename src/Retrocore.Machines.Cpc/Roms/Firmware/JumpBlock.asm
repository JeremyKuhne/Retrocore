; retrocore: style=strict

;; The firmware jump block, through which programs call the firmware: `RST $08` or `RST $28` with an address for each
;; entry, from $BB00 in the RAM.
;;
;; The first ones turn the upper ROM off while the routine runs. The last <FIRM_JUMP_COUNT> leave it as it is.

.scope Machine continued

;; Writes the firmware jump block afresh.
;; Keeps: IX, IY
;; Also: JUMP_RESTORE (SOFT968)
.proc RestoreJumps
.if MODEL = 464
    LD DE,JumpBlockRoutines
    LD HL,JUMP_BLOCK
.else
    LD HL,JumpBlockRoutines
    LD DE,JUMP_BLOCK
.endif
    LD BC,LOW_JUMP_COUNT<<8|$CF         ; RST $08
    CALL NextJump
    LD BC,FIRM_JUMP_COUNT<<8|$EF        ; RST $28
    NextJump:
.if MODEL = 464
    LD [HL],C
    INC HL
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    EX DE,HL
    LD A,C
.else
    LD A,C
    LD [DE],A
    INC DE
    LDI
    INC BC                              ; LDI counts down
.endif
    CPL
    RLCA
    RLCA
    AND $80                             ; RST $08 needs bit 15 set, to turn the upper ROM off
    OR [HL]
.if MODEL = 464
    EX DE,HL
    LD [HL],A
.else
    LD [DE],A
.endif
    INC DE
    INC HL
    DJNZ NextJump
    RET
.endproc

;; The routines of the firmware jump block, in its order.
JumpBlockRoutines:
    .word Keyboard::Initialize
    .word Keyboard::Reset
    .word Keyboard::WaitCharacter
    .word Keyboard::ReadCharacter
    .word Keyboard::ReturnCharacter
    .word Keyboard::SetExpansion
    .word Keyboard::GetExpansion
    .word Keyboard::SetExpansionBuffer
    .word Keyboard::WaitKey
    .word Keyboard::ReadKey
    .word Keyboard::TestKey
    .word Keyboard::GetLocks
    .word Keyboard::GetJoysticks
    .word Keyboard::SetNormalKey
    .word Keyboard::GetNormalKey
    .word Keyboard::SetShiftedKey
    .word Keyboard::GetShiftedKey
    .word Keyboard::SetControlKey
    .word Keyboard::GetControlKey
    .word Keyboard::SetRepeat
    .word Keyboard::GetRepeat
    .word Keyboard::SetDelay
    .word Keyboard::GetDelay
    .word Keyboard::ArmBreak
    .word Keyboard::DisarmBreak
    .word Keyboard::KickBreak
    .word Text::Initialize
    .word Text::Reset
    .word Text::EnableDisplay
    .word Text::DisableDisplay
    .word Text::Output
    .word Text::WriteCharacter
    .word Text::ReadCharacter
    .word Text::SetGraphicCharacters
    .word Text::SetWindow
    .word Text::GetWindow
    .word Text::ClearWindow
    .word Text::SetColumn
    .word Text::SetRow
    .word Text::SetCursor
    .word Text::GetCursor
    .word Text::EnableCursor
    .word Text::DisableCursor
    .word Text::TurnCursorOn
    .word Text::TurnCursorOff
    .word Text::ValidateCursor
    .word Text::PlaceCursor
    .word Text::PlaceCursor
    .word Text::SetPen
    .word Text::GetPen
    .word Text::SetPaper
    .word Text::GetPaper
    .word Text::SwapInks
    .word Text::SetBackground
    .word Text::GetBackground
    .word Text::GetMatrix
    .word Text::SetMatrix
    .word Text::SetMatrixTable
    .word Text::GetMatrixTable
    .word Text::GetControls
    .word Text::SelectStream
    .word Text::SwapStreams
    .word Graphics::Initialize
    .word Graphics::Reset
    .word Graphics::MoveAbsolute
    .word Graphics::MoveRelative
    .word Graphics::GetPosition
    .word Graphics::SetOrigin
    .word Graphics::GetOrigin
    .word Graphics::SetWindowWidth
    .word Graphics::SetWindowHeight
    .word Graphics::GetWindowWidth
    .word Graphics::GetWindowHeight
    .word Graphics::ClearWindow
    .word Graphics::SetPen
    .word Graphics::GetPen
    .word Graphics::SetPaper
    .word Graphics::GetPaper
    .word Graphics::PlotAbsolute
    .word Graphics::PlotRelative
    .word Graphics::TestAbsolute
    .word Graphics::TestRelative
    .word Graphics::LineAbsolute
    .word Graphics::LineRelative
    .word Graphics::WriteCharacter
    .word Screen::Initialize
    .word Screen::Reset
    .word Screen::SetOffset
    .word Screen::SetBase
    .word Screen::GetLocation
    .word Screen::SetMode
    .word Screen::GetMode
    .word Screen::Clear
    .word Screen::GetCharacterLimits
    .word Screen::GetCharacterPosition
    .word Screen::GetDotPosition
    .word Screen::NextByte
    .word Screen::PreviousByte
    .word Screen::NextLine
    .word Screen::PreviousLine
    .word Screen::EncodeInk
    .word Screen::DecodeInk
    .word Screen::SetInk
    .word Screen::GetInk
    .word Screen::SetBorder
    .word Screen::GetBorder
    .word Screen::SetFlashing
    .word Screen::GetFlashing
    .word Screen::FillBox
    .word Screen::FloodBox
    .word Screen::InvertCharacter
    .word Screen::HardwareRoll
    .word Screen::SoftwareRoll
    .word Screen::ExpandCharacter
    .word Screen::CompressCharacter
    .word Screen::SetAccess
    .word Screen::FillPixels
    .word Screen::HorizontalLine
    .word Screen::VerticalLine
    .word Cassette::Initialize
    .word Cassette::SetSpeed
    .word Cassette::SetMessages
    .word Cassette::StartMotor
    .word Cassette::StopMotor
    .word Cassette::SetMotor
    .word Cassette::OpenInput
    .word Cassette::CloseInput
    .word Cassette::AbandonInput
    .word Cassette::ReadCharacter
    .word Cassette::ReadFile
    .word Cassette::ReturnCharacter
    .word Cassette::TestEndOfFile
    .word Cassette::OpenOutput
    .word Cassette::CloseOutput
    .word Cassette::AbandonOutput
    .word Cassette::WriteCharacter
    .word Cassette::WriteFile
    .word Cassette::ShowCatalog
    .word Cassette::Write
    .word Cassette::Read
    .word Cassette::Check
    .word Sound::Initialize
    .word Sound::QueueSound
    .word Sound::GetStatus
    .word Sound::ArmEvent
    .word Sound::ReleaseChannels
    .word Sound::Hold
    .word Sound::Continue
    .word Sound::SetVolumeEnvelope
    .word Sound::SetToneEnvelope
    .word Sound::GetVolumeEnvelope
    .word Sound::GetToneEnvelope
    .word Kernel::ChokeOff
    .word Kernel::WalkRoms
    .word Kernel::InitializeRom
    .word Kernel::LogExtension
    .word Kernel::FindCommand
    .word Kernel::NewFrameFly
    .word Kernel::AddFrameFly
    .word Kernel::DeleteFrameFly
    .word Kernel::NewFastTicker
    .word Kernel::AddFastTicker
    .word Kernel::DeleteFastTicker
    .word Kernel::AddTicker
    .word Kernel::DeleteTicker
    .word Kernel::InitializeEvent
    .word Kernel::KickEvent
    .word Kernel::ResetSync
    .word Kernel::DeleteSync
    .word Kernel::NextSync
    .word Kernel::DoSync
    .word Kernel::DoneSync
    .word Kernel::DisableEvents
    .word Kernel::EnableEvents
    .word Kernel::DisarmEvent
    .word Kernel::GetTime
    .word Kernel::SetTime
    .word BootProgram
    .word StartProgram
    .word WaitFlyback
    .word SetMode
    .word SetScreenOffset
    .word ClearInks
    .word SetInks
    .word ResetPrinter
    .word PrintCharacter
    .word TestPrinterBusy
    .word SendPrinter
    .word SetSoundRegister
    .word RestoreJumps
.if MODEL = 664
    .word Keyboard::SetLocks
    .word Keyboard::Flush
    .word Text::GetFlags
    .word Graphics::SetDefaults
    .word Graphics::SetBackground
    .word Graphics::SetFirstPoint
    .word Graphics::SetLineMask
    .word Graphics::FromUser
    .word Graphics::Fill
    .word Screen::SetPosition
    .word SetPrintTranslation
.elseif MODEL = 6128
    .word Keyboard::SetLocks
    .word Keyboard::Flush
    .word Text::GetFlags
    .word Graphics::SetDefaults
    .word Graphics::SetBackground
    .word Graphics::SetFirstPoint
    .word Graphics::SetLineMask
    .word Graphics::FromUser
    .word Graphics::Fill
    .word Screen::SetPosition
    .word SetPrintTranslation
    .word Kernel::SetBanks
.endif
    .word Editor::Edit
    .word Math::Copy
    .word Math::FromInteger
    .word Math::FromLong
    .word Math::ToInteger
    .word Math::Round
    .word Math::Truncate
    .word Math::Floor
    .word Math::ToDecimal
    .word Math::MultiplyByPowerOfTen
    .word Math::Add
.if MODEL = 464
    .word Math::Subtract
.else
    .word Math::Random
.endif
    .word Math::SubtractFrom
    .word Math::Multiply
    .word Math::Divide
.if MODEL = 464
    .word Math::ScaleByPowerOfTwo
.else
    .word Math::LastRandom
.endif
    .word Math::Compare
    .word Math::Negate
    .word Math::GetSign
    .word Math::SetAngleUnit
    .word Math::SetPi
    .word Math::SquareRoot
    .word Math::Power
    .word Math::Log
    .word Math::Log10
    .word Math::Exp
    .word Math::Sine
    .word Math::Cosine
    .word Math::Tangent
    .word Math::Arctangent
    .word Math::FromFiveBytes
    .word Math::ResetRandom
    .word Math::SeedRandom
.if MODEL = 464
    .word Math::Random
    .word Math::LastRandom
    .word Math::SplitInteger
    .word Math::SplitUnsigned
    .word Math::JoinInteger
    .word Math::AddIntegers
    .word Math::SubtractIntegers
    .word Math::SubtractIntegerFrom
    .word Math::MultiplyIntegers
    .word Math::DivideIntegers
    .word Math::Modulo
    .word Math::MultiplyUnsigned
    .word Math::DivideUnsigned
    .word Math::CompareIntegers
    .word Math::NegateInteger
    .word Math::SignOfInteger
.endif

;; Copies a pack's indirections to their place in the RAM.
;; In: HL = how many bytes, where they go, and the bytes
;; Keeps: A, IX, IY
.proc CopyJumps
    LD C,[HL]
    LD B,0
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LDIR
    RET
.endproc

.if MODEL = 464

    .res 11, $C7                        ; not used

.endif

.endscope
