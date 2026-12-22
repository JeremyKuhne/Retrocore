; retrocore: style=strict
;; SOS's entry points for device drivers, the calls of the SOS Device Driver Writer's Guide's chapter 4
;;
;; A driver, or its interrupt handler, calls SOS with a JSR through the jump table at fixed addresses in SOS's global
;; page. The five entries here are the ones the Guide documents, with its names; the table's other eight, which it
;; does not, are in the kernel's Kernel/SysGlob.asm. An interpreter calls SOS with BRK instead.
;;
;; The drivers in Drivers include this file, and a driver of your own can. It emits no bytes.

;; Allocates system internal resources (SIRs), all or none: the interrupts and shared hardware a driver needs.
;;
;; The table has five bytes for each resource, in ascending order of number: the resource's number; an ID byte, which
;; SOS sets, for <DEALCSIR> to check; and the address of the resource's interrupt handler, low byte, high byte and
;; bank, or zeros when it has none. (The Guide prints the high byte first and calls the bank the X-byte, but SOS 1.3
;; takes the low byte first and puts the last in the bank register, so it is a plain bank number.) The Guide
;; lists number $01 as the ACIA and $11-$14 as slots 1-4, with $00 and $02-$10 reserved. The table is in the driver's
;; bank, and a table in zero page is addressed by its page's number, not as page 0.
;;
;; Not for an interrupt handler to call.
;; In: A = the table's length in bytes, X/Y = its address (low, high)
;; Out: carry = set when a resource does not exist or is taken, and then X = its number
;; Uses: A, X, Y
;; See: <DEALCSIR>
ALLOCSIR = $1913

;; Releases system internal resources, all or none, that <ALLOCSIR> gave the driver, with the same table.
;;
;; A driver quiets the device's interrupt first. The Guide says that an interrupt handler may not call it, but the
;; console driver's does, when a character set's download is done.
;; In: A = the table's length in bytes, X/Y = its address (low, high)
;; Out: carry = set when a resource does not exist or is not the driver's, and then X = its number
;; Uses: A, X, Y
;; See: <ALLOCSIR>
DEALCSIR = $1916

;; Queues an event, which SOS gives the interpreter once the event's priority is above its fence.
;;
;; The event is five bytes: its priority, of which 0 queues nothing; an ID byte; and the address of the interpreter's
;; handler, low byte, high byte and bank (which the Guide calls the X-byte). It is in the current bank, and an event in
;; zero page is addressed by its page's number, not as page 0. Not for a non-maskable interrupt's handler to call.
;; In: X/Y = the event's address (low, high)
;; Out: carry = clear
;; Uses: A, X, Y
QUEEVENT = $191F

;; Selects the slot whose card has the expansion space, $C800-$CFFF, or none.
;;
;; A driver calls it before it reads or writes that space, or the $Cn00 page of a card that has one, so that SOS can
;; select the same card again after an interrupt. Not for a non-maskable interrupt's handler to call.
;; In: A = the slot, 1-4, or 0 for none
;; Out: carry = set when there is no such slot, and nothing changes
;; Uses: A
;; Keeps: X, Y
SELC800 = $1922

;; Records an error, which SOS returns to the program that made the call, and ends the routine that called SYSERR.
;;
;; Called with JSR, it drops its own return address, so it returns to the caller of the routine that called it: SOS's
;; device manager when that is the driver's entry, which ends the request. From a routine that the entry called, it
;; comes back into the entry. The Guide's codes are within $20-$2E, and $30-$3F are each driver's own.
;; In: A = the error code
;; Out: carry = set, or clear for a code of 0 (set in SOS 1.0)
;; Keeps: A, X, Y
SYSERR = $1928
