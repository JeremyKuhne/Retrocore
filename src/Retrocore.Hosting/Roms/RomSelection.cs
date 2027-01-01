// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  The ROMs of one piece of a machine's hardware: the set it has and what is in each socket.
/// </summary>
/// <param name="Key">
///  What the machine's configuration calls it: the hardware's id, with <c>@</c> and its slot or device number for a card or drive.
/// </param>
/// <param name="Hardware">The hardware.</param>
/// <param name="Slot">The slot or device number it has, or null for the machine itself.</param>
/// <param name="Set">Its set.</param>
/// <param name="IsSetGone">Whether the set is one that is no longer in the library.</param>
/// <param name="IsDefault">Whether the machine chose no set, so it has the default one.</param>
/// <param name="Usual">The id of the set it has when none is chosen.</param>
/// <param name="Chips">What is in each socket.</param>
/// <param name="Looked">The names of the places that were looked in.</param>
internal sealed record RomSelection(
    string Key,
    RomHardware Hardware,
    int? Slot,
    RomSet Set,
    bool IsSetGone,
    bool IsDefault,
    string Usual,
    IReadOnlyList<RomChip> Chips,
    IReadOnlyList<string> Looked)
{
    private readonly Dictionary<string, byte[]> _read = [];

    /// <summary>
    ///  Gets the hardware's name with its number, such as <c>Disk II, slot 6</c> or <c>1541, device 8</c>.
    /// </summary>
    internal string Name => Slot is { } slot ? $"{Hardware.Name}, {Hardware.Place ?? "slot"} {slot}" : Hardware.Name;

    /// <summary>
    ///  Gets whether the set is one made for other hardware with the same board.
    /// </summary>
    internal bool IsForOther => !Set.Hardware.Contains(Hardware.Id);

    /// <summary>
    ///  Reads a socket's chip.
    /// </summary>
    /// <param name="socket">The socket's id.</param>
    /// <returns>Its bytes, all <c>$FF</c> when it is missing or empty, as an empty socket reads.</returns>
    /// <exception cref="IOException">Its file cannot be read.</exception>
    /// <exception cref="InvalidDataException">It isn't the ROM it should be.</exception>
    internal byte[] Read(string socket)
    {
        if (_read.TryGetValue(socket, out byte[]? bytes)) { return bytes; }
        RomChip chip = Chips.First(chip => chip.Socket.Id == socket);
        if (chip.Found is null)
        {
            bytes = new byte[chip.Socket.Size];
            bytes.AsSpan().Fill(0xFF);
            return bytes;
        }

        bytes = chip.Found.Read();
        if (bytes.Length != chip.Socket.Size)
        {
            string takes = $"the {Name}'s {chip.Socket.Name} socket takes {chip.Socket.Size:N0}";
            throw new InvalidDataException($"{chip.Name} has {bytes.Length:N0} bytes, and {takes}.");
        }

        if (!chip.Found.IsAnyBytes && chip.Rom is { } rom && RomKey.Of(bytes) != rom.Key)
        {
            throw new InvalidDataException($"{chip.Found.Source}'s {rom.Id} isn't the ROM its hash names.");
        }

        return _read[socket] = bytes;
    }

    /// <summary>
    ///  Says which ROMs are missing, what their files are and where they were looked for.
    /// </summary>
    /// <param name="brief">Whether to leave out the ROMs' titles, sizes and hashes.</param>
    /// <returns>The message, or null when none is missing.</returns>
    internal string? Missing(bool brief = false)
    {
        List<RomChip> missing = [.. Chips.Where(chip => chip.IsMissing)];
        if (IsSetGone)
        {
            return $"The {Name}'s ROM set, {Set.Name}, isn't in your ROM library. Choose another in the ROMs section.";
        }

        if (missing.Count == 0) { return null; }
        IEnumerable<string> lines = missing.Select(chip => chip switch
        {
            { Rom: { } rom } => $"{chip.Socket.Name}: {Describe(rom, brief)}",
            { Problem: { } problem } => $"{chip.Socket.Name}: {problem}",
            { File: { } file } => $"{chip.Socket.Name}: {file} is gone",
            _ => $"{chip.Socket.Name}: {Set.Name} has no ROM for it",
        });

        string places = Looked.Count == 0 ? "No place to look for ROMs is switched on." : $"Looked in {string.Join(", ", Looked)}.";
        return $"The {Name} is missing {(missing.Count == 1 ? "a ROM" : $"{missing.Count} ROMs")}.\n{string.Join("\n", lines)}\n{places}";
    }

    // A ROM's id, title, usual file name, size and hash.
    private static string Describe(RomEntry rom, bool brief)
    {
        string name = rom.Names.Count == 0 ? "" : $", usually {rom.Names[0]}";
        if (rom.Patch is { } patch)
        {
            return $"{rom.Id}, {rom.Title}, is a patch for {patch.BaseId}, which isn't found";
        }

        if (brief) { return $"{rom.Id}{name}"; }
        return $"{rom.Id}, {rom.Title}{name} ({rom.Key.Size:N0} bytes, SHA-256 {rom.Key.Sha256})";
    }
}
