; retrocore: style=strict
;; The IIc Plus's calls to its disk drives from the first bank, and from here to the code that starts a disk,
;; $C57A-$C58D.

.scope SmartPort continued

;; Calls from one ROM bank a routine of the other. The code is at the same address in both, but for the jsr: the bank
;; that runs after the first switch is the other one, and its jsr is the one that counts.
;;
;; Called here, it runs what <SmartPort::StartOrReset> has put at $0300, to read the first block of a disk and start it.
;; The jsr here is what the first bank calls.
;; In: X = the port's page, for the code at $0300
;; Entry:
;;   Second = the same, for the port's second drive; the jsr here is the first bank's for the calls to the drives
.proc CallFirstBank
    sta RomBankToggle
    jsr StartOrReset
    sta RomBankToggle
    rts

    ;; Called here, it runs the code at $0320 for the unit that is set.
    Second:
    sta RomBankToggle
    jsr Perform
    sta RomBankToggle
    rts
.endproc

.endscope
