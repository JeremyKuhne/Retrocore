; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the boot sector, track 0 sector 0 ($0800-$08FF)
;;
;; The first thing a SoftCard CP/M disk runs, on the 6502. The Disk II controller's ROM reads track 0 sector 0 into
;; $0800 and jumps to $0801; its sector reader, <Boot16:ReadSector> at $Cn5C, can be called again, and comes back to
;; $0801 each time. This sector uses it to read ten more sectors of track 0 into $0A00-$13FF, the 6502's half of the
;; BIOS (CpmLoader.asm), and jumps to its cold start at $1000. DOS 3.3's `BOOT 1` (Dos/BootLoader.asm) works the same
;; way.
;;
;; The same in both versions. Maintained by hand; SoftCardSourceTests pin it by digest.

.cpu Mos6502

.include "../System/IIeEquates.asm"

; The ROM's variables.

;; The page the ROM's reader puts a sector in, which it counts up after each: <Boot16:ReadSector>'s buffer pointer's
;; high byte.
LoadPage = LowResBaseHigh

;; The sector the ROM's reader looks for, as numbered on the disk.
WantedSector = Address1High

;; The address of the ROM's reader (2 bytes).
RomReader = Address2

;; The sectors read so far, which index <Sectors>.
SectorIndex = $00

;; The low byte of <Boot16:ReadSector>'s address in the controller's ROM.
READ_SECTOR = $5C

;; The page after the boot sector's, where the ROM's reader stands the first time.
FIRST_PAGE = $09

;; The ten sectors to read, plus 1.
SECTOR_LIMIT = 11

;; The loader's cold start, <CpmLoader:ColdStart>.
COLD_START = $1000

.org $0800

    .byte 1                         ; the sectors the ROM reads before it jumps here

;; Reads the loader and enters it. The ROM jumps here after each sector, at $0801, with X = slot * 16.
;;
;; The first time, <LoadPage> is $09: it points <RomReader> at the ROM's reader and moves the page on to $0A. Then
;; each pass reads the sector <Sectors> gives into the next page.
;; In: X = slot * 16, LoadPage = the next page
.proc BootSector
    lda LoadPage
    cmp #FIRST_PAGE
    bne NextSector

    ; The first time: the ROM's page, $C0 + the slot.
    txa
    lsr a
    lsr a
    lsr a
    lsr a
    ora #$C0
    sta RomReader + 1
    lda #READ_SECTOR
    sta RomReader
    lda #0
    sta SectorIndex
    inc LoadPage

    ;; Reads the next sector, or starts the loader when all are in.
    NextSector:
    inc SectorIndex
    ldy SectorIndex
    cpy #SECTOR_LIMIT
    bne Read
    jmp COLD_START

    ;; Has the ROM read the sector, and come back.
    Read:
    lda Sectors,y
    sta WantedSector
    jmp (RomReader)
.endproc

;; The sectors in the order they are read: the even ones, then the odd ones. Only entries 1 to 10 are used; the first is
;; this sector.
;;
;; It is <CpmLoader:PhysicalSectors>, which the disk driver numbers all its sectors by, so the loader is the driver's
;; sectors 1 to 10 of track 0.
Sectors:
    .byte $0, $2, $4, $6, $8, $A, $C, $E
    .byte $1, $3, $5, $7, $9, $B, $D, $F

    .hiascii " COPYRIGHT (C) 1980 MICROSOFT - NK "

    .res $0900 - *, $FF
