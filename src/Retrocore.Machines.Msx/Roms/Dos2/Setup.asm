; retrocore: style=strict

;; The start of MSX-DOS2's memory: the second bank of the ROM, which finds the RAM, installs the code that stays in RAM
;; and copies the kernel to its segment.

;; The entry of the second bank for <FindMappers>. The first bank calls the bank's five entries.
.proc FindMappersEntry
    JP FindMappers
.endproc

;; The entry for <SetUpMemory>.
.proc SetUpMemoryEntry
    JP SetUpMemory
.endproc

;; The entry for <CopyMessage>.
.proc CopyMessageEntry
    JP CopyMessage
.endproc

;; The entry for <CopyErrorText>.
.proc CopyErrorTextEntry
    JP CopyErrorText
.endproc

;; The entry for <ExtendedBios>.
.proc ExtendedBiosEntry
    JP ExtendedBios
.endproc

;; Sets up the memory of MSX-DOS2: the table of memory mappers, <ResidentCode>, and the kernel with its variables.
;; In: A = the slot of the RAM in page 2
;; Out: F = carry if there is too little memory
.proc SetUpMemory
    DI
    CALL SetUpMappers
    RET C
    CALL InstallResident
    RET C
    LD A,1
    LD [CurrentDrive],A                 ; drive A
    LD A,[Bios::Version]                ; bit 7 set for 50 interrupts a second
    RLCA
    SBC A,A
    ADD A,6                             ; 6 for 60 interrupts, 5 for 50
    LD [TenthTicks],A
    LD [RandomSource],A
    LD HL,FirstSegments
    LD DE,ProgramSegments
    LD BC,4
    LDIR
    LD A,[DataSegment]                  ; the kernel's variables
    CALL PutPage2
    CALL MakeCapitals
    LD A,[KernelSegment]
    CALL PutPage0

    ; Four bytes of code on the stack, for <CopyKernel>.
    LD HL,$C9F1                         ; `POP AF` and `RET`
    PUSH HL
    LD HL,$B0ED                         ; `LDIR`
    PUSH HL
    LD HL,KernelCopied                  ; where the last `RET` goes
    PUSH HL
    LD HL,SelectBank
    PUSH HL
    LD A,[BankNumber]
    PUSH AF
    LD HL,6                             ; the code on the stack is below three words
    ADD HL,SP
    PUSH HL                             ; where <CopyKernel> goes
    CALL SelectRamPage0
.endproc

;; Copies the kernel from the third bank to page 0, by code on the stack, since this bank goes away meanwhile.
;;
;; That code is an `LDIR`, a `POP AF` that takes this bank's number and a `RET` that goes to <SelectBank> with it, which
;; returns to <KernelCopied>.
.proc CopyKernel
    LD HL,KERNEL_IMAGE
    LD DE,KernelStart
    LD BC,KERNEL_BYTES
    LD A,2                              ; the third bank
    JP SelectBank
.endproc

;; Starts the kernel, and gives page 0 the BIOS and page 2 the program's segment again.
;; Out: F = carry if there is too little memory for the kernel
.proc KernelCopied
    POP HL                              ; the four bytes of code
    POP HL
    CALL KernelStart
    EX AF,AF'
    DI
    LD A,[ExpandedSlots]                ; the BIOS's slot
    LD H,0                              ; page 0
    CALL Bios::SelectSlot
    LD A,[ProgramSegments+2]
    CALL PutPage2
    LD A,[ProgramSegments]
    CALL PutPage0
    EI
    EX AF,AF'
    RET
.endproc

;; Fills <CapitalLetters>, for the computer's set of characters.
.proc MakeCapitals
    LD A,[Bios::Version]
    AND $0F                             ; the number of the character set
    LD [CrunchBuffer],A
    LD HL,CapitalLetters
    XOR A
    LD B,A
    NextCharacter:
    PUSH AF
    CALL GetCapital
    LD [HL],A
    POP AF
    INC A
    INC HL
    DJNZ NextCharacter
    RET
