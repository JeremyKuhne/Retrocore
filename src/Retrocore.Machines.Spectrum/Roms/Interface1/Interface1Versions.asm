; retrocore: style=strict

;; The versions of the ROM that these sources make, for `VERSION`.

;; The first Interface 1s'.
VERSION_1 = 1
;; The second and last.
VERSION_2 = 2

.assert VERSION = VERSION_1 || VERSION = VERSION_2, "VERSION is 1 or 2, for the VERSION_ names."
