; retrocore: style=strict
;; The start of the machine from AppleTalk, at $CnE0 in the page of the slot that is the network's: slot 7's, or slot
;; 1's and slot 2's in ROM 03. Each includes this file in a scope.

;; Starts the machine from the network, for the Monitor's <Apple2gsMonitor:Startup>.
;;
;; At $CnE0.
.proc StartFromNetwork
    .assert <* = $E0, "StartFromNetwork must stay at $CnE0."
    clc
    xce
    rep #%00110000
    .a16
    .i16
    ldx #.loword(NetworkStartList)
    ldy #.bankbyte(NetworkStartList)
    lda #NETWORK_START_CALL
    sta NetworkStartList
    jml NetworkCallVector
    .a8
    .i8

    ; Unused.
    .byte 0, 0, 0, 0
.endproc
