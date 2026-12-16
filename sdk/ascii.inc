; retrocore: style=strict dialect=native

.ifndef ::Ascii::NUL

;; The 7-bit character set's control codes, space and delete. The values do not depend on the character map.
.enum Ascii
    ;; Null.
    NUL = $00
    ;; Start of heading.
    SOH = $01
    ;; Start of text.
    STX = $02
    ;; End of text.
    ETX = $03
    ;; End of transmission.
    EOT = $04
    ;; Enquiry.
    ENQ = $05
    ;; Acknowledge.
    ACK = $06
    ;; Bell.
    BEL = $07
    ;; Backspace.
    BS = $08
    ;; Horizontal tab.
    HT = $09
    ;; Line feed.
    LF = $0A
    ;; Vertical tab.
    VT = $0B
    ;; Form feed.
    FF = $0C
    ;; Carriage return.
    CR = $0D
    ;; Shift out.
    SO = $0E
    ;; Shift in.
    SI = $0F
    ;; Data link escape.
    DLE = $10
    ;; Device control one (often XON).
    DC1 = $11
    ;; Device control two.
    DC2 = $12
    ;; Device control three (often XOFF).
    DC3 = $13
    ;; Device control four.
    DC4 = $14
    ;; Negative acknowledge.
    NAK = $15
    ;; Synchronous idle.
    SYN = $16
    ;; End of transmission block.
    ETB = $17
    ;; Cancel.
    CAN = $18
    ;; End of medium.
    EM = $19
    ;; Substitute.
    SUB = $1A
    ;; Escape.
    ESC = $1B
    ;; File separator.
    FS = $1C
    ;; Group separator.
    GS = $1D
    ;; Record separator.
    RS = $1E
    ;; Unit separator.
    US = $1F
    ;; Space.
    SP = $20
    ;; Delete.
    DEL = $7F
.endenum

.endif
