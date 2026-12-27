; retrocore: style=strict

;; THE START OF THE ROM ($4000-$4127)
;;
;; The ROM's header, the mark that tells programs of the built-in FM BIOS, and the entries of the FM BIOS.

;; The header that the BIOS looks for in every slot. It has only a routine for `CALL` statements.
MusicHeader:
    .byte "AB"
    .word 0
    .word StatementEntry                ; for `CALL` statements
    .res 18

;; The mark of a built-in FM chip. A cartridge has other characters in the first four bytes, and `OPLL` after them.
FmMark:
    .byte "APRLOPLL"
    .res $4100 - *, $FF

;; The version of this ROM, and its date.
MusicVersion:
    .byte "V1.3 1988 04 26", 0

;; The FM BIOS's entries, which programs call through <Bios::CallSlot> or with the ROM in place at $4000.
;;
;; - $4110, WRTOPL (MSXDP): <WriteFm>.
;; - $4113, INIOPL (MSXDP): <InitializeFmBios>.
;; - $4116, MSTART (MSXDP): <StartSong>.
;; - $4119, MSTOP (MSXDP): <StopSong>.
;; - $411C, RDDATA (MSXDP): <CopyRomVoice>.
;; - $411F, OPLDRV (MSXDP): <PlaySongTick>.
;; - $4122, TSTBGM (MSXDP): <TestSong>.
FmBios:
    JP WriteFm                          ; WRTOPL
    JP InitializeFmBios                 ; INIOPL
    JP StartSong                        ; MSTART
    JP StopSong                         ; MSTOP
    JP CopyRomVoice                     ; RDDATA
    JP PlaySongTick                     ; OPLDRV
    JP TestSong                         ; TSTBGM

;; Nothing refers to this.
.proc UnusedEntry
    RET
    .byte $FF, $FF
.endproc
