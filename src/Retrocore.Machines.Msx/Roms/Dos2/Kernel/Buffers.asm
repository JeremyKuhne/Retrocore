; retrocore: style=strict

;; The sector buffers. They are a list, in which the one at the start is used for the next sector that isn't there yet,
;; and the ones used go to the end.

;; Gets a sector of the FAT into a buffer, with all its copies.
;;
;; While deleted files can be brought back, the last FAT has the clusters as they were, and isn't counted.
;; In: DE = the sector in the first FAT, IX = the address of the <DriveUnit>
;; Out: A = 0, HL = the address of the <Buffer>
;; Keeps: DE, IX
.proc GetFatSector
    LD B,1 << SECTOR_READ_BIT
    LD A,[IX+DriveUnit::FAT_COUNT]
    BIT UNDELETE_BIT,[IX+DriveUnit::UNDELETE]
    JR Z,GetSectorCopies
    DEC A
    JR NZ,GetSectorCopies
.endproc

;; Gets a sector into a buffer.
;; In: DE = the sector, B = <SECTOR_READ_BIT> and <BUFFER_DATA_BIT>, IX = the address of the <DriveUnit>
;; Out: A = 0, HL = the address of the <Buffer>
;; Keeps: DE, IX
.proc GetSector
    LD A,1
.endproc

;; Gets a sector into a buffer. The rest is as for <GetSector>. It returns what <GetSector> does.
;; In: A = the number of its copies
.proc GetSectorCopies
    LD [SectorCopies],A
    LD C,[IX+DriveUnit::LETTER]
    LD HL,[CurrentBuffer]               ; the buffer used last is tried first
    LD A,H
    SUB 1                               ; none, if this sets carry
    CALL NC,IsBufferOf
    RET Z
    LD HL,[Buffers]
    PUSH HL
    Look:
    CALL IsBufferOf
    JP Z,Found
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    JR NZ,Look

    ; It isn't there. The first buffer is taken, or the second if bit 7 of the first one's drive is set.
    POP HL
    INC HL
    INC HL
    BIT 7,[HL]
    DEC HL
    LD A,[HL]
    DEC HL
    JR Z,Take
    LD L,[HL]
    LD H,A
    Take:
    CALL WriteDiskBuffer
    PUSH HL
    INC HL
    INC HL
    LD [HL],C
    INC HL
    LD A,B
    AND 1 << BUFFER_DATA_BIT
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD A,[IY+SectorCopies-KernelState]
    LD [HL],A
    INC HL
    LD C,[IX+DriveUnit::FAT_SECTORS]
    LD [HL],C
    INC HL
    PUSH DE
    INC HL
    INC HL
    INC HL
    PUSH HL
    LD E,L
    LD D,H
    INC DE
    LD [HL],0
    PUSH BC
    LD BC,SECTOR_SIZE - 1
    LDIR
    POP BC
    EX [SP],IX
    POP HL
    LD [IX+Buffer::UNIT-Buffer::DATA],L
    LD [IX+Buffer::UNIT+1-Buffer::DATA],H
    POP DE
    BIT SECTOR_READ_BIT,B
    JR Z,Read1
    Read:
    PUSH BC
    PUSH DE
    LD B,[IY+SectorCopies-KernelState]
    JR ReadCopy
    NextCopy:
    LD A,E
    ADD A,C
    LD E,A
    JR NC,ReadCopy
    INC D
    ReadCopy:
    PUSH DE
    PUSH BC
    LD B,1
    LD A,[DataSegment]
    LD C,A
    LD A,DRIVER_READ
    CALL CallDriverSafely
    POP BC
    POP DE
    JR Z,HaveIt
    CP DOSERR_NOUPB
    JR Z,Failed
    DJNZ NextCopy
    Failed:
    POP DE
    POP BC
    OR A
    BIT BUFFER_DATA_BIT,B
    JR NZ,Report
    SCF
    Report:
    CALL AskAboutError
    JR Z,Read                           ; try again
    .byte $CA                          ; `jp z`, which skips the next two instructions
    HaveIt:
    POP DE
    POP BC
    Read1:
    EX [SP],HL
    POP IX
    .byte $FE                          ; `cp`, which skips the next instruction
    Found:
    POP BC
    SET BUFFERS_MOVED_BIT,[IY+SectorFlags-KernelState]
    LD [CurrentBuffer],HL
    CALL MakeLast
    XOR A
    RET
.endproc

