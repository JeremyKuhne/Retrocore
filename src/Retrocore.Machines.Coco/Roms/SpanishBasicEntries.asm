;; MICRO-SEP 1600 ENTRY POINTS, FOR THE PATCHES TO COLOR AND EXTENDED BASIC
;;
;; The routines of the Micro-SEP 1600's Spanish BASIC, and of Disk BASIC 1.1, that the machine's Color and Extended
;; BASIC call, as equates at their addresses. SpanishBasic.asm and DiskBasic.asm define and document each of them as a
;; label, so they do not include this file; ColorBasic.asm and ExtendedBasic.asm include it when CLONE is
;; CLONE_MICROSEP1600.

;; Inherit: <DiskBasic:DVEC17>
DVEC17 = $C265

;; Inherit: <DiskBasic:DVEC7>
DVEC7 = $CAE9

;; Inherit: <DiskBasic:DRESET>
DRESET = $D2D2

;; Inherit: <SpanishBasic:SPSTART>
SPSTART = $F00D

;; Inherit: <SpanishBasic:HASDISK>
HASDISK = $F2EF

;; Inherit: <SpanishBasic:LOOPBODY>
LOOPBODY = $F94C

;; Inherit: <SpanishBasic:SPERROR>
SPERROR = $F9D7

;; Inherit: <SpanishBasic:SPREDO>
SPREDO = $FBF8
