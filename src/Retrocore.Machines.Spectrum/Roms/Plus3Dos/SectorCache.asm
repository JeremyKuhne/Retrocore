; retrocore: style=strict

;; The cache: buffers with sectors of the disks. Those with a sector are in a list from <UsedBuffers> on, the last one
;; that was used first, and the others from <FreeBuffers> on. DE is a <CacheBuffer> here, and HL the place that has its
;; address.

;; Gives the cache's buffers in the pages.
;; Out: D = the first one's number, E = how many
.proc GetCacheSize
    LD DE,[CacheSize]
    RET
.endproc

;; Writes what is in the cache, and makes it anew.
;; In: D = the first buffer's number, E = how many
;; Out: carry = set if it worked; or else A = the error
.proc ChangeCache
    CALL WriteCache
    RET NC
.endproc

;; Makes the cache: the buffer in page 7, and up to 15 others.
;; In: D = the first other buffer's number, E = how many
;; Out: carry = set
.proc InitializeCache
    LD HL,DosRomStart
    LD [UsedBuffers],HL
    LD [FreeBuffers],HL
    LD H,D
    LD [CacheSize],HL                   ; none yet
    LD IX,CacheBuffers
    LD B,CACHE_BUFFERS
    LD A,7
    LD HL,FirstCacheSector
    JR AddBuffer
    NextBuffer:
    LD A,E
    OR A
    SCF
    RET Z
    LD HL,CacheSize
    INC [HL]                            ; how many
    LD A,D
    INC D
    DEC E
    CALL GetBufferAddress
    AddBuffer:
    LD [IX+CacheBuffer::ADDRESS],L
    LD [IX+CacheBuffer::ADDRESS+1],H

    ; It is the first one of the free list.
    LD [IX+CacheBuffer::PAGE],A
    LD HL,[FreeBuffers]
    LD [IX+CacheBuffer::NEXT],L
    LD [IX+CacheBuffer::NEXT+1],H
    LD [FreeBuffers],IX
    EX DE,HL
    LD DE,CACHE_BUFFER_SIZE
    ADD IX,DE
    EX DE,HL
    DJNZ NextBuffer
    SCF
    RET
.endproc

;; Looks for a sector in the cache.
;; In: BC = the sector's number, IX = the <DriveBlock>
;; Out: carry = set if it is there, with DE = the buffer, HL = the place with its address; or else A =
;; <DosError::UNCACHED>
;; Keeps: BC, IX
.proc FindSector
    LD DE,UsedBuffers
    NextBuffer:
    EX DE,HL
    CALL GetNextBuffer
    CCF
    LD A,DosError::UNCACHED
    RET Z
    PUSH HL
    LD HL,CacheBuffer::DRIVE
    ADD HL,DE
    LD A,[HL]
    CP [IX+DriveBlock::LETTER]
    JR NZ,Compared
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR A
    SBC HL,BC
    Compared:
    POP HL
    JR NZ,NextBuffer
    SCF
    RET
.endproc

;; Gives a buffer for a sector: a free one, or the one that wasn't used for the longest time.
;; In: BC = the sector's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with DE = the buffer, HL = the place with its address; or else A = the error
;; Keeps: BC, IX
;; Errors: <DosError::UNCACHED>, or a disk's error
.proc GetBuffer
    CALL GetFirstFree
    JR NZ,HaveBuffer
    LD DE,UsedBuffers
    NextBuffer:
    EX DE,HL
    CALL GetNextBuffer
    CCF
    LD A,DosError::UNCACHED
    RET Z
    CALL IsLastBuffer
    JR NZ,NextBuffer

    ; The last one of the used list.
    CALL ReturnBufferRecords
    CALL WriteBuffer
    RET NC
    CALL MakeFree
    HaveBuffer:
    PUSH HL
    LD HL,CacheBuffer::CHANGED
    ADD HL,DE
    XOR A
    LD [HL],A                           ; it hasn't changed, and no file has
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD A,[IX+DriveBlock::LETTER]
    LD [HL],A
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    POP HL
    SCF
    RET
.endproc

;; Takes the records in a buffer back from the files, with <ReturnRecord>.
;; In: DE = the buffer
;; Keeps: BC, DE, HL, IX
.proc ReturnBufferRecords
    PUSH IX
    PUSH HL
    PUSH DE
    PUSH BC
    LD HL,CacheBuffer::DRIVE
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD D,A
    CALL ReturnRecord
    POP BC
    POP DE
    POP HL
    POP IX
    RET
.endproc

;; Gives a sector, and reads it if it isn't in the cache.
;; In: DE = the sector's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
.proc ReadCachedSector
    BIT IN_MEMORY,[IX+DriveBlock::STATE]
    JP NZ,GetDriveMSector               ; drive M needs no cache
    PUSH DE
    PUSH BC
    LD B,D
    LD C,E
    CALL FindSector
    JR C,HaveBuffer
    CALL GetBuffer
    CALL C,ReadBufferSector
    HaveBuffer:
    JR MakeCachedSector::UseIt