.endproc

;; Gives the capital letter of a character, by <CapitalRules>.
;; In: A = the character, CrunchBuffer = the number of the character set
;; Out: A = the capital letter
;; Keeps: BC, HL
.proc GetCapital
    PUSH HL
    PUSH BC
    PUSH AF
    LD A,[CrunchBuffer]
    AND 3                               ; there are rules for four
    ADD A,A
    LD C,A
    LD B,0
    LD HL,CapitalRules
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    POP AF
    LD B,[HL]                           ; the number of ranges
    INC HL
    NextRange:
    CP [HL]                             ; the first character
    INC HL
    JR C,Skip
    CP [HL]                             ; the one after the last
    JR C,InRange
    Skip:
    INC HL
    INC HL
    DJNZ NextRange
    CP $80
    JR C,Finish
    CP $C0
    JR NC,Finish
    LD C,[HL]                           ; the address of the table for $80 to $BF, less 128
    INC HL
    LD H,[HL]
    LD L,C
    LD C,A
    ADD HL,BC
    LD A,[HL]
    JR Finish
    InRange:
    INC HL
    ADD A,[HL]                          ; the difference
    Finish:
    POP BC
    POP HL
    RET
.endproc

;; For each set of characters the address of its rules: the number of ranges, for each its first character, the
;; character after its last and what to add for the capital letter, and then the address of a table for the characters
;; $80 to $BF, less 128.
CapitalRules:
    .word JapaneseRules, InternationalRules, ThirdRules, FourthRules
JapaneseRules:
    .byte 1
    .byte 'a', 'z' + 1, 'A' - 'a' & $FF
    .word SameLetters - 128
InternationalRules:
    .byte 1
    .byte 'a', 'z' + 1, 'A' - 'a' & $FF
    .word InternationalCapitals - 128
ThirdRules:
    .byte 1
    .byte 'a', 'z' + 1, 'A' - 'a' & $FF
    .word SameLetters - 128
FourthRules:
    .byte 2
    .byte 'a', 'z' + 1, 'A' - 'a' & $FF
    .byte $C0, $DF, $E0
    .word SameLetters - 128

;; The characters $80 to $BF for the sets whose characters there have no capital letters.
SameLetters:
    .byte $80, $81, $82, $83, $84, $85, $86, $87, $88, $89, $8A, $8B, $8C, $8D, $8E, $8F
    .byte $90, $91, $92, $93, $94, $95, $96, $97, $98, $99, $9A, $9B, $9C, $9D, $9E, $9F
    .byte $A0, $A1, $A2, $A3, $A4, $A5, $A6, $A7, $A8, $A9, $AA, $AB, $AC, $AD, $AE, $AF
    .byte $B0, $B1, $B2, $B3, $B4, $B5, $B6, $B7, $B8, $B9, $BA, $BB, $BC, $BD, $BE, $BF

;; The capital letters of the characters $80 to $BF in the international set, some without their accent.
InternationalCapitals:
    .byte $80, $9A, $45, $41, $8E, $41, $8F, $80, $45, $45, $45, $49, $49, $49, $8E, $8F
    .byte $90, $92, $92, $4F, $99, $4F, $55, $55, $59, $99, $9A, $9B, $9C, $9D, $9E, $9F
    .byte $41, $49, $4F, $55, $A5, $A5, $A6, $A7, $A8, $A9, $AA, $AB, $AC, $AD, $AE, $AF
    .byte $B0, $B0, $B2, $B2, $B4, $B4, $B6, $B6, $B8, $B8, $BA, $BB, $BC, $BD, $BE, $BF

