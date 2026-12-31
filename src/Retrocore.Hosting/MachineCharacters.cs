// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Text.Json.Nodes;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's 256 characters as its screen drew them when they were read, so that bytes can be shown with them.
/// </summary>
internal sealed class MachineCharacters
{
    // As long as a Commodore 64 takes to say READY.
    private const double StartSeconds = 3;

    private static readonly ConcurrentDictionary<string, MachineCharacters?> s_machines = new();

    /// <summary>
    ///  Reads a machine's characters.
    /// </summary>
    /// <param name="characters">The characters, as the machine's screen shows them now.</param>
    internal MachineCharacters(ICharacterSet characters)
    {
        Width = Math.Min(characters.CharacterWidth, 8);
        Height = characters.CharacterHeight;
        Glyphs = new byte[256 * Height];
        byte[] flashed = new byte[256 * Height];
        char[] text = new char[256];
        for (int code = 0; code < 256; code++)
        {
            text[code] = characters.Character((byte)code);
            for (int line = 0; line < Height; line++)
            {
                for (int pixel = 0; pixel < Width; pixel++)
                {
                    byte bit = (byte)(0x80 >> pixel);
                    int row = (code * Height) + line;
                    if (characters.IsLit((byte)code, line, pixel, flashed: false)) { Glyphs[row] |= bit; }
                    if (characters.IsLit((byte)code, line, pixel, flashed: true)) { flashed[row] |= bit; }
                }
            }
        }

        Flashed = Glyphs.AsSpan().SequenceEqual(flashed) ? null : flashed;
        Text = new string(text);
    }

    /// <summary>
    ///  Gets a character's width in dots, at most 8.
    /// </summary>
    internal int Width { get; }

    /// <summary>
    ///  Gets a character's height in lines.
    /// </summary>
    internal int Height { get; }

    /// <summary>
    ///  Gets each code's lines in turn, one byte a line with the leftmost dot in bit 7.
    /// </summary>
    internal byte[] Glyphs { get; }

    /// <summary>
    ///  Gets the same for the other phase of flashing characters, or null when none flash.
    /// </summary>
    internal byte[]? Flashed { get; }

    /// <summary>
    ///  Gets the character that each code shows, NUL for graphics.
    /// </summary>
    internal string Text { get; }

    /// <summary>
    ///  Gets the characters of a machine as it is once it has started. A machine is built for them the first time.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="romFolders">The folders to look for its ROM files in first.</param>
    /// <returns>The characters, or null for a machine that has none to show or that can't be built.</returns>
    internal static MachineCharacters? Of(CatalogMachine machine, IReadOnlyList<string> romFolders) =>
        s_machines.GetOrAdd($"{machine.Id}|{string.Join('|', romFolders)}", _ => Read(machine, romFolders));

    /// <summary>
    ///  Gives the byte that typing a character writes, so that it shows as the text there did.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <param name="old">The byte it replaces.</param>
    /// <returns>
    ///  The character's own code with the old byte's bit 7, unless that looks different from the one that keeps bit 6
    ///  too, as the Apple II's inverse and flashing text does; then that one. Null when the machine has no such character.
    /// </returns>
    internal byte? Typed(char character, byte old)
    {
        if (character == '\0') { return null; }
        byte high = (byte)((old & 0x80) | (character & 0x7F));
        byte both = (byte)((old & 0xC0) | (character & 0x3F));
        bool isHigh = Text[high] == character;
        if (Text[both] == character && (!isHigh || !LooksSame(high, both))) { return both; }
        if (isHigh) { return high; }
        int near = Text.IndexOf(character, old & 0x80);
        int any = near >= 0 ? near : Text.IndexOf(character);
        return any < 0 ? null : (byte)any;
    }

    private bool LooksSame(byte first, byte second)
    {
        if (!LinesOf(Glyphs, first).SequenceEqual(LinesOf(Glyphs, second))) { return false; }
        return Flashed is null || LinesOf(Flashed, first).SequenceEqual(LinesOf(Flashed, second));
    }

    private ReadOnlySpan<byte> LinesOf(byte[] glyphs, byte code) => glyphs.AsSpan(code * Height, Height);

    private static MachineCharacters? Read(CatalogMachine machine, IReadOnlyList<string> romFolders)
    {
        JsonObject configuration = MachineCatalog.Configuration(machine);
        if (romFolders.Count != 0) { LaunchRoms.WithFolders(configuration, romFolders); }
        try
        {
            IDebugTarget target = OffMachine.Build(configuration);
            using IDisposable? built = target as IDisposable;
            if (target.Program.CharacterSet is not { } characters) { return null; }

            // A Commodore's ROM says where the characters are as it starts.
            target.RunCycles((int)(StartSeconds * target.ClockHertz));
            return new(characters);
        }
        catch (Exception exception) when (exception is IOException
            or UnauthorizedAccessException
            or ArgumentException
            or InvalidDataException
            or InvalidOperationException
            or NotSupportedException)
        {
            // Such as a machine whose ROM files are not at hand.
            return null;
        }
    }
}
