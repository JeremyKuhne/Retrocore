// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;

namespace Retrocore.Hosting;

/// <summary>
///  ANTIC's registers and the display list it runs, for the Variables view's Chips scope, read without side effects.
/// </summary>
/// <remarks>
///  <para>
///   Most of ANTIC's registers can only be written, so their values come from the chip itself. The display list is read
///   as ANTIC reads it, from where this frame's started or, in vertical blank, from where the next one's will, a row for
///   each instruction. The scan lines, and the screen memory of a line that doesn't load its address, are worked out from
///   <c>DMACTL</c> and <c>VSCROL</c> as they are now: a program that changes them as the picture is drawn moves them.
///  </para>
/// </remarks>
/// <param name="bus">The Atari's bus.</param>
internal sealed class AnticViews(AtariBus bus)
{
    // The modes, from 2, with the OS's GRAPHICS mode that uses each; the XL's OS added 12 to 15.
    private static readonly string[] s_modes =
    [
        "text (GRAPHICS 0)", "text with descenders", "multicolor text (GRAPHICS 12)",
        "multicolor text, double height (GRAPHICS 13)", "wide text (GRAPHICS 1)",
        "wide text, double height (GRAPHICS 2)", "map, 4 colors (GRAPHICS 3)", "map, 2 colors (GRAPHICS 4)",
        "map, 4 colors (GRAPHICS 5)", "map, 2 colors (GRAPHICS 6)", "map, 2 colors (GRAPHICS 14)",
        "map, 4 colors (GRAPHICS 7)", "map, 4 colors (GRAPHICS 15)", "map, high resolution (GRAPHICS 8 to 11)"
    ];

    private readonly Antic _antic = bus.Antic;

    private static string Hex(ushort address) => $"${address:X4}";

    private bool InVerticalBlank =>
        _antic.Line is < AtariTiming.FirstDisplayLine or >= AtariTiming.VerticalBlankLine;

    // Whether this frame's list has started: ANTIC fetches its first instruction on the first display line's cycle 1.
    private bool Displaying => !InVerticalBlank && (_antic.Line > AtariTiming.FirstDisplayLine || _antic.Cycle > 1);

    private ushort ListStart => Displaying ? _antic.FrameDisplayList : _antic.DisplayList;

    /// <summary>
    ///  Gets ANTIC's summary: where the beam is, and whether it holds the 6502.
    /// </summary>
    /// <returns>The text.</returns>
    internal string Summary() =>
        $"line {_antic.Line}, cycle {_antic.Cycle}{(InVerticalBlank ? ", vertical blank" : "")}"
            + (_antic.HoldsCpu ? "; WSYNC holds the 6502" : "");

    /// <summary>
    ///  Gets ANTIC's registers.
    /// </summary>
    /// <returns>The registers.</returns>
    internal IReadOnlyList<DebugChipRegister> Registers()
    {
        byte dma = _antic.DmaControl;
        byte characters = _antic.CharacterControl;
        bool oneLine = (dma & 0x10) != 0;
        int objects = (_antic.PlayerMissileBase & (oneLine ? 0xF8 : 0xFC)) << 8;
        string width = (dma & 3) switch
        {
            0 => "no playfield",
            1 => "narrow playfield",
            2 => "normal playfield",
            _ => "wide playfield"
        };

        // Player DMA brings the missiles with it.
        string players = (dma & 0x0C) switch
        {
            0 => "no players or missiles",
            4 => "missiles",
            _ => "players and missiles"
        };

        List<string> shown = [];
        if ((characters & 1) != 0) { shown.Add("characters with bit 7 set are blank"); }
        if ((characters & 2) != 0) { shown.Add("characters with bit 7 set are inverse"); }
        if ((characters & 4) != 0) { shown.Add("upside down"); }
        return
        [
            new(
                "$D400 DMA control (DMACTL)",
                $"${dma:X2}: display list {((dma & 0x20) != 0 ? "on" : "off")}, {width}, {players}, "
                    + $"{(oneLine ? "one" : "two")}-line resolution",
                0xD400),
            new(
                "$D401 Characters (CHACTL)",
                $"${characters:X2}: {(shown.Count == 0 ? "as they are" : string.Join(", ", shown))}",
                0xD401),
            new("$D402 Display list (DLISTL, DLISTH)", Hex(_antic.DisplayList), 0xD402),
            new("$D404 Horizontal scroll (HSCROL)", $"{_antic.HorizontalScroll}", 0xD404),
            new("$D405 Vertical scroll (VSCROL)", $"{_antic.VerticalScroll}", 0xD405),
            new(
                "$D407 Players and missiles (PMBASE)",
                $"${_antic.PlayerMissileBase:X2}: missiles at {Hex((ushort)(objects + (oneLine ? 0x300 : 0x180)))}, "
                    + $"players at {Hex((ushort)(objects + (oneLine ? 0x400 : 0x200)))}",
                0xD407),
            new(
                "$D409 Character set (CHBASE)",
                $"${_antic.CharacterBase:X2}: {Hex((ushort)((_antic.CharacterBase & 0xFC) << 8))}, or "
                    + $"{Hex((ushort)((_antic.CharacterBase & 0xFE) << 8))} in modes 6 and 7",
                0xD409),
            new("$D40B Vertical count (VCOUNT)", $"${_antic.VerticalCount:X2}: line {_antic.Line}", 0xD40B),
            new("$D40C Light pen (PENH, PENV)", $"{_antic.PenHorizontal}, {_antic.PenVertical}", 0xD40C),
            new("$D40E NMI enable (NMIEN)", $"${_antic.NmiEnable:X2}: {Interrupts(_antic.NmiEnable)}", 0xD40E),
            new("$D40F NMI status (NMIST)", $"${_antic.NmiStatus:X2}: {Interrupts(_antic.NmiStatus)}", 0xD40F),
            new("Memory scan counter", Hex(_antic.MemoryScan), _antic.MemoryScan)
        ];
    }