.endproc

;; Gives a buffer for a sector that is to be written, without reading it.
;; In: DE = the sector's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
.proc MakeCachedSector
    BIT IN_MEMORY,[IX+DriveBlock::STATE]
    JP NZ,GetDriveMSector
    PUSH DE
    PUSH BC
    LD B,D
    LD C,E
    CALL FindSector
    CALL NC,GetBuffer
    UseIt:
    PUSH AF
    CALL C,MakeUsed                     ; it is the first one of the list now
    POP AF
    JR NoteSectorChanged::GiveAddress
.endproc

;; Notes that a sector in the cache isn't on the disk as it is there.
;; In: DE = the sector's number, BC = the <FileBlock> that changed it, or <DIRECTORY_OWNER>, IX = the <DriveBlock>
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
.proc NoteSectorChanged
    BIT IN_MEMORY,[IX+DriveBlock::STATE]
    JP NZ,GetDriveMSector
    PUSH DE
    PUSH BC
    PUSH BC
    LD B,D
    LD C,E
    CALL FindSector
    POP BC
    JR NC,GiveAddress
    PUSH HL
    LD HL,CacheBuffer::CHANGED
    ADD HL,DE
    SET 0,[HL]
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    POP HL
    SCF
    GiveAddress:
    JR NC,Done
    LD HL,CacheBuffer::ADDRESS
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    EX DE,HL
    SCF
    Done:
    POP BC
    POP DE
    RET
.endproc

;; Takes the directory's sectors out of the cache if the disk wasn't used for two seconds, as it can be another one
;; then.
;; In: IX = the <DriveBlock>
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
.proc DropOldDirectory
    CALL IsSameDisk
    RET C
    PUSH HL
    PUSH DE
    PUSH BC
    LD E,[IX+DriveBlock::LAST_ENTRY]
    LD D,[IX+DriveBlock::LAST_ENTRY+1]
    INC DE
    LD A,2                              ; four entries are a record
    CALL ShiftRight
    CALL GetRecordSector
    DEC DE                              ; the directory's last sector, and those before it
    JR DropUnchanged::DropUpTo
.endproc

;; Takes a drive's sectors out of the cache, but not those that aren't on the disk yet.
;; In: IX = the <DriveBlock>
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
.proc DropUnchanged
    PUSH HL
    PUSH DE
    PUSH BC
    LD DE,$FFFF
    DropUpTo:
    LD B,D
    LD C,E
    LD DE,UsedBuffers
    NextBuffer:
    EX DE,HL
    SamePlace:
    CALL GetNextBuffer
    JR Z,DropFile::Done
    PUSH HL
    LD HL,CacheBuffer::DRIVE
    ADD HL,DE
    LD A,[HL]
    CP [IX+DriveBlock::LETTER]
    JR NZ,Skip
    INC HL
    LD A,C
    SUB [HL]
    INC HL
    LD A,B
    SBC A,[HL]
    JR C,Skip
    CALL ReturnBufferRecords
    DEC HL                              ; back to <CacheBuffer::CHANGED>
    DEC HL
    DEC HL
    DEC HL
    DEC HL
    BIT 0,[HL]
    JR NZ,Skip
    POP HL
    PUSH HL
    CALL MakeFree                       ; the place has the next one's address now
    POP HL
    JR SamePlace
    Skip:
    POP HL
    JR NextBuffer
.endproc

;; Takes all of a drive's sectors out of the cache.
;; In: IX = the <DriveBlock>
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
.proc DropDrive
    PUSH HL
    PUSH DE
    PUSH BC
    LD DE,UsedBuffers
    NextBuffer:
    EX DE,HL
    SamePlace:
    CALL GetNextBuffer
    JR Z,DropFile::Done
    PUSH HL
    LD HL,CacheBuffer::DRIVE
    ADD HL,DE
    LD A,[HL]
    POP HL
    CP [IX+DriveBlock::LETTER]
    JR NZ,NextBuffer
    PUSH HL
    CALL MakeFree
    POP HL
    JR SamePlace
.endproc

;; Takes the sectors that a file has changed out of the cache.
;; In: BC = the <FileBlock>
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
.proc DropFile
    PUSH HL
    PUSH DE
    PUSH BC
    LD DE,UsedBuffers
    NextBuffer:
    EX DE,HL
    SamePlace:
    CALL GetNextBuffer
    JR Z,Done
    PUSH HL
    LD HL,CacheBuffer::OWNER
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR A
    SBC HL,BC
    POP HL
    JR NZ,NextBuffer
    PUSH HL
    CALL MakeFree
    POP HL
    JR SamePlace
    Done:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Writes a buffer's sector if it has changed, and all others of its drive that have.