;; Takes memory at the top for two stacks and <ResidentCode>, copies the code there, adds its address to what
;; <ResidentAddresses> tells, sets the jumps to it up and puts the slots of this computer into its instructions.
;; Out: F = carry if there is too little memory
.proc InstallResident
    LD HL,INTERRUPT_STACK + FUNCTION_STACK + ResidentJumpOffsets - ResidentCode
    CALL TakeMemory
    RET C
    LD [HL],0
    LD E,L
    LD D,H
    INC DE
    LD BC,INTERRUPT_STACK
    LDIR
    LD [InterruptStack],HL
    LD BC,FUNCTION_STACK
    LDIR
    LD [FunctionStack],HL
    EX DE,HL
    LD HL,ResidentCode
    PUSH DE                             ; the address of the code
    LD BC,ResidentJumpOffsets - ResidentCode
    LDIR

    ; Make the jumps from <ResidentJumps> on.
    LD BC,ResidentJumps
    LD HL,ResidentJumpOffsets
    NextJump:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,D
    OR E
    JR Z,JumpsMade
    EX [SP],HL
    EX DE,HL
    ADD HL,DE
    EX DE,HL
    EX [SP],HL
    LD A,$C3                            ; `JP`
    LD [BC],A
    INC BC
    LD A,E
    LD [BC],A
    INC BC
    LD A,D
    LD [BC],A
    INC BC
    JR NextJump
    JumpsMade:
    POP DE                              ; DE is the address of the code from here on
    LD HL,ResidentAddresses
    NextAddress:
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,B
    OR C
    JR Z,AddressesMade
    PUSH HL
    LD H,B
    LD L,C
    ADD HL,DE
    LD A,[HL]
    ADD A,E
    LD [HL],A
    INC HL
    LD A,[HL]
    ADC A,D
    LD [HL],A
    POP HL
    JR NextAddress

    ; Put the kernel's segment and RAM's slot into the instructions.
    AddressesMade:
    LD A,[KernelSegment]
    LD HL,RunInterrupt::KernelSegment+1
    ADD HL,DE
    LD [HL],A
    LD A,[RamSlot3]
    AND 3                               ; the primary slot
    LD HL,SelectRamPage0Code::PrimarySlot+1
    ADD HL,DE
    LD [HL],A
    LD C,A
    LD B,0
    RLCA                                ; pages 0 and 2
    RLCA
    RLCA
    RLCA
    OR C
    LD HL,EnterKernelCode::PrimarySlot+1
    ADD HL,DE
    LD [HL],A
    LD A,[RamSlot3]
    BIT 7,A                             ; bit 7 set for a secondary slot
    JR Z,HaveRam
    LD HL,SelectRamPage0Code::Skip
    ADD HL,DE
    LD [HL],B
    INC HL
    LD [HL],B
    LD HL,LeaveKernelCode::Skip
    ADD HL,DE
    LD [HL],B
    INC HL
    LD [HL],B
    LD HL,EnterKernelCode::Skip
    ADD HL,DE
    LD [HL],B
    INC HL
    LD [HL],B
    LD HL,WriteRamSecondary
    ADD HL,DE
    LD [HL],$32                         ; `LD [address],A`
    RRCA
    RRCA
    AND 3                               ; the secondary slot
    LD HL,SelectRamPage0Code::SecondarySlot+1
    ADD HL,DE
    LD [HL],A
    LD L,A
    RLCA                                ; pages 0 and 2
    RLCA
    RLCA
    RLCA
    OR L
    LD HL,EnterKernelCode::SecondarySlot+1
    ADD HL,DE
    LD [HL],A
    PUSH DE
    LD HL,SecondarySlots
    ADD HL,BC
    EX DE,HL                            ; the slot's place in <SecondarySlots>, and the code in HL
    LD BC,SelectRamPage0Code::SecondaryCopy+1
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    LD BC,WriteRamSecondary::Address - SelectRamPage0Code::SecondaryCopy - 2
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    LD BC,LeaveKernelCode::SecondaryCopy - WriteRamSecondary::Address & $FFFF
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    LD BC,EnterKernelCode::SecondaryCopy - LeaveKernelCode::SecondaryCopy - 1
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    POP DE

    ; The same for the BIOS's slot.
    HaveRam:
    LD A,[ExpandedSlots]
    AND 3
    LD HL,SelectBios::PrimarySlot+1
    ADD HL,DE
    LD [HL],A
    LD C,A
    LD B,0
    RRCA                                ; page 3
    RRCA
    LD HL,RestoreSecondarySlots::PrimarySlot+1
    ADD HL,DE
    LD [HL],A
    LD A,[ExpandedSlots]
    BIT 7,A
    JR Z,HaveBios
    LD HL,SelectBios::Skip
    ADD HL,DE
    LD [HL],B
    INC HL
    LD [HL],B
    RRCA
    RRCA
    AND 3                               ; the secondary slot
    LD HL,SelectBios::SecondarySlot+1
    ADD HL,DE
    LD [HL],A
    LD A,[RamSlot3]
    XOR C                               ; do RAM and the BIOS have the same primary slot?
    AND 3
    JR NZ,OtherPrimary
    LD HL,SelectBios::WriteSecondary
    ADD HL,DE
    LD [HL],$32                         ; `LD [SecondarySlotRegister],A`
    INC HL
    LD [HL],SecondarySlotRegister & $FF
    INC HL
    LD [HL],SecondarySlotRegister / 256
    JR SetCopies
    OtherPrimary:
    LD A,$F5                            ; `PUSH AF`
    LD HL,CallBiosCode::KeepSecondary
    ADD HL,DE
    LD [HL],A
    LD HL,PrintCharactersCode::KeepSecondary
    ADD HL,DE
    LD [HL],A
    LD HL,RunInterrupt::KeepSecondary
    ADD HL,DE
    LD [HL],A
    LD HL,RunInterrupt::End
    ADD HL,DE
    LD [HL],$CD                         ; `CALL`
    LD HL,CallBiosCode::Skip
    ADD HL,DE
    LD [HL],B
    INC HL
    LD [HL],B
    LD HL,PrintCharactersCode::Skip
    ADD HL,DE
    LD [HL],B
    INC HL
    LD [HL],B
    SetCopies:
    PUSH DE
    LD HL,SecondarySlots
    ADD HL,BC
    EX DE,HL                            ; the slot's place in <SecondarySlots>, and the code in HL
    LD BC,SelectBios::SecondaryCopy+1
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    LD BC,SelectBios::NewSecondary - SelectBios::SecondaryCopy
    ADD HL,BC
    LD [HL],D
    DEC HL
    LD [HL],E
    POP DE

    ; Make the jumps of <FixedJumps>.
    HaveBios:
    LD HL,FixedJumps
    NextFixed:
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,B
    OR C
    JR Z,Finish
    LD A,$C3                            ; `JP`
    LD [BC],A
    INC BC
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX [SP],HL
    EX DE,HL
    BIT 7,H                             ; an address in page 3 doesn't count from the code's start
    JR NZ,HaveAddress
    ADD HL,DE
    HaveAddress:
    LD A,L
    LD [BC],A
    INC BC
    LD A,H
    LD [BC],A
    POP HL
    JR NextFixed
    Finish:
    OR A
    RET
