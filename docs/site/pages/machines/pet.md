---
title: Commodore PET
short: PET
maker: Commodore
group: Commodore
order: 1
years: 1977 to 1982
machines: pet4032, pet4032-business, pet2001-basic2, pet2001
search: pet 4032
pick: Commodore PET 4032
border: #0a120c
ink: #5dff8c
screen: pet.png
ready: It is ready when you see **READY.**
end: Press **Esc**, the PET's Stop key, to stop it.
change: For a maze of slanted lines, type this line:
line: 10 PRINT CHR$(205.5+RND(1));
summary: A computer, screen and keyboard in one metal case, and in the first ones a cassette recorder too.
guide: Pet.md
---
```listing
10 PRINT CHR$(160+INT(32*RND(1)));
20 GOTO 10
RUN
```

The first PET 2001 had small square keys. The later ones came with one of two keyboards: **Graphics keyboard** has the shapes of this program on its keys, and **Business keyboard** has
lowercase letters for writing.
