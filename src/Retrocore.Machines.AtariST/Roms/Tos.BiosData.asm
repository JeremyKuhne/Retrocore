; retrocore: style=strict
;; TOS 1.04: THE BIOS'S DATA
;;
;; What the BIOS and the XBIOS keep in the ROM: the formats of floppy disks, what a hard copy sends to the printer, the
;; keys' characters, and the two sounds.

;; What a boot sector says of a disk with 512 bytes in a sector and 9 sectors in a track. The words have their low
;; bytes first.
;; Parameters:
;;   clusterSectors = the sectors of a cluster
;;   entries = the entries of the root's directory
;;   sectors = the sectors of the disk
;;   media = the byte that tells the kind of disk
;;   tableSectors = the sectors of a FAT
;;   sides = the sides
.macro DiskFormat clusterSectors, entries, sectors, media, tableSectors, sides
    .word 512
    .byte clusterSectors
    .word 1 ; the boot sector
    .byte 2 ; FATs
    .word entries, sectors
    .byte media
    .word tableSectors, 9, sides, 0
.endmacro

;; The disks' parameters that `Protobt` puts into a boot sector, for four formats.
BootSectorPrototypes:
    DiskFormat 1, 64, 360, $FC, 2, 1
    DiskFormat 2, 112, 720, $FD, 2, 2
    DiskFormat 2, 112, 720, $F9, 5, 1
    DiskFormat 2, 112, 1440, $F9, 5, 2

;; The half-tones that a hard copy uses unless the call has its own: nine pairs of bytes, from black to white.
PrinterMasks:
    .byte $0F, $0F
    .byte $0D, $06
    .byte $09, $06
    .byte $08, $06
    .byte $08, $02
    .byte $08, 0
    .byte $08, 0
    .byte $08, 0
    .byte 0, 0

;; Has a color printer use the first of its ribbons. Like all of the printer's texts, it ends with $FF, and a 0 that
;; nothing needs.
FirstRibbon:
    .byte ESCAPE, "X", 6, $FF, 0

;; The second ribbon.
SecondRibbon:
    .byte ESCAPE, "X", 5, $FF, 0

;; The third ribbon.
ThirdRibbon:
    .byte ESCAPE, "X", 3, $FF, 0

;; Starts an Epson's graphics. The number of dots follows.
EpsonGraphics:
    .byte ESCAPE, "L", $FF, 0

;; Starts an Atari printer's graphics.
AtariGraphics:
    .byte ESCAPE, "Y", $FF, 0

;; Sets the paper's step to its smallest, for the step after each pass.
SmallStep:
    .byte ESCAPE, "3", 1, $FF, 0

;; The same, for a draft: the step in place of the second pass, and one more on an Epson.
SmallStep2:
    .byte ESCAPE, "3", 1, $FF, 0

;; Sets the paper's step to what is left of a band after the small steps.
BandStep:
    .byte ESCAPE, "1", $FF, 0

;; The smallest step again, for a band that isn't full.
SmallStep3:
    .byte ESCAPE, "3", 1, $FF, 0

;; Sets the paper's step to that of a line of text.
NormalStep:
    .byte ESCAPE, "2", $FF, 0

;; Has a color printer use its black ribbon again.
BlackRibbon:
    .byte ESCAPE, "X", 0, $FF, 0, 0

;; The characters of the keys, by the keys' numbers, for the American keyboard or the British one, which has
;; one key more, number $60. 0 stands for none.
PlainKeys:
    .byte 0, ESCAPE, '1', '2', '3', '4', '5', '6' ; $00
    .byte '7', '8', '9', '0', '-', '=', BACKSPACE, $09 ; $08
    .byte 'q', 'w', 'e', 'r', 't', 'y', 'u', 'i' ; $10
    .byte 'o', 'p', '[', ']', RETURN, 0, 'a', 's' ; $18
    .byte 'd', 'f', 'g', 'h', 'j', 'k', 'l', ';' ; $20
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte $27, '`', 0, '#', 'z', 'x', 'c', 'v' ; $28
    .else
    .byte $27, '`', 0, $5C, 'z', 'x', 'c', 'v' ; $28
    .endif
    .byte 'b', 'n', 'm', ',', '.', '/', 0, 0 ; $30
    .byte 0, $20, 0, 0, 0, 0, 0, 0 ; $38
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $40
    .byte 0, 0, '-', 0, 0, 0, '+', 0 ; $48
    .byte 0, 0, 0, DELETE, 0, 0, 0, 0 ; $50
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $58
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte $5C, 0, 0, '(', ')', '/', '*', '7' ; $60
    .else
    .byte 0, 0, 0, '(', ')', '/', '*', '7' ; $60
    .endif
    .byte '8', '9', '4', '5', '6', '1', '2', '3' ; $68
    .byte '0', '.', RETURN, 0, 0, 0, 0, 0 ; $70
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $78

