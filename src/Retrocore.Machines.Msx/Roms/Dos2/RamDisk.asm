; retrocore: style=strict

;; The driver of the RAM disk, which has the entries of a disk interface at <RamDiskTransferEntry> and after it.
;;
;; The disk's sectors are in segments of the memory mappers, 32 in each. The kernel has the table of the segments in its
;; data segment, at <RamDiskSegments>, and the RAM disk's boot sector before it, at <RamDiskSystem>. The other sectors
;; start with the FAT.

;; Tells whether the RAM disk was made anew since its boot sector was read, for <RamDiskCheckEntry>.
;; Out: B = 0 if that isn't known, $FF if it is a new disk
.proc RamDiskCheckChange
    LD HL,RamDiskSystem + BOOT_NAME - BOOT_SECTOR
    LD A,[DataSegment]
    CALL ReadSegment
    CP 'V'
    LD B,0
    RET Z
    DEC B
    RET
.endproc

;; Reads or writes sectors of the RAM disk, for <RamDiskTransferEntry>.
;; In: B = the number of sectors, DE = the first one, HL = the address, F = carry to write
;; Out: F = carry for an error, A = its code, B = 0 after a transfer
.proc RamDiskTransfer
    EI
    LD [RamDiskSector],DE
    LD [SlotAddress],HL
    LD A,B
    LD [RamDiskCount],A
    EX AF,AF'                           ; the direction is in F'
    LD HL,RamDiskSystem + BOOT_NAME - BOOT_SECTOR
    LD A,[DataSegment]
    CALL ReadSegment
    EI
    SUB 'V'                             ; is there a boot sector yet?
    CALL NZ,MakeRamDiskBoot
    RET C
    LD HL,[SecondarySlots]
    PUSH HL
    LD HL,[SecondarySlots+2]
    PUSH HL
    NextPart:
    LD DE,[RamDiskSector]
    CALL FindSector
    JR C,Finish
    LD E,A                              ; E is the number of sectors in this segment
    LD A,[RamDiskCount]
    SUB E
    JR NC,HaveSectors
    ADD A,E
    LD E,A
    XOR A
    HaveSectors:
    LD [RamDiskCount],A
    OR A
    PUSH AF
    PUSH HL
    LD HL,[RamDiskSector]
    LD D,0
    ADD HL,DE
    LD [RamDiskSector],HL
    POP HL
    LD D,E
    SLA D                               ; two pages of 256 bytes for a sector
    LD E,0
    PUSH DE
    CALL CopySectors
    POP DE
    LD HL,[SlotAddress]
    ADD HL,DE
    LD [SlotAddress],HL
    POP AF
    JR NZ,NextPart
    XOR A

    ; Put the secondary slots back as they were.
    Finish:
    EX AF,AF'
    DI
    POP HL
    LD [SecondarySlots+2],HL
    POP HL
    LD [SecondarySlots],HL
    LD HL,SecondarySlots
    XOR A
    ;; Goes through the primary slots. Each is in page 3 for a moment, for its register there.
    NextSlot:
    LD C,A
    IN A,[SlotSelect]
    LD B,A
    AND %00111111
    OR C
    LD E,[HL]                           ; the secondary slots to set
    PUSH HL
    DEC HL
    DEC HL
    DEC HL
    DEC HL
    BIT 7,[HL]
    POP HL
    INC HL
    CALL NZ,KernelBank::KernelBase::RestoreSecondary
    LD A,C
    ADD A,$40
    JR NZ,NextSlot
    EI
    EX AF,AF'
    LD B,0
    RET
.endproc

;; Copies sectors between a segment and <SlotAddress>.
;; In: B = the slot of the segment, C = the segment, HL = the address in it for page 0, DE = the number of bytes, F' =
;; carry to write
.proc CopySectors
    DI
    LD A,[RamSlot3]
    CP B
    JR Z,InPage0                        ; the first mapper's: the segment can be in page 0
    CALL GetPage1
    PUSH AF
    LD A,C
    CALL PutPage1
    SET 6,H                             ; the same in page 1
    CALL CopyFromSlot
    POP AF
    CALL PutPage1
    EI
    RET
    InPage0:
    CALL GetPage0
    PUSH AF
    LD A,C
    CALL PutPage0
    LD B,D
    LD C,E
    LD DE,[SlotAddress]
    EX AF,AF'
    JR NC,Copy
    EX DE,HL
    Copy:
    EX AF,AF'
    LDIR
    POP AF
    CALL PutPage0
    EI
    RET
.endproc

