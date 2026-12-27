; retrocore: style=strict

;; The first bank's start: its calls of the second bank, texts, and the first of the entries of MSX-DOS1.
;;
;; Some programs of the time before MSX-DOS2 call the functions of MSX-DOS1 at their places in the ROM. So this bank has
;; a call of the function at each of these places, up to <OldSetVerify>, and a `RET` in most bytes between them where
;; there is nothing else.

;; Calls <SecondBank::FindMappers>.
.proc FindMappers
    CALL CallSecondBank
.endproc

;; Calls <SecondBank::SetUpMemory>.
.proc SetUpMemory
    CALL CallSecondBank
.endproc

;; Calls <SecondBank::CopyMessage>.
.proc CopyMessage
    CALL CallSecondBank
.endproc

;; Calls <SecondBank::CopyErrorText>. The kernel does it by <ErrorTextRoutine>.
.proc CopyErrorText
    CALL CallSecondBank
.endproc

;; Calls <SecondBank::ExtendedBios>.
.proc CallExtendedBios
    CALL CallSecondBank
.endproc

;; Goes to the second bank's entry at the address of the `CALL` that came here.
;; The results are the entry's.
.proc CallSecondBank
    POP IX
    PUSH BC
    LD BC,-3 & $FFFF
    EX AF,AF'
    LD A,1                              ; the second bank
    ADD IX,BC
    POP BC
    JP CallBank                         ; back to the caller of the entry
.endproc

;; What the MSX-DOS2 command `VER` shows of the ROM.
KernelTitle:
    .asciiz "MSX-DOS kernel version 2.30"

;; Disk BASIC's title.
BasicTitle:
    .asciiz "Disk BASIC version 2.01"

;; The owner of the ROM's rights.
Copyright:
    .asciiz "Copyright (C) 1990 ASCII Corporation"

;; Tells whether a key is waiting.
.proc KeyWaitingFunction
    LD HL,KernelBank::KernelBase::KeyWaiting
    JR CharacterOutFunction::Call
.endproc

;; Reads a character.
.proc CharacterInFunction
    LD HL,KernelBank::KernelBase::CharacterIn
    JR CharacterOutFunction::Call
.endproc

;; Writes the character in A.
.proc CharacterOutFunction
    LD C,A
    LD HL,KernelBank::KernelBase::CharacterOut
    Call:
    JP CallInKernel
.endproc

    .res $41EF - *, $C9

;; MSX-DOS1's place for the function <DOS_CPMVER>.
.proc OldGetVersion
    LD C,DOS_CPMVER
    JP CallFromOldEntry
.endproc

    .res $436C - *, $C9

;; MSX-DOS1's place for the function <DOS_FDEL>.
.proc OldDeleteFile
    LD C,DOS_FDEL
    JP CallFromOldEntry
.endproc

    .res $4392 - *, $C9

;; MSX-DOS1's place for the function <DOS_FREN>.
.proc OldRenameFile
    LD C,DOS_FREN
    JP CallFromOldEntry
.endproc

    .res $4462 - *, $C9

;; MSX-DOS1's place for the function <DOS_FOPEN>.
.proc OldOpenFile
    LD C,DOS_FOPEN
    JP CallFromOldEntry
.endproc

    .res $456F - *, $C9

;; MSX-DOS1's place for the function <DOS_FCLOSE>.
.proc OldCloseFile
    LD C,DOS_FCLOSE
    JP CallFromOldEntry
.endproc

    .res $461D - *, $C9

;; MSX-DOS1's place for the function <DOS_FMAKE>.
.proc OldMakeFile
    LD C,DOS_FMAKE
    JP CallFromOldEntry
.endproc

    .res $46BA - *, $C9

;; MSX-DOS1's place for the function <DOS_RDABS>.
.proc OldReadSectors
    LD C,DOS_RDABS
    JP CallFromOldEntry
.endproc

    .res $4720 - *, $C9

;; MSX-DOS1's place for the function <DOS_WRABS>.
.proc OldWriteSectors
    LD C,DOS_WRABS
    JP CallFromOldEntry
.endproc

    .res $4775 - *, $C9

;; MSX-DOS1's place for the function <DOS_RDSEQ>.
.proc OldReadSequential
    LD C,DOS_RDSEQ
    JP CallFromOldEntry
.endproc

    .res $477D - *, $C9

;; MSX-DOS1's place for the function <DOS_WRSEQ>.
.proc OldWriteSequential
    LD C,DOS_WRSEQ
    JP CallFromOldEntry
.endproc

    .res $4788 - *, $C9

;; MSX-DOS1's place for the function <DOS_RDRND>.
.proc OldReadRandom
    LD C,DOS_RDRND
    JP CallFromOldEntry
.endproc

    .res $4793 - *, $C9

;; MSX-DOS1's place for the function <DOS_WRRND>.
.proc OldWriteRandom
    LD C,DOS_WRRND
    JP CallFromOldEntry
.endproc

    .res $47B2 - *, $C9

;; MSX-DOS1's place for the function <DOS_RDBLK>.
.proc OldReadBlock
    LD C,DOS_RDBLK
    JP CallFromOldEntry
.endproc

    .res $47BE - *, $C9

;; MSX-DOS1's place for the function <DOS_WRBLK>.
.proc OldWriteBlock
    LD C,DOS_WRBLK
    JP CallFromOldEntry
.endproc

    .res $47D1 - *, $C9

;; MSX-DOS1's place for the function <DOS_WRZER>.
.proc OldWriteWithZeros
    LD C,DOS_WRZER
    JP CallFromOldEntry
.endproc
