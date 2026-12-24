; retrocore: style=strict
;; TOS: THE POINTER TO START WITH
;;
;; What the VDI gives the mouse and <SetPointerForm> when it starts. Tos.asm describes the system as a whole.

;; What `Initmous` is given for the VDI's mouse (<MouseSettings>): lines from the top, no special use of the buttons,
;; and every step counts.
PointerParameters:
    .byte 0, 0, 1, 1

;; The pointer to start with, an arrow, as <SetPointerForm> gets it: its hot spot, the 1, the colors of the mask and the
;; form, and then the mask and the form.
ArrowForm:
    .dbyt 1, 0, 1, 0, 1
    .dbyt %1100000000000000
    .dbyt %1110000000000000
    .dbyt %1111000000000000
    .dbyt %1111100000000000
    .dbyt %1111110000000000
    .dbyt %1111111000000000
    .dbyt %1111111100000000
    .dbyt %1111111110000000
    .dbyt %1111111111000000
    .dbyt %1111111111100000
    .dbyt %1111111000000000
    .dbyt %1110111100000000
    .dbyt %1100111100000000
    .dbyt %1000011110000000
    .dbyt %0000011110000000
    .dbyt %0000001110000000
    .dbyt %0000000000000000
    .dbyt %0100000000000000
    .dbyt %0110000000000000
    .dbyt %0111000000000000
    .dbyt %0111100000000000
    .dbyt %0111110000000000
    .dbyt %0111111000000000
    .dbyt %0111111100000000
    .dbyt %0111111110000000
    .dbyt %0111110000000000
    .dbyt %0110110000000000
    .dbyt %0100011000000000
    .dbyt %0000011000000000
    .dbyt %0000001100000000
    .dbyt %0000001100000000
    .dbyt %0000000000000000
