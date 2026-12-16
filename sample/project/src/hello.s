;; HELLO FROM A PROJECT
;;
;; Prints a line through the Monitor's COUT, then waits. It is built by retrocore.json beside this folder, for a II Plus
;; and an enhanced IIe as bare targets, loaded at $6000; the IIe's target defines LOWERCASE, so it prints its line in
;; lowercase, which the II Plus cannot show.

.include <ascii.inc>

COUT = $FDED                        ;; writes the character in A at the cursor

START:
    ldx #0
PRINT:
    lda MESSAGE,x
    beq DONE
    jsr COUT
    inx
    bne PRINT
DONE:
    jmp DONE

MESSAGE:
.ifdef LOWERCASE
    .hiascii Ascii::CR, "hello from a project", Ascii::CR
.else
    .hiascii Ascii::CR, "HELLO FROM A PROJECT", Ascii::CR
.endif
    .byte 0