;; Tells whether a buffer has a sector.
;; In: HL = the address of the <Buffer>, C = the drive's letter, DE = the sector
;; Out: zero = set if it has, with A = 0
;; Keeps: BC, DE, HL
.proc IsBufferOf
    PUSH HL
    INC HL
    INC HL
    LD A,[HL]
    SUB C
    JR NZ,Finish
    INC HL
    INC HL
    LD A,[HL]
    SUB E
    JR NZ,Finish
    INC HL
    LD A,[HL]
    SUB D
    Finish:
    POP HL
    RET
.endproc

;; Marks the buffer used last as changed.
;; Out: HL = the address of its <Buffer::FLAGS>
;; Keeps: AF, BC, DE
.proc MarkChanged
    LD HL,[CurrentBuffer]
    INC HL
    INC HL
    INC HL
    SET BUFFER_CHANGED_BIT,[HL]
    RET
.endproc

;; Writes the changed buffers of a drive.
;; In: A = the drive, 0 for the current one
;; Keeps: BC, DE, HL
.proc FlushDriveNumber
    PUSH BC
    PUSH HL
    CALL GetDrive
    POP HL
    POP BC
    .byte $FE                          ; `cp`, which skips a byte of the next instruction
.endproc

;; Writes the changed buffers of a <DriveUnit>.
;; In: HL = its address
;; Keeps: BC, DE, HL
.proc FlushUnit
    .byte $F6                          ; `or $37`, which clears carry
.endproc

;; Writes the changed buffers of a drive.
;; In: A = its letter from 1, $FF for all drives
;; Keeps: BC, DE, HL
.proc FlushDrive
    SCF
    CALL MarkBuffers
    PUSH HL
    Next:
    CALL NextMarked
    JR Z,RestoreHl
    CALL WriteDiskBuffer
    JR Next
.endproc

;; Empties the buffers of a <DriveUnit>.
;; In: HL = its address
;; Keeps: BC, DE, HL
.proc ForgetUnit
    .byte $F6                          ; `or $37`, which clears carry
.endproc

;; Empties the buffers of a drive.
;; In: A = its letter from 1, $FF for all drives
;; Keeps: BC, DE, HL
.proc ForgetDrive
    SCF
    CALL MarkBuffers
    PUSH HL
    Next:
    CALL NextMarked
    JR Z,RestoreHl
    CALL MakeFirst
    INC HL
    INC HL
    LD [HL],0                           ; no drive
    JR Next
.endproc

;; Marks the buffers of a drive for <NextMarked>.
;; In: carry = set with A = the drive's letter from 1, or $FF for all drives, or carry = clear with HL = the address of
;; the <DriveUnit>
;; Keeps: BC, DE, HL
.proc MarkBuffers
    JR C,MarkDriveBuffers
.endproc

;; Marks the buffers of a <DriveUnit> for <NextMarked>.
;; In: HL = its address
;; Keeps: BC, DE, HL
.proc MarkUnitBuffers
    PUSH HL
    PUSH BC
    LD BC,DriveUnit::LETTER
    ADD HL,BC
    LD A,[HL]
    POP BC
    POP HL
.endproc

;; Marks the buffers of a drive for <NextMarked>.
;; In: A = the drive's letter from 1, or $FF for all drives
;; Keeps: BC, DE, HL
.proc MarkDriveBuffers
    PUSH HL
    PUSH DE
    PUSH BC
    LD B,A
    LD HL,[Buffers]
    Next:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    RES BUFFER_MARKED_BIT,[HL]
    OR A
    JR Z,Skip
    CP B
    JR Z,Mark
    RLCA
    JR C,Skip
    LD A,B
    INC A
    JR NZ,Skip
    Mark:
    SET BUFFER_MARKED_BIT,[HL]
    Skip:
    LD A,D
    OR E
    EX DE,HL
    JR NZ,Next
    POP BC
    POP DE
.endproc

;; Ends the routines that use <NextMarked>, which have HL on the stack.
.proc RestoreHl
    POP HL
    RET
.endproc

;; Finds a marked buffer, and takes the mark away.
;; Out: HL = the address of the <Buffer>, zero = set if there is none
;; Keeps: BC, DE
.proc NextMarked
    LD HL,[Buffers]
    Next:
    PUSH HL
    INC HL
    INC HL
    INC HL
    BIT BUFFER_MARKED_BIT,[HL]
    RES BUFFER_MARKED_BIT,[HL]
    POP HL
    RET NZ
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    JR NZ,Next
    RET
.endproc