;; The characters with a shift key.
ShiftedKeys:
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte 0, ESCAPE, '!', '"', POUND_SIGN, '$', '%', '^' ; $00
    .else
    .byte 0, ESCAPE, '!', '@', '#', '$', '%', '^' ; $00
    .endif
    .byte '&', '*', '(', ')', '_', '+', BACKSPACE, $09 ; $08
    .byte 'Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I' ; $10
    .byte 'O', 'P', '{', '}', RETURN, 0, 'A', 'S' ; $18
    .byte 'D', 'F', 'G', 'H', 'J', 'K', 'L', ':' ; $20
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte '@', MACRON, 0, '~', 'Z', 'X', 'C', 'V' ; $28
    .else
    .byte '"', '~', 0, '|', 'Z', 'X', 'C', 'V' ; $28
    .endif
    .byte 'B', 'N', 'M', '<', '>', '?', 0, 0 ; $30
    .byte 0, $20, 0, 0, 0, 0, 0, 0 ; $38
    .byte 0, 0, 0, 0, 0, 0, 0, '7' ; $40
    .byte '8', 0, '-', '4', 0, '6', '+', 0 ; $48
    .byte '2', 0, '0', DELETE, 0, 0, 0, 0 ; $50
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $58
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte '|', 0, 0, '(', ')', '/', '*', '7' ; $60
    .else
    .byte 0, 0, 0, '(', ')', '/', '*', '7' ; $60
    .endif
    .byte '8', '9', '4', '5', '6', '1', '2', '3' ; $68
    .byte '0', '.', RETURN, 0, 0, 0, 0, 0 ; $70
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $78

;; The characters with Caps Lock.
CapsLockKeys:
    .byte 0, ESCAPE, '1', '2', '3', '4', '5', '6' ; $00
    .byte '7', '8', '9', '0', '-', '=', BACKSPACE, $09 ; $08
    .byte 'Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I' ; $10
    .byte 'O', 'P', '[', ']', RETURN, 0, 'A', 'S' ; $18
    .byte 'D', 'F', 'G', 'H', 'J', 'K', 'L', ';' ; $20
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte $27, '`', 0, '#', 'Z', 'X', 'C', 'V' ; $28
    .else
    .byte $27, '`', 0, $5C, 'Z', 'X', 'C', 'V' ; $28
    .endif
    .byte 'B', 'N', 'M', ',', '.', '/', 0, 0 ; $30
    .byte 0, $20, 0, 0, 0, 0, 0, 0 ; $38
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $40
    .byte 0, 0, '-', 0, 0, 0, '+', 0 ; $48
    .byte 0, 0, 0, DELETE, 0, 0, 0, 0 ; $50
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $58
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte $5C, 0, 0, '(', ')', '/', '*', '7' ; $60
    .else
    .byte 0, 0, 0, '(', ')', '/', '*', '7' ; $60
    .endif
    .byte '8', '9', '4', '5', '6', '1', '2', '3' ; $68
    .byte '0', '.', RETURN, 0, 0, 0, 0, 0 ; $70
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $78

;; The sound of the bell, as `Dosound` takes it.
BellSound:
    .byte 0, $34
    .byte 1, $00
    .byte 2, $00
    .byte 3, $00
    .byte 4, $00
    .byte 5, $00
    .byte 6, $00
    .byte MIXER, $FE
    .byte 8, $10
    .byte 9, $00
    .byte 10, $00
    .byte 11, $00
    .byte 12, $10
    .byte 13, $09
    .byte SOUND_WAIT, 0

;; The click of a key.
KeySound:
    .byte 0, $3B
    .byte 1, $00
    .byte 2, $00
    .byte 3, $00
    .byte 4, $00
    .byte 5, $00
    .byte 6, $00
    .byte MIXER, $FE
    .byte 8, $10
    .byte 13, $03
    .byte 11, $80
    .byte 12, $01
    .byte SOUND_WAIT, 0
