; retrocore: style=strict
;; The 6502 Model 400's serial interface
;;
;; The 6850 is mirrored through $FC00-$FCFF. An external terminal receives its output and supplies input.

.assert .defined(RC_MACHINE_OSI400), "machine.inc for the Model 400 is for an osi400 target."

;; The 6850 status register when read and control register when written.
SerialStatus = $FC00

;; The 6850 receive register when read and transmit register when written.
SerialData = $FC01

;; <SerialStatus> has a received character waiting.
RECEIVE_READY = $01

;; <SerialStatus> can accept a character to transmit.
TRANSMIT_READY = $02
