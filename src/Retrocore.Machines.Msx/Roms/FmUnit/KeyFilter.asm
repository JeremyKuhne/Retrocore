; retrocore: style=strict

;; The computer's keys whose places differ by country.

;; Checks a key's code for the keyboard's country, so that the keys keep their letters.
;;
;; <ComputerKeys> has the codes of the international keyboard. The French one has A and Q, W and Z, and M and the
;; semicolon the other way round, and the German one Y and Z.
;; In: A = the code
;; Out: A = the code of the keyboard's letter, 0 for a key that has none here; H = lost
.proc FilterKey
    LD H,A
    LD A,[KeyboardType]
    CP KEYBOARD_FRENCH
    JR Z,French
    CP KEYBOARD_GERMAN
    LD A,H
    JR NZ,International
    CP 'Y'
    JR Z,GiveZ
    CP 'Z'
    JR Z,GiveY
    International:
    CP ';'
    JR Z,None
    RET
    French:
    LD A,H
    CP ';'
    JR Z,GiveM
    CP 'A'
    JR Z,GiveQ
    CP 'M'
    JR Z,None
    CP 'Q'
    JR Z,GiveA
    CP 'W'
    JR Z,GiveZ
    CP 'Z'
    JR Z,GiveW
    RET
    None:
    XOR A
    ; Each LD HL,nn skips the next two bytes.
    .byte $21
    GiveA:
    LD A,'A'
    .byte $21
    GiveM:
    LD A,'M'
    .byte $21
    GiveQ:
    LD A,'Q'
    .byte $21
    GiveW:
    LD A,'W'
    .byte $21
    GiveY:
    LD A,'Y'
    .byte $21
    GiveZ:
    LD A,'Z'
    RET
.endproc