    private static string Interrupts(byte bits)
    {
        List<string> sources = [];
        if ((bits & 0x80) != 0) { sources.Add("display list"); }
        if ((bits & 0x40) != 0) { sources.Add("vertical blank"); }
        if ((bits & 0x20) != 0) { sources.Add("SYSTEM RESET"); }
        return sources.Count == 0 ? "none" : string.Join(", ", sources);
    }

    /// <summary>
    ///  Gets the display list's summary: where it starts and the instruction running.
    /// </summary>
    /// <returns>The text.</returns>
    internal string DisplayListSummary() => (_antic.DmaControl & 0x20) == 0
        ? $"off, {Hex(ListStart)}"
        : $"{Hex(ListStart)}{(Displaying ? $", running {Hex(_antic.InstructionAddress)}" : "")}";

    /// <summary>
    ///  Gets the display list, a row an instruction: its address and first scan line, and what it shows from where.
    /// </summary>
    /// <returns>The rows, up to the jump that waits for vertical blank or the last line a list can reach.</returns>
    internal IReadOnlyList<DebugChipRegister> DisplayList()
    {
        List<DebugChipRegister> rows = [];
        ushort address = ListStart;
        ushort screen = 0;
        bool screenKnown = false;
        bool scrolled = false;

        // Every instruction takes a scan line at least, so a list that never waits for vertical blank ends here too.
        for (int line = AtariTiming.FirstDisplayLine; line < AtariTiming.VerticalBlankLine;)
        {
            ushort at = address;
            byte instruction = Next(ref address);
            int mode = instruction & 0x0F;
            bool scrolls = mode >= 2 && (instruction & 0x20) != 0;
            int first = scrolls && !scrolled ? _antic.VerticalScroll : 0;
            int last = !scrolls && scrolled ? _antic.VerticalScroll : Antic.Height(instruction) - 1;
            int height = ((last - first) & 0x0F) + 1;
            scrolled = scrolls;
            string name = $"{Hex(at)} line {line}";
            string mark = Displaying && at == _antic.InstructionAddress ? "; running" : "";
            string interrupt = (instruction & 0x80) != 0 ? "; interrupt" : "";
            string lines = $"{height} line{(height == 1 ? "" : "s")}";
            if (mode == 1)
            {
                bool waits = (instruction & 0x40) != 0;
                ushort target = NextWord(ref address);

                // Vertical scrolling that ends at a jump stretches it, and ANTIC then takes the address again from
                // where it has got to, on each scan line after the first.
                for (int again = 1; !waits && again < height; again++)
                {
                    address = target;
                    target = NextWord(ref address);
                }

                address = target;
                string jump = waits ? $"waits for vertical blank, then {Hex(target)}" : $"jumps to {Hex(target)}, {lines}";
                rows.Add(new(name, $"${instruction:X2}: {jump}{interrupt}{mark}", at));
                if (waits) { break; }
                line += height;
                continue;
            }

            if (mode == 0)
            {
                rows.Add(new(name, $"${instruction:X2}: {lines} blank{interrupt}{mark}", at));
                line += height;
                continue;
            }

            bool loads = (instruction & 0x40) != 0;
            if (loads)
            {
                screen = NextWord(ref address);
                screenKnown = true;
            }

            int bytes = Antic.PlayfieldBytes(instruction, _antic.DmaControl);
            string from = screenKnown ? $" from {Hex(screen)}{(loads ? ", loaded" : "")}" : "";
            string scroll = ((instruction & 0x10) != 0 ? "; HSCROL" : "") + (scrolls ? "; VSCROL" : "");
            rows.Add(new(
                name,
                $"${instruction:X2}: mode {mode:X}, {s_modes[mode - 2]}, {lines}; {bytes} bytes{from}{scroll}{interrupt}{mark}",
                at));

            // The counter's top four bits don't count.
            screen = (ushort)((screen & 0xF000) | ((screen + bytes) & 0x0FFF));
            line += height;
        }

        return rows;
    }

    private ushort NextWord(ref ushort address)
    {
        byte low = Next(ref address);
        return (ushort)(low | (Next(ref address) << 8));
    }

    private byte Next(ref ushort address)
    {
        byte value = bus.DmaRead(address);
        address = Antic.NextDisplayListAddress(address);
        return value;
    }
}
