; retrocore: style=strict

;; The versions of the ROM that these sources make, for `VERSION`.

;; The first ZX81s'.
VERSION_1 = 1
;; The second, which is also the Timex Sinclair 1000's.
VERSION_2 = 2
;; The third and last of the ZX81.
VERSION_3 = 3
;; The Timex Sinclair 1500's.
VERSION_TS1500 = 4

.assert VERSION >= VERSION_1 && VERSION <= VERSION_TS1500, "VERSION is 1, 2, 3 or 4, for the VERSION_ names."