.endproc

;; Jumps where MSX-DOS1 has its own, though those of <CallInKernel> and <CallKernel> are for `BLOAD` and `BSAVE` there:
;; where each is, and what it jumps to, an address in <ResidentCode> or in page 3.
FixedJumps:
    .word SelectDiskRom, SelectDiskRomCode
    .word SelectRam, SelectRamCode
    .word CopyWithRam, CopyWithRamCode
    .word AuxiliaryIn, HookAuxiliaryIn
    .word AuxiliaryOut, HookAuxiliaryOut
    .word CallInKernel, CallInKernelCode
    .word CallKernel, CallKernelCode
    .word FunctionsJump, CallFunctionCode
    .word 0
;; The code that stays in RAM, with addresses that count from its start.
ResidentCode:
.logicalorg 0
    .include "Resident.asm"
.logicalorg ResidentCode + *

;; The offsets in <ResidentCode> that the jumps from <ResidentJumps> on go to, and a 0 at the end.
ResidentJumpOffsets:
    .word CopyFromSlotCode, CopyWithSegmentCode, CallBiosCode, PrintCharactersCode, CallDiskDriverCode, JumpThroughCode
    .word InterruptCode, ReadSlot, WriteSlot, CallSlot, SelectSlot, CallSlotInline, EnterKernelCode, LeaveKernelCode
    .word SelectRamPage0Code, TakeSegmentCode, GiveSegmentCode, ReadSegmentCode, WriteSegmentCode, CallSegmentCode
    .word CallSegmentInlineCode, PutPageCode, GetPageCode, PutPage0Code, GetPage0Code, PutPage1Code, GetPage1Code
    .word PutPage2Code, GetPage2Code, PutPage3Code, GetPage3Code
    .word 0

