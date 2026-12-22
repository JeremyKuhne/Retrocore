; retrocore: style=strict
;; THE 850 INTERFACE MODULE: WHAT ITS HANDLER AND ITS BOOTSTRAP SHARE
;;
;; The module's serial bus commands (850 Field Service Manual, appendix 1) and the handler's fixed places, which the
;; bootstrap fills in or reads.

; The serial bus.

;; The serial bus ID of port 1, R1:, to which SIO adds the port's number less 1.
PORTS_DEVICE = $50

;; The commands to the module.
.enum ModuleCommand
    ;; Sends the handler.
    DOWNLOAD = $26
    ;; Sets DTR, RTS and XMT from AUX1.
    CONTROL = $41
    ;; Sets the baud rate, the word and the stop bits from AUX1, and the lines to check from AUX2.
    CONFIGURE = $42
    ;; Returns the port's error bits and its lines.
    STATUS = $53
    ;; Sends a block to the port, AUX1 of its bytes.
    WRITE = $57
    ;; Joins the port to the serial bus, for the directions in AUX1, and returns POKEY's settings.
    CONCURRENT = $58
.endenum

;; <DSTATS> for a command with no data frame.
NO_DATA = $00

;; <DSTATS> for a command that returns a data frame.
DATA_IN = $40

;; <DSTATS> for a command that sends a data frame.
DATA_OUT = $80

; The handler's fixed places, as offsets from its start.

;; Where the handler's JMP to its initialization holds the address.
INITIALIZE_OFFSET = 13

;; Where the handler's JMP to the initialization before its own holds the address.
PREVIOUS_OFFSET = 16
