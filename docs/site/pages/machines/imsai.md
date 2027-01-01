---
title: IMSAI 8080
maker: IMSAI
group: Early personal computers
order: 3
years: 1975
machines: imsai
search: imsai
border: #000
screen: imsai.png
before: It has nothing in its memory, so give it IMSAI's own BASIC. In the pane on the left, select **Built In**. Set **Software** to 8K BASIC.
ready: It is ready when you see **READY**.
end: It runs for a long time. **Ctrl+C** stops it.
change: For a faster wave, type this line:
line: 20 PRINT TAB(35+30*SIN(I/2));"*"
summary: The Altair's sturdier rival, later famous as the computer in a film about a boy and a missile system.
guide: Imsai8080.md
---
```listing
NEW
10 FOR I=0 TO 999
20 PRINT TAB(35+30*SIN(I/4));"*"
30 NEXT I
RUN
```

## The front panel

Select **Front Panel** at the bottom of the window for its switches and lights. They work like the [Altair's](altair.md#type-a-program-in-with-the-switches), and the
same program runs.