;; Writes a buffer if it was changed, and makes it the next to be used.
;; In: HL = the address of the <Buffer>
;; Keeps: BC, DE, HL
.proc WriteAndMakeFirst
    CALL WriteDiskBuffer
.endproc

;; Puts a buffer at the start of the list, so that it is the next to be used. HL stays the same.
;; In: HL = the address of the <Buffer>
;; Keeps: BC, DE
.proc MakeFirst
    PUSH DE
    LD DE,[Buffers]
    OR A
    SBC HL,DE
    ADD HL,DE
    JR Z,RestoreDe
    PUSH BC
    PUSH HL
    LD [Buffers],HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    LD [HL],D
    DEC HL
    LD [HL],E
    EX DE,HL
    LD B,D                              ; find what points to it, to point past it
    LD C,E
    CALL FindLink
    POP BC
    JR SetLink
.endproc

;; Puts a buffer at the end of the list, so that it stays longest. HL stays the same.
;; In: HL = the address of the <Buffer>
;; Keeps: BC, DE
.proc MakeLast
    LD A,[HL]
    INC HL
    OR [HL]
    DEC HL
    RET Z
    PUSH DE
    PUSH BC
    PUSH HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    XOR A
    LD [HL],A
    DEC HL
    LD [HL],A
    LD B,H
    LD C,L
    LD HL,Buffers
    CALL FindLink
    EX DE,HL
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    DEC HL
    CALL FindLink
.endproc

;; Ends <MakeFirst> and <MakeLast>, which have HL, BC and DE on the stack: stores a link.
;; In: DE = its address, BC = what it points to
.proc SetLink
    EX DE,HL
    LD [HL],C
    INC HL
    LD [HL],B
    POP HL
    POP BC
.endproc

;; Ends <MakeFirst>, which has DE on the stack, if the buffer is there already.
.proc RestoreDe
    POP DE
    RET
.endproc

;; Finds what points to a buffer.
;; In: HL = the address of the list's first link, BC = the address of the <Buffer>
;; Out: DE = the address of the link to it, or of the last link, HL = what that link has
;; Keeps: BC
.proc FindLink
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    EX DE,HL
    LD A,H
    OR L
    RET Z
    SBC HL,BC
    ADD HL,BC
    JR NZ,FindLink
    OR A
    RET
.endproc

;; Writes a buffer to the disk, if it was changed.
;; In: HL = the address of the <Buffer>
;; Keeps: BC, DE, HL, IX
.proc WriteDiskBuffer
    SET BUFFERS_MOVED_BIT,[IY+SectorFlags-KernelState]
    PUSH HL
    INC HL
    INC HL
    LD A,[HL]
    OR A
    JR Z,Finish
    INC HL
    BIT BUFFER_CHANGED_BIT,[HL]
    JR Z,Finish
    RES BUFFER_CHANGED_BIT,[HL]
    PUSH DE
    PUSH BC
    PUSH IX
    Again:
    PUSH HL
    BIT BUFFER_LAST_FAT_BIT,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD B,[HL]
    INC HL
    JR Z,HaveSector

    ; The copy after the ones that are counted.
    LD A,E
    Add:
    ADD A,[HL]
    JR NC,NextAdd
    INC D
    NextAdd:
    DJNZ Add
    LD E,A
    LD B,1
    HaveSector:
    PUSH DE
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    PUSH DE
    POP IX
    LD C,1                              ; one more than the copies written
    POP DE
    PUSH DE
    NextCopy:
    PUSH DE
    PUSH BC
    LD B,1
    LD A,[DataSegment]
    LD C,A
    LD A,DRIVER_WRITE
    CALL CallDriverSafely
    POP BC
    POP DE
    JR NZ,Check
    INC C
    Check:
    CP DOSERR_NOUPB
    JR NZ,Advance
    LD BC,1 << 8 | 1                    ; no further copy, and no success
    Advance:
    PUSH AF
    LD A,E
    ADD A,[IX+Buffer::DISTANCE-Buffer::DATA]
    LD E,A
    JR NC,HaveNext
    INC D
    HaveNext:
    POP AF
    DJNZ NextCopy
    POP DE
    DEC C                               ; one good copy is enough
    JR NZ,Written
    BIT BUFFER_DATA_BIT,[IX+Buffer::FLAGS-Buffer::DATA]
    JR NZ,Report
    SCF
    Report:
    CALL AskAboutError
    Written:
    POP HL
    JR Z,Again                          ; try again
    POP IX
    POP BC
    POP DE
    Finish:
    POP HL
    RET
.endproc