;; The offsets in <ResidentCode> of the addresses that count from its start, for <InstallResident>, and a 0 at the end.
ResidentAddresses:
    .word SelectRamCode::Restore+1, CallDiskDriverCode::Moved+1, EndDriverCall::Moved+1, AskForDiskCode::Moved+1
    .word AskForDiskCode::Moved2+1, AskForDiskCode::Moved3+1, AskForDiskCode::Moved4+1, AskForDiskCode::Moved5+1
    .word SwapHook::Moved+1, OtherHook+1, CallInKernelCode+1, CallKernelCode+1, LeaveKernelCode::Moved+1
    .word LeaveKernelCode::Moved2+1, EnterKernelCode::Moved+1, EnterKernelCode::Moved2+1, EnterKernelCode::Moved3+1
    .word EnterKernelCode::Moved4+1, EnterKernelCode::Moved5+1, CopyWithSegmentCode::Moved+1
    .word CopyWithSegmentCode::Moved2+1, CallBiosCode::Moved+1, CallBiosCode::Moved2+1, CallBiosCode::Moved3+1
    .word CallBiosCode::Moved4+1, CallBiosCode::Moved5+1, CallBiosCode::Moved6+1, CallBiosCode::Moved7+1
    .word CallBiosCode::Moved8+1, CallBiosCode::Moved9+1, PrintCharactersCode+1, PrintCharactersCode::Moved+1
    .word PrintCharactersCode::Moved2+1, PrintCharactersCode::Moved3+1, PrintCharactersCode::Moved4+1
    .word PrintCharactersCode::Moved5+1, PrintCharactersCode::Moved6+1, InterruptCode::Moved+1
    .word InterruptCode::SameStack+1, RunInterrupt+1, RunInterrupt::Moved+1, RunInterrupt::Moved2+1
    .word RunInterrupt::Moved3+1, RunInterrupt::Moved4+1, RunInterrupt::Moved5+1, RunInterrupt::Moved6+1
    .word RunInterrupt::Moved7+1, RunInterrupt::Moved8+1, RunInterrupt::Moved9+1, RunInterrupt::End+1
    .word SelectBios::WriteSecondary+1, ReadSegmentCode::Moved+1, ReadSegmentCode::Moved2+1, ReadSegmentCode::Moved3+1
    .word WriteSegmentCode::Moved+1, WriteSegmentCode::Moved2+1, WriteSegmentCode::Moved3+1, CallSegmentCode::Moved+1
    .word CallSegmentCode::Moved2+1, CallSegmentCode::Moved3+1, WriteSlot::Moved+1, WriteSlot::Moved2+1
    .word WriteSlot::Moved3+1, WriteSlot::Moved4+1, WriteSlot::Moved5+1, CallSlot::Moved+1, CallSlot::Moved2+1
    .word CallSlot::Moved3+1, CallSlot::Moved4+1, SelectSlot::Moved+1, SelectSlot::Moved2+1, SelectSecondary::Moved+1
    .word GetSlotMask::Moved+1
    .word 0
