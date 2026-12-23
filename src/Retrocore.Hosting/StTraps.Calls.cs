// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

// The calls' main parameters, for log messages.
internal static partial class StTraps
{
    private const int LongestText = 64;

    /// <summary>
    ///  Describes a call with its main parameters, such as <c>Fopen "DESKTOP.INF", mode 0</c> or <c>Rwabs read 2 from
    ///  sector 11, drive A</c>.
    /// </summary>
    /// <param name="call">The call.</param>
    /// <param name="stack">The stack pointer, at the function's number for GEMDOS, the BIOS and the XBIOS.</param>
    /// <param name="d1">Register D1, which has the parameter block's address for GEM.</param>
    /// <param name="peek">Reads a byte of the program's memory.</param>
    /// <returns>The description.</returns>
    /// <remarks>
    ///  <para>
    ///   The parameter blocks are the <em>GEM Programmer's Guide</em>'s. The AES's has the addresses of the control,
    ///   global, integer input, integer output, address input and address output arrays, and the VDI's those of the
    ///   control, integer input, point input, integer output and point output arrays.
    ///  </para>
    /// </remarks>
    public static string Describe(SystemCall call, uint stack, uint d1, Func<uint, byte> peek)
    {
        uint parameters = stack + 2;
        string? described = call.Set.Id switch
        {
            "gemdos" => GemDosParameters(),
            "bios" => BiosParameters(),
            "xbios" => XbiosParameters(),
            "aes" => AesParameters(),
            "vdi" => VdiParameters(),
            _ => null
        };

        return described is null ? call.Name : $"{call.Name} {described}";

        string? GemDosParameters() => call.Name switch
        {
            "Cconout" or "Cauxout" or "Cprnout" or "Crawio" => $"${Unsigned(0) & 0xFF:X2}",
            "Cconws" or "Dcreate" or "Ddelete" or "Dsetpath" or "Fdelete" => Text(Long(0)),
            "Dsetdrv" => Drive(0),
            "Super" => $"${Long(0):X}",
            "Fsetdta" or "Mfree" => Address(0),
            "Ptermres" => $"{Long(0)} bytes, code {Word(4)}",
            "Dfree" => FromDefault(4),
            "Dgetpath" => FromDefault(4),
            "Fcreate" or "Fsfirst" => $"{Text(Long(0))}, attributes ${Unsigned(4):X2}",
            "Fopen" => $"{Text(Long(0))}, mode {Word(4)}",
            "Fclose" or "Fdup" => $"handle {Word(0)}",
            "Fread" or "Fwrite" => $"handle {Word(0)}, {Long(2)} bytes",
            "Fseek" => $"handle {Word(4)}, {(int)Long(0)}, mode {Word(6)}",
            "Fattrib" => Word(4) == 0 ? Text(Long(0)) : $"{Text(Long(0))}, attributes ${Unsigned(6):X2}",
            "Fforce" => $"handle {Word(0)} to {Word(2)}",
            "Malloc" => Long(0) == uint.MaxValue ? "the most there is" : $"{Long(0)} bytes",
            "Mshrink" => $"{Address(2)} to {Long(6)} bytes",
            "Pexec" => Word(0) is 0 or 3 ? $"mode {Word(0)}, {Text(Long(2))}" : $"mode {Word(0)}",
            "Pterm" => $"code {Word(0)}",
            "Frename" => $"{Text(Long(2))} to {Text(Long(6))}",
            "Fdatime" => $"handle {Word(4)}",
            _ => null
        };

        string? BiosParameters() => call.Name switch
        {
            "Bconstat" or "Bconin" or "Bcostat" => $"device {Word(0)}",
            "Bconout" => $"device {Word(0)}, ${Unsigned(2) & 0xFF:X2}",
            "Rwabs" => RwabsParameters(),
            "Setexc" => (int)Long(2) == -1 ? $"${Unsigned(0):X2}" : $"${Unsigned(0):X2} to {Address(2)}",
            "Getbpb" or "Mediach" => Drive(0),
            _ => null
        };

        // Atari's hard disk driver, AHDI 3.00, takes a sector past a word's reach as a long after the drive, with -1 in
        // the word. With bit 3 of the mode, the sectors are the disk's own, of 512 bytes, and drive 2 is unit 0.
        string RwabsParameters()
        {
            ushort mode = Unsigned(0);
            uint sector = Word(8) == -1 ? Long(12) : Unsigned(8);
            string drive = (mode & 8) == 0 || Word(10) < 2 ? Drive(10) : $"unit {Word(10) - 2}";
            return $"{((mode & 1) == 0 ? "read" : "write")} {Unsigned(6)} from sector {sector}, {drive}";
        }

        string? XbiosParameters() => call.Name switch
        {
            "Setscreen" => string.Join(", ", ScreenParameters()) is { Length: > 0 } set ? set : null,
            "Setpalette" or "Dosound" or "Supexec" => Address(0),
            "Setcolor" => Word(2) < 0 ? $"{Word(0)}" : $"{Word(0)} to ${Unsigned(2):X3}",
            "Floprd" or "Flopwr" or "Flopver" =>
                $"{Drive(8)}, track {Word(12)}, side {Word(14)}, sector {Word(10)}, {Word(16)} of them",
            "Flopfmt" => $"{Drive(8)}, track {Word(12)}, side {Word(14)}, {Word(10)} sectors",
            "Mfpint" => $"{Word(0)} to {Address(2)}",
            "Jdisint" or "Jenabint" => $"{Word(0)}",
            "Giaccess" => (Unsigned(2) & 0x80) == 0
                ? $"read register {Unsigned(2) & 0x0F}"
                : $"${Unsigned(0) & 0xFF:X2} to register {Unsigned(2) & 0x0F}",
            "Xbtimer" => Unsigned(0) < 4 ? $"timer {(char)('A' + Unsigned(0))}" : null,
            _ => null
        };

        // A negative parameter leaves what it sets alone.
        IEnumerable<string> ScreenParameters()
        {
            if ((int)Long(0) >= 0) { yield return $"drawn at {Address(0)}"; }
            if ((int)Long(4) >= 0) { yield return $"shown at {Address(4)}"; }
            if (Word(8) >= 0) { yield return $"resolution {Word(8)}"; }
        }

        string? AesParameters()
        {
            uint integers = LongAt(peek, d1 + 8), addresses = LongAt(peek, d1 + 16);
            return call.Name switch
            {
                "appl_find" or "rsrc_load" => Text(LongAt(peek, addresses)),
                "form_alert" => Text(LongAt(peek, addresses)),
                "evnt_multi" => $"events ${WordAt(peek, integers):X2}",
                "graf_mouse" => $"form {(short)WordAt(peek, integers)}",
                "wind_open" or "wind_close" or "wind_delete" => $"window {(short)WordAt(peek, integers)}",
                "wind_get" or "wind_set" =>
                    $"window {(short)WordAt(peek, integers)}, field {(short)WordAt(peek, integers + 2)}",
                _ => null
            };
        }

        string? VdiParameters()
        {
            uint control = LongAt(peek, d1), integers = LongAt(peek, d1 + 4);
            return call.Name switch
            {
                "v_pline" or "v_pmarker" or "v_fillarea" => $"{WordAt(peek, control + 2)} points",
                "v_gtext" => Quoted(
                    WordAt(peek, control + 6),
                    index => (byte)WordAt(peek, integers + (2 * (uint)index))),
                _ => null
            };
        }

        short Word(uint offset) => (short)WordAt(peek, parameters + offset);
        ushort Unsigned(uint offset) => WordAt(peek, parameters + offset);
        uint Long(uint offset) => LongAt(peek, parameters + offset);
        string Address(uint offset) => $"${Long(offset) & M68000Frames.AddressMask:X6}";
        string Drive(uint offset) =>
            Unsigned(offset) < 26 ? $"drive {(char)('A' + Unsigned(offset))}" : $"{Word(offset)}";


        // GEMDOS counts drives from 1 where 0 is the current one.
        string FromDefault(uint offset) => Unsigned(offset) switch
        {
            0 => "the current drive",
            <= 26 and var drive => $"drive {(char)('A' + drive - 1)}",
            _ => $"{Word(offset)}"
        };

        // A string ends with a zero byte.
        string Text(uint address)
        {
            if (address == 0) { return "no name"; }
            int length = 0;
            while (length <= LongestText && Character(length) != 0) { length++; }
            return Quoted(length, Character);

            byte Character(int index) => peek((address + (uint)index) & M68000Frames.AddressMask);
        }

        static string Quoted(int length, Func<int, byte> character)
        {
            string text = string.Create(Math.Min(length, LongestText), character, (characters, read) =>
            {
                for (int index = 0; index < characters.Length; index++)
                {
                    char next = (char)read(index);
                    characters[index] = next is < ' ' or > '~' ? '?' : next;
                }
            });

            return $"\"{text}{(length > LongestText ? "..." : "")}\"";
        }
    }
}