;; Finds a sector's place in memory.
;; In: DE = the sector
;; Out: B = the slot of its segment, C = the segment, HL = the address in it for page 0, A = the number of sectors from
;; there to the segment's end, or F = carry and A = 12 for a sector that isn't there
.proc FindSector
    LD A,D
    OR E
    JR NZ,InSegment
    LD A,[DataSegment]
    LD C,A
    LD A,[RamSlot3]
    LD B,A
    LD HL,RamDiskSystem - KERNEL_WINDOW
    LD A,1
    RET
    InSegment:
    CALL GetPage2
    PUSH AF
    LD A,[DataSegment]
    CALL PutPage2
    LD HL,[RamDiskSegments]
    LD H,0
    ADD HL,HL                           ; times 32
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    POP AF
    CALL PutPage2
    SBC HL,DE
    LD A,12
    RET C
    LD H,D
    LD L,E
    DEC HL
    ADD HL,HL                           ; 512 bytes each
    LD A,L
    PUSH AF
    ADD HL,HL
    ADD HL,HL
    LD E,H                              ; the segment's place in the table
    LD D,0
    LD HL,RamDiskSegments + 2
    ADD HL,DE
    ADD HL,DE
    CALL GetPage2
    PUSH AF
    LD A,[DataSegment]
    CALL PutPage2
    LD C,[HL]
    INC HL
    LD B,[HL]
    POP AF
    CALL PutPage2
    POP AF
    AND $3E
    LD H,A
    LD L,0
    LD A,$40
    SUB H
    RRCA
    OR A
    RET
.endproc

;; Makes the RAM disk's boot sector.
;; Out: F = carry and A = 12 if there is no RAM disk
.proc MakeRamDiskBoot
    CALL GetPage2
    PUSH AF
    LD A,[DataSegment]
    CALL PutPage2
    LD A,[RamDiskSegments]
    OR A
    JR NZ,Make
    POP AF
    CALL PutPage2
    LD A,12
    SCF
    RET
    Make:
    EXX
    LD HL,RamDiskSystem + $0B           ; 512 bytes in a sector
    LD [HL],0
    INC HL
    LD [HL],2
    INC HL
    LD [HL],1                           ; one sector in a cluster, or two above 128 segments
    CP $81
    JR C,PutReserved
    INC [HL]
    PutReserved:
    INC HL
    LD [HL],1                           ; one sector before the FAT
    INC HL
    LD [HL],0
    INC HL
    LD [HL],2                           ; two FATs
    INC HL
    LD C,A
    SRL A                               ; a sector of the directory for 4 segments, and 4 more, with 16 entries each
    SRL A
    ADD A,4
    LD E,A
    LD D,0
    PUSH DE
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD E,C                              ; the number of sectors: 32 in a segment, and this one
    LD D,0
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    INC HL
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],$FF                         ; the media descriptor
    INC HL
    EX DE,HL
    LD A,C
    DEC HL

    ; The FAT has 12 bits for a cluster: 3 bytes for 2, of which 1,024 clusters' worth is 3 sectors.
    POP BC
    OR A
    SBC HL,BC
    CP $81
    JR C,HaveClusters
    SRL H
    RR L
    HaveClusters:
    LD B,H
    LD C,L
    ADD HL,BC
    ADD HL,BC
    EX DE,HL
    DEC DE
    SRL D
    SRL D
    INC D
    LD [HL],D
    INC HL
    LD [HL],0
    INC HL
    LD HL,RamDiskName
    LD DE,RamDiskSystem + BOOT_NAME - BOOT_SECTOR
    LD BC,RamDiskMakeTable - RamDiskName ; the disk's number too
    LDIR
    EXX
    POP AF
    CALL PutPage2
    XOR A
    RET
.endproc

;; What the boot sector has at the place of <BOOT_NAME>.
RamDiskName:
    .byte "VOL_ID"

;; A byte that tells of deleted files, and the disk's number. The 0 is also the empty text of <RamDiskMenu>.
RamDiskId:
    .byte 0, 1, 2, 3, 4

;; Does nothing, for <RamDiskTableEntry>: the RAM disk needs no <DriveTable>.
;; Out: F = no carry
.proc RamDiskMakeTable
    OR A
    RET
.endproc

;; Gives no choice for formatting, for <RamDiskMenuEntry>.
;; Out: HL = an empty text
.proc RamDiskMenu
    LD HL,RamDiskId
    RET
.endproc

;; Formats no RAM disk, for <RamDiskFormatEntry>: the statement and the command `RAMDISK` make one.
;; Out: F = carry, A = 12
.proc RamDiskFormat
    LD A,12
    SCF
    RET
.endproc

    .res $7405 - $6F0B, $00