;; In: DE = the buffer
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
.proc WriteBuffer
    PUSH IX
    PUSH HL
    LD HL,CacheBuffer::CHANGED
    ADD HL,DE
    BIT 0,[HL]
    SCF
    JR Z,Done
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    CALL FindDriveBlock
    CALL WriteDriveSectors
    Done:
    POP HL
    POP IX
    RET
.endproc

;; Writes all sectors that have changed.
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
.proc WriteCache
    PUSH HL
    PUSH DE
    LD DE,UsedBuffers
    NextBuffer:
    EX DE,HL
    CALL GetNextBuffer
    JR Z,Done
    CALL WriteBuffer
    JR C,NextBuffer
    Done:
    POP DE
    POP HL
    RET
.endproc

;; Writes a drive's sectors that have changed, in the order of their numbers.
;; In: IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
.proc WriteDriveSectors
    PUSH HL
    PUSH DE
    PUSH BC
    NextSector:
    LD DE,UsedBuffers
    LD BC,$FFFF
    CALL FindChanged
    JR Z,Done

    ; Look for the lowest one. The last one that is found is it.
    LookOn:
    PUSH DE
    CALL FindChanged
    JR Z,HaveLowest
    POP AF
    JR LookOn
    HaveLowest:
    POP DE
    CALL WriteBufferSector
    JR C,NextSector
    Done:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Looks for a sector of a drive that has changed, and whose number isn't higher than BC.
;; In: DE = the buffer before, or <UsedBuffers>, BC = the number, IX = the <DriveBlock>
;; Out: zero = clear if there is one, with DE = the buffer, BC = the sector's number; carry = set
.proc FindChanged
    EX DE,HL
    CALL GetNextBuffer
    RET Z
    LD HL,CacheBuffer::CHANGED
    ADD HL,DE
    BIT 0,[HL]
    JR Z,FindChanged
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    CP [IX+DriveBlock::LETTER]
    JR NZ,FindChanged
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR A
    SBC HL,BC
    ADD HL,BC
    JR Z,Found
    JR NC,FindChanged
    Found:
    LD B,H
    LD C,L
    SCF
    SBC A,A                             ; $FF: zero = clear
    RET
.endproc

;; Writes a buffer's sector.
;; In: DE = the buffer, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: DE
.proc WriteBufferSector
    PUSH DE
    CALL GetBufferSector
    CALL WriteWithRetry
    POP DE
    RET NC
    LD HL,CacheBuffer::CHANGED
    ADD HL,DE
    RES 0,[HL]
    INC HL
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    SCF
    RET
.endproc

;; Reads a buffer's sector.
;; In: DE = the buffer, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
.proc ReadBufferSector
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetBufferSector
    CALL ReadWithRetry
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Gives what the disk's routines take for a buffer.
;; In: DE = the buffer, IX = the <DriveBlock>
;; Out: B = the page, HL = the address, D = the track, E = the sector
.proc GetBufferSector
    LD HL,CacheBuffer::PAGE
    ADD HL,DE
    LD B,[HL]
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    PUSH DE                             ; the address, for HL
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    CALL GetTrackSector
    POP HL
    RET
.endproc

;; Gives the first free buffer.
;; Out: DE = the buffer, zero = set if there is none, HL = <FreeBuffers>, carry = set
.proc GetFirstFree
    LD HL,FreeBuffers
.endproc

;; Gives the buffer whose address is in a place. HL stays as it is.
;; In: HL = the place
;; Out: DE = the buffer, zero = set if there is none, carry = set
;; Keeps: BC, IX
.proc GetNextBuffer
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    LD A,D
    OR E
    SCF
    RET
.endproc

;; Tests whether a buffer is its list's last one. DE stays as it is.
;; In: DE = the buffer
;; Out: zero = set if it is
;; Keeps: BC, HL, IX
.proc IsLastBuffer
    EX DE,HL
    LD A,[HL]
    INC HL
    OR [HL]
    DEC HL
    EX DE,HL
    RET
.endproc

;; Moves a buffer to the start of the free list. DE stays as it is.
;; In: DE = the buffer, HL = the place with its address
;; Out: HL = <FreeBuffers>
;; Keeps: BC, IX
.proc MakeFree
    CALL TakeOut
    LD HL,FreeBuffers
    JR MakeUsed::PutFirst
.endproc

;; Moves a buffer to the start of the used list. DE stays as it is.
;; In: DE = the buffer, HL = the place with its address
;; Out: HL = <UsedBuffers>
;; Keeps: BC, IX
.proc MakeUsed
    CALL TakeOut
    LD HL,UsedBuffers
    PutFirst:
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    LD A,[HL]
    LD [DE],A
    DEC DE
    LD [HL],D
    DEC HL
    LD [HL],E
    RET
.endproc

;; Takes a buffer out of its list. DE stays as it is.
;; In: DE = the buffer, HL = the place with its address
;; Keeps: BC, IX
.proc TakeOut
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    LD A,[DE]
    LD [HL],A
    DEC DE
    RET
    .res 5                              ; not used
.endproc
