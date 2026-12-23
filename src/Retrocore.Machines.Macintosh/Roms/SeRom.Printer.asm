; retrocore: style=strict
;; Macintosh SE ROM: the default volume, for the printer's file ($4129D6-$4129FB)
;;
;; <UseVolume>, and the name of the printer's driver, for <PrGlueRoutine>. The Macintosh Plus's ROM has them with the
;; rest of its driver .Print.

;; The number of the resource with the name of the chosen printer's file, a string, and of the driver in that file.
PRINTER_RESOURCE = $E000

;; The bytes of the parameter block that <UseVolume> makes.
VOLUME_BLOCK_BYTES = $40

;; Gets the default volume.
;; Out: d0 = its number, a word, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc UseVolume
    moveq #0,d0

    ;; Makes a volume the default one.
    ;; In: d0 = its number, a word, or 0 to leave it as it is
    ;; Out: d0 = the default volume's number then, a word, a0 = changed
    ;; Keeps: d1-d7, a1-a7
    SetFirst:
    suba.w #VOLUME_BLOCK_BYTES,a7
    movea.l a7,a0
    move.w d0,[IoParam::VOLUME,a0]
    clr.l [IoParam::NAME,a0]
    Trap SetVol
    Trap GetVol
    move.w [IoParam::VOLUME,a0],d0
    adda.w #VOLUME_BLOCK_BYTES,a7
    rts

    ; The name of the printer's driver.
    PrinterName:
    .byte 6, ".Print", $20
.endproc
