; retrocore: style=strict
;; The serial ports' settings at power-up.

;; The ports' settings at power-up, which the Monitor copies to $0478 up in auxiliary memory: for each port the serial
;; chip's control and command registers, <Serial::Flags> and <Serial::LineWidth>.
;;
;; Port 1, for a printer: 9600 baud, 8 bits and 2 stop bits, no parity, a line feed after each Return, 80 columns. Port
;; 2, for a modem: 300 baud, 8 bits and 1 stop bit, no parity, communications.
;; Also: COMTBL (IICREF84)
PortDefaults:
    .byte %10011110, %00001011, Serial::FLAG_LINE_FEED, 80
    .byte %00010110, %00001011, Serial::FLAG_COMMUNICATIONS, 0
