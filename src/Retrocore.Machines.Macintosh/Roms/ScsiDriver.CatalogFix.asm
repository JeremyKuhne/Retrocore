; retrocore: style=strict
;; Macintosh SCSI disk driver: a correction for the ROM's File Manager ($1F78-$21CB)
;;
;; When a volume wasn't unmounted, the File Manager of the ROMs that <InstallFix> knows goes through its catalog as
;; it mounts it (CheckCatalog in `PlusRom.Volumes.asm`). To know when it must have seen everything, it divides the
;; bytes of the catalog's file by the least that it counts for a record, and the bytes of the extents' file by those of
;; an extents' record, with a DIVU instruction. That can't give more than 65,535: for a larger file the result is
;; nonsense, and a good volume may not get mounted. The driver puts a routine before two of the ROM's, which knows by
;; the address it is to return to that it was called at one of those places, and then works the number out itself.
;;
;; A copy of what is from <CatalogFix> to <EndOfFix> goes into the system's heap, where it stays, and the ROM's table
;; for traps, in which it has these two routines, gets its addresses. Its instructions have <PLACEHOLDER> where
;; <InstallFix> puts an address of the ROM's.

;; Corrects the File Manager, unless that is done, or the ROM isn't one that <InstallFix> knows.
;; Out: d0 = 0, or -1 if the ROM is another one or there is no memory, zero = set for 0
;; Keeps: d1-d7, a0-a7
.proc CorrectFileManager
    bra.w InstallFix
.endproc

;; Comes before the ROM's TakeCatalogWork, which FindInCatalog calls. If CheckCatalog called that, does the rest of
;; FindInCatalog, and then goes on in CheckCatalog after the division.
;; In: a2 = the <MountedVolume>, a6 = the File Manager's own stack, with FindInCatalog's registers and return address
.proc CatalogFix
    bra Check

    ToRom:
    jmp [PLACEHOLDER]

    ;; Is it the call before the division?
    Check:
    cmpi.l #PLACEHOLDER,[SAVED_BYTES,a6]
    bne ToRom

    ; What TakeCatalogWork and the rest of FindInCatalog do.
    suba.w #CATALOG_WORK_BYTES,a6
    movea.l a6,a4
    addq.w #4,a7
    clr.l [MountedVolume::LISTED_DIRECTORY,a2]

    Find:
    jsr [PLACEHOLDER]
    lea [CATALOG_WORK_BYTES,a6],a6
    movem.l [a6]+,d1/d3/a3-a4
    addq.w #4,a6 ; without FindInCatalog's return address
    tst.w d0
    beq IsFound

    ToBadVolume:
    jmp [PLACEHOLDER]

    IsFound:
    ; The bytes by 64, which is less than the 70 that the ROM divides by.
    movea.l [FCBSPtr].w,a1
    move.w [MountedVolume::CATALOG_FILE,a2],d1
    move.l [OpenFileEntry::SPACE,a1,d1.w],d0
    lsr.l #6,d0

    ToNextStep:
    jmp [PLACEHOLDER]
.endproc

;; Comes before the ROM's FindTreeRecord. If CheckCatalog calls it after its other division, it puts another number in
;; the place of the result: the bytes by 16.
;; In: a1 = the open files' table, d0 = where it has the extents' file, a word, (a7) = the return address
;; Out: d5 = how many records to look at, if it is that call
.proc ExtentsFix
    cmpi.l #PLACEHOLDER,[a7]
    bne ToRom
    move.l [OpenFileEntry::SPACE,a1,d0.w],d5
    lsr.l #4,d5

    ToRom:
    jmp [PLACEHOLDER]
.endproc

;; The stack of <FixSelector>, from A6.
.enum SelectorFrame
    ;; Where the answer goes.
    ANSWER = 8
    ;; The selector.
    SELECTOR = 12
    ;; The result: a word.
    RESULT = 16
.endenum

;; Answers <FIX_SELECTOR>: what another routine for the same selector gave before, or 0, with <FIX_BIT>.
;; In: 4(a7) = where the answer goes, 8(a7) = the selector
;; Out: a7 = without the parameters, (a7) = 0, a word that the caller has made room for, d0, a0 = changed, and what
;;   else the other routine changes
.proc FixSelector
    link a6,#0
    move.l [OtherSelector,pc],d0
    beq FromNothing
    clr.w -[a7]
    move.l [SelectorFrame::SELECTOR,a6],-[a7]
    move.l [SelectorFrame::ANSWER,a6],-[a7]
    movea.l d0,a0
    jsr [a0]
    tst.w [a7]+
    bne FromNothing
    movea.l [SelectorFrame::ANSWER,a6],a0
    bra SetBit

    FromNothing:
    movea.l [SelectorFrame::ANSWER,a6],a0
    clr.l [a0]

    SetBit:
    bset #FIX_BIT,[a0]
    clr.w [SelectorFrame::RESULT,a6]
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; The routine that the selector had before, or 0.
OtherSelector:
    Long 0

;; The end of what goes into the system's heap.
EndOfFix:

