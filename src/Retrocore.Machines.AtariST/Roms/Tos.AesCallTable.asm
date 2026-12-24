; retrocore: style=strict
;; TOS: THE AES'S CALLS
;;
;; The addresses for the functions of the AES. Tos.asm describes the system as a whole.

;; The parts of <RunGemCall> for the AES's functions from 10 on.
GemRoutines:
    Long RunGemCall::StartProgram ; 10
    Long RunGemCall::Read ; 11
    Long RunGemCall::Write ; 12
    Long RunGemCall::FindProgram ; 13
    Long RunGemCall::Play ; 14
    Long RunGemCall::Record ; 15
    Long RunGemCall::Refuse ; 16
    Long RunGemCall::Refuse ; 17
    Long RunGemCall::Refuse ; 18
    Long RunGemCall::EndProgram ; 19
    Long RunGemCall::AwaitKey ; 20
    Long RunGemCall::AwaitButton ; 21
    Long RunGemCall::AwaitPlace ; 22
    Long RunGemCall::AwaitMessage ; 23
    Long RunGemCall::AwaitTime ; 24
    Long RunGemCall::AwaitMany ; 25
    Long RunGemCall::SetClicks ; 26
    Long RunGemCall::Refuse ; 27
    Long RunGemCall::Refuse ; 28
    Long RunGemCall::Refuse ; 29
    Long RunGemCall::ShowMenu ; 30
    Long RunGemCall::CheckLine ; 31
    Long RunGemCall::EnableLine ; 32
    Long RunGemCall::InvertTitle ; 33
    Long RunGemCall::SetLine ; 34
    Long RunGemCall::RegisterName ; 35
    Long RunGemCall::Refuse ; 36
    Long RunGemCall::Refuse ; 37
    Long RunGemCall::Refuse ; 38
    Long RunGemCall::Refuse ; 39
    Long RunGemCall::AddChild ; 40
    Long RunGemCall::Remove ; 41
    Long RunGemCall::Draw ; 42
    Long RunGemCall::Find ; 43
    Long RunGemCall::Place ; 44
    Long RunGemCall::Reorder ; 45
    Long RunGemCall::Edit ; 46
    Long RunGemCall::Change ; 47
    Long RunGemCall::Refuse ; 48
    Long RunGemCall::Refuse ; 49
    Long RunGemCall::DoDialog ; 50
    Long RunGemCall::StartDialog ; 51
    Long RunGemCall::Alert ; 52
    Long RunGemCall::TellError ; 53
    Long RunGemCall::Center ; 54
    Long RunGemCall::DialogKey ; 55
    Long RunGemCall::DialogButton ; 56
    Long RunGemCall::Refuse ; 57
    Long RunGemCall::Refuse ; 58
    Long RunGemCall::Refuse ; 59
    Long RunGemCall::Refuse ; 60
    Long RunGemCall::Refuse ; 61
    Long RunGemCall::Refuse ; 62
    Long RunGemCall::Refuse ; 63
    Long RunGemCall::Refuse ; 64
    Long RunGemCall::Refuse ; 65
    Long RunGemCall::Refuse ; 66
    Long RunGemCall::Refuse ; 67
    Long RunGemCall::Refuse ; 68
    Long RunGemCall::Refuse ; 69
    Long RunGemCall::RubberBox ; 70
    Long RunGemCall::Drag ; 71
    Long RunGemCall::Move ; 72
    Long RunGemCall::Grow ; 73
    Long RunGemCall::Shrink ; 74
    Long RunGemCall::Watch ; 75
    Long RunGemCall::Slide ; 76
    Long RunGemCall::TellHandle ; 77
    .if TOS_VERSION >= $104
    Long RunGemCall::ChangePointer ; 78
    .else
    Long RunGemCall::TestWords ; 78
    .endif
    Long RunGemCall::MouseState ; 79
    Long RunGemCall::ReadScrap ; 80
    Long RunGemCall::WriteScrap ; 81
    Long RunGemCall::Refuse ; 82
    Long RunGemCall::Refuse ; 83
    Long RunGemCall::Refuse ; 84
    Long RunGemCall::Refuse ; 85
    Long RunGemCall::Refuse ; 86
    Long RunGemCall::Refuse ; 87
    Long RunGemCall::Refuse ; 88
    Long RunGemCall::Refuse ; 89
    Long RunGemCall::ChooseFile ; 90
    .if TOS_VERSION >= $104
    Long RunGemCall::ChooseTitled ; 91
    .else
    Long RunGemCall::Refuse ; 91
    .endif
    Long RunGemCall::Refuse ; 92
    Long RunGemCall::Refuse ; 93
    Long RunGemCall::Refuse ; 94
    Long RunGemCall::Refuse ; 95
    Long RunGemCall::Refuse ; 96
    Long RunGemCall::Refuse ; 97
    Long RunGemCall::Refuse ; 98
    Long RunGemCall::Refuse ; 99
    Long RunGemCall::NewWindow ; 100
    Long RunGemCall::Open ; 101
    Long RunGemCall::Close ; 102
    Long RunGemCall::Delete ; 103
    Long RunGemCall::GetField ; 104
    Long RunGemCall::SetField ; 105
    Long RunGemCall::FindWindow ; 106
    Long RunGemCall::Update ; 107
    Long RunGemCall::Calculate ; 108
    .if TOS_VERSION >= $104
    Long RunGemCall::Renew ; 109
    .else
    Long RunGemCall::Refuse ; 109
    .endif
    Long RunGemCall::LoadIt ; 110
    Long RunGemCall::FreeIt ; 111
    Long RunGemCall::FindPart ; 112
    Long RunGemCall::SetPart ; 113
    Long RunGemCall::ConvertPlace ; 114
    Long RunGemCall::Refuse ; 115
    Long RunGemCall::Refuse ; 116
    Long RunGemCall::Refuse ; 117
    Long RunGemCall::Refuse ; 118
    Long RunGemCall::Refuse ; 119
    Long RunGemCall::ReadShell ; 120
    Long RunGemCall::WriteShell ; 121
    Long RunGemCall::GetText ; 122
    Long RunGemCall::PutText ; 123
    Long RunGemCall::FindFile ; 124
    Long RunGemCall::FindIt ; 125
    .if TOS_VERSION >= $104 && TOS_VERSION < $200
    Long RunGemCall::Refuse ; 126
    .endif
