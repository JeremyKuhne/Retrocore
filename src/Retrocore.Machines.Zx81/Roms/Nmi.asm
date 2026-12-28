; retrocore: style=strict

;; The picture, which the Z80 makes itself, and the keyboard, which is read between two pictures.
;;
;; In FAST there is a picture only while BASIC waits. In SLOW the ULA interrupts the program with an NMI in every line
;; of the borders, and <Nmi> counts them. When they are over it saves the program's registers, and the picture's text
;; runs. After the text the NMIs start again, and the program goes on.

;; The ULA's interrupt, once a line of the border: counts the lines in AF', and after the last makes the picture's next
;; part.
;; Also: NMI (ZX81ROM)
.proc Nmi
    EX AF,AF'
    INC A
    JP M,Return
    JR Z,Lines                          ; the last line
    ;; Also: NMI_RET (ZX81ROM)
    Return:
    EX AF,AF'
    RET
    ;; Also: NMI_CONT (ZX81ROM)
    Lines:
    EX AF,AF'
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,[DisplayFile]
    SET 7,H                             ; the copy of the text that the ULA shows
    HALT                                ; waits for the last NMI, which has a fixed place in the line
    OUT [FastPort],A                    ; stops the NMIs
    JP [IX]                             ; to what follows the last call of MakeBorder
.endproc