;; Puts the addresses of the ROM into the fix, and the fix into the system's heap.
;; Out: d0 = 0, or -1 if the ROM is another one or there is no memory, zero = set for 0
;; Keeps: d1-d7, a0-a7
.proc InstallFix
    ; Is there a Gestalt? D3 tells.
    movem.l d1-d3/a0-a1,-[a7]
    move.w #UNIMPLEMENTED_TRAP,d0
    Trap GetTrapAddress, OF_TOOLBOX
    move.l a0,d3
    move.w #Traps::Gestalt,d0
    Trap GetTrapAddress, OF_SYSTEM
    sub.l a0,d3
    beq CheckRom

    ; Is the fix there already, from another disk's driver or from the system?
    move.l #FIX_SELECTOR,d0
    Trap Gestalt
    beq CheckInstalled
    suba.l a0,a0

    CheckInstalled:
    move.l a0,d0
    btst #FIX_BIT,d0
    bne.w IsDone

    CheckRom:
    ; The place in the tables, for the ROM's version. Another ROM stays as it is.
    movea.l [ROMBase].w,a0
    move.l a0,d2
    move.w [RomHeader::VERSION,a0],d0
    move.w #4 * 4,d1
    cmpi.w #VERSION_PORTABLE,d0
    beq SetAddresses
    subq.w #4,d1
    cmpi.w #VERSION_IICI,d0
    beq SetAddresses
    subq.w #4,d1
    cmpi.w #VERSION_II,d0
    beq SetAddresses
    subq.w #4,d1
    cmpi.w #VERSION_SE,d0
    beq SetAddresses
    subq.w #4,d1
    cmpi.w #VERSION_PLUS,d0
    bne.w Failed

    SetAddresses:
    lea [FindRecordPlaces,pc],a0
    move.l [0,a0,d1.w],d0
    add.l d2,d0
    lea [CatalogFix::Find + 2,pc],a0
    move.l d0,[a0]
    lea [BadVolumePlaces,pc],a0
    move.l [0,a0,d1.w],d0
    add.l d2,d0
    lea [CatalogFix::ToBadVolume + 2,pc],a0
    move.l d0,[a0]
    lea [MountPlaces,pc],a0
    move.l [0,a0,d1.w],d0
    add.l d2,d0
    lea [CatalogFix::Check + 2,pc],a0
    move.l d0,[a0]
    lea [ExtentsPlaces,pc],a0
    move.l [0,a0,d1.w],d0
    add.l d2,d0
    lea [ExtentsFix + 2,pc],a0
    move.l d0,[a0]
    lea [NextStepPlaces,pc],a0
    move.l [0,a0,d1.w],d0
    add.l d2,d0
    lea [CatalogFix::ToNextStep + 2,pc],a0
    move.l d0,[a0]
    lea [CatalogFix::ToRom + 2,pc],a0
    move.l [TakeCatalogWorkVector].w,d0
    move.l d0,[a0]
    lea [ExtentsFix::ToRom + 2,pc],a0
    move.l [FindTreeRecordVector].w,d0
    move.l d0,[a0]

    ; Copies it into the system's heap, without <FixSelector> if there is no Gestalt.
    tst.l d3
    beq WithoutSelector
    move.l #EndOfFix - CatalogFix,d1
    bra Copy

    WithoutSelector:
    moveq #FixSelector - CatalogFix,d1

    Copy:
    move.l d1,d0
    Trap NewPtr, IN_SYSTEM
    bne Failed
    movea.l a0,a1
    lea [CatalogFix,pc],a0
    move.l d1,d0
    Trap BlockMove
    move.l a1,[TakeCatalogWorkVector].w
    adda.w #ExtentsFix - CatalogFix,a1
    move.l a1,[FindTreeRecordVector].w
    tst.l d3
    beq IsDone
    adda.w #FixSelector - ExtentsFix,a1
    movea.l a1,a0
    move.l #FIX_SELECTOR,d0
    Trap Gestalt, REPLACE_SELECTOR
    beq KeepOther
    movea.l a1,a0
    move.l #FIX_SELECTOR,d0
    Trap Gestalt, NEW_SELECTOR
    bra IsDone

    KeepOther:
    adda.w #OtherSelector - FixSelector,a1
    move.l a0,[a1]

    IsDone:
    moveq #0,d0
    bra Return

    Failed:
    moveq #-1,d0

    Return:
    movem.l [a7]+,d1-d3/a0-a1
    rts
.endproc

;; Where the ROM's FindRecord is, for each of the ROMs, as an offset from the ROM's start.
FindRecordPlaces:
    RomPlaces $6678, $813E, $BC02, $12FDE, $D5A8

;; The same for BadVolume in MountVolume.
BadVolumePlaces:
    RomPlaces $3158, $4BA6, $865A, $F970, $9F5C

;; Where CheckCatalog goes on after its second call of FindInCatalog, for the root directory.
MountPlaces:
    RomPlaces $31E4, $4C64, $8720, $FA36, $A022

;; Where it goes on after the catalog's division.
NextStepPlaces:
    RomPlaces $31FA, $4C7A, $8736, $FA4C, $A038

;; Where it goes on after its call of FindTreeRecord for the extents' file.
ExtentsPlaces:
    RomPlaces $3306, $4D86, $8842, $FB58, $A144

;; Changes a text that ends with a 0 into one that starts with its length, in place.
;; In: 4(a7) = the text, or 0
;; Out: d0 = the same, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc ToPascalText
    move.l [4,a7],d0
    beq Done
    movea.l d0,a0
    movea.l d0,a1
    move.w #$FF,d2

    NextByte:
    move.b [a0],d1
    move.b d0,[a0]+
    move.b d1,d0
    dbeq d2,NextByte
    move.l a0,d1
    move.l a1,d0
    sub.l d0,d1
    subq.b #1,d1
    move.b d1,[a1]

    Done:
    rts
.endproc

    ; The routine's name, for a debugger: its length with the top bit, and the letters.
    .byte $80 | 6, "c2pstr", 0, 0, 0
