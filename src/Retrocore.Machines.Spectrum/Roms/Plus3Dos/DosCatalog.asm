; retrocore: style=strict

;; The catalog: a disk's files in the order of their names.

;; Reads some of a disk's files, in the order of their names. An entry has 13 bytes: the name, the type, and the size in
;; K.
;; In: B = how many entries there is room for, with the first, C = 1 for files with the attribute `S` too, or 0, DE =
;; the place, whose first entry is the one to start after, HL = the name, which can have `?` and `*`
;; Out: carry = set if it worked, with B = the entries, with the first one; or else A = the error
.proc ReadCatalog
    LD [CatalogAddress],DE
    LD [CatalogFilter],BC
    LD A,1
    LD [CatalogCount],A
    LD BC,NameBlock
    CALL ReadFileNames
    CALL C,LogInFile
    CALL C,WriteOpenFiles
    LD HL,AddFileToCatalog
    CALL C,ScanDirectory
    LD BC,[CatalogSize]                 ; B = <CatalogCount>
    RET
.endproc

;; Adds an entry to the catalog, for <ScanDirectory>.
;; In: BC = the name's <FileBlock>, HL = the entry, IX = the <DriveBlock>
;; Out: carry = set, zero = clear, to go on
;; Keeps: BC
.proc AddFileToCatalog
    PUSH BC
    CALL AddEntry
    POP BC
    SCF
    SBC A,A
    RET
.endproc

;; Adds an entry to the catalog if it has the name, or its size to the file's if that is there.
;; In: BC = the name's <FileBlock>, HL = the entry, IX = the <DriveBlock>
.proc AddEntry
    CALL IsSameFile
    RET NZ
    LD A,[CatalogFilter]
    RRA
    JR C,Counts
    PUSH HL
    LD BC,FileBlock::TYPE+1             ; the attribute `S`
    ADD HL,BC
    BIT 7,[HL]
    POP HL
    RET NZ
    Counts:
    LD DE,[CatalogAddress]
    CALL CompareEntries
    RET NC                              ; it isn't after the first one
    LD BC,[CatalogSize]                 ; C = the room, B = how many

    ; Look for its place.
    NextEntry:
    PUSH HL
    LD HL,CATALOG_ENTRY_SIZE
    ADD HL,DE
    EX DE,HL
    POP HL
    DEC C
    DJNZ Compare
    RET Z                               ; no room
    JR Insert
    Compare:
    CALL CompareEntries
    JR C,NextEntry
    JR Z,AddSize

    ; The entries after it go up by one, and the last one goes out if there is no room.
    PUSH HL
    PUSH DE
    LD HL,[CatalogSize]
    LD H,0
    DEC HL                              ; the last one's place is times 13
    LD B,H
    LD C,L
    ADD HL,HL
    ADD HL,BC
    ADD HL,HL
    ADD HL,HL
    ADD HL,BC
    LD BC,[CatalogAddress]
    ADD HL,BC
    LD A,L
    SUB E
    LD C,A
    LD A,H
    SBC A,D
    LD B,A
    DEC HL
    LD DE,CATALOG_ENTRY_SIZE
    EX DE,HL
    ADD HL,DE
    EX DE,HL
    LD A,B
    OR C
    JR Z,Moved
    LDDR
    Moved:
    POP DE
    POP HL
    Insert:
    PUSH HL
    PUSH DE
    INC HL
    LD BC,NAME_SIZE
    LDIR
    XOR A
    LD [DE],A
    INC DE
    LD [DE],A
    LD HL,[CatalogSize]
    LD A,H
    CP L
    ADC A,0                             ; one more, up to <CatalogSize>
    LD [CatalogCount],A
    POP DE
    POP HL
    AddSize:
    CALL GetEntrySize                   ; HL = the size in K
    EX DE,HL
    LD BC,NAME_SIZE
    ADD HL,BC
    LD A,[HL]
    ADD A,E
    LD [HL],A
    INC HL
    LD A,[HL]
    ADC A,D
    LD [HL],A
    RET
.endproc

;; Compares two names, without their attributes.
;; In: DE = an entry of the catalog, HL = an entry of the directory
;; Out: carry = set if the catalog's is lower, zero = set if they are the same
;; Keeps: BC, DE, HL, IX
.proc CompareEntries
    PUSH HL
    PUSH DE
    PUSH BC
    LD B,NAME_SIZE
    INC HL
    NextLetter:
    LD A,[HL]
    ADD A,A
    LD C,A
    LD A,[DE]
    ADD A,A
    CP C
    JR NZ,Done
    INC DE
    INC HL
    DJNZ NextLetter
    Done:
    POP BC
    POP DE
    POP HL
    RET
.endproc
