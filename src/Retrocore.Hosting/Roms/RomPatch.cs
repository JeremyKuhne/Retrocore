// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  What a published ROM changes in another one: the bytes at each place, and the ROM they go in.
/// </summary>
/// <param name="Base">The size and hash of the ROM it is for.</param>
/// <param name="BaseId">That ROM's id in the library.</param>
/// <param name="Changes">The changed bytes, and where each run of them starts.</param>
internal sealed record RomPatch(RomKey Base, string BaseId, IReadOnlyList<(int Offset, byte[] Bytes)> Changes)
{
    /// <summary>
    ///  Gets what changes one ROM into another.
    /// </summary>
    /// <param name="original">The ROM it is for.</param>
    /// <param name="bytes">That ROM's bytes.</param>
    /// <param name="changed">The other's, of the same size.</param>
    /// <returns>The patch.</returns>
    internal static RomPatch Between(RomEntry original, byte[] bytes, byte[] changed)
    {
        List<(int Offset, byte[] Bytes)> changes = [];
        for (int offset = 0; offset < bytes.Length; offset++)
        {
            int start = offset;
            while (offset < bytes.Length && bytes[offset] != changed[offset]) { offset++; }
            if (offset > start) { changes.Add((start, changed[start..offset])); }
        }

        return new(original.Key, original.Id, changes);
    }

    /// <summary>
    ///  Puts the changes in the ROM they are for.
    /// </summary>
    /// <param name="original">The ROM's bytes.</param>
    /// <returns>The changed ROM's.</returns>
    /// <exception cref="InvalidDataException">The bytes are another ROM's, or a change is past their end.</exception>
    internal byte[] Apply(byte[] original)
    {
        if (RomKey.Of(original) != Base)
        {
            throw new InvalidDataException($"The patch is for {BaseId}, and these bytes aren't that ROM's.");
        }

        byte[] bytes = [.. original];
        foreach ((int offset, byte[] changed) in Changes)
        {
            if (offset > bytes.Length - changed.Length)
            {
                throw new InvalidDataException($"The patch changes bytes past the end of {BaseId}.");
            }

            changed.CopyTo(bytes, offset);
        }

        return bytes;
    }

    /// <summary>
    ///  Gets the patch as a catalog has it.
    /// </summary>
    /// <returns>The object.</returns>
    internal JsonObject ToJson() => new()
    {
        ["rom"] = BaseId,
        ["sha256"] = Base.Sha256,
        ["changes"] = new JsonArray(
        [
            .. Changes.Select(change => (JsonNode)new JsonObject
            {
                ["at"] = $"${change.Offset:X4}",
                ["bytes"] = Convert.ToHexString(change.Bytes),
            }),
        ]),
    };

    /// <summary>
    ///  Reads a patch from a catalog.
    /// </summary>
    /// <param name="patch">The object.</param>
    /// <param name="size">The ROM's size, which is the same as that of the one it is for.</param>
    /// <returns>The patch.</returns>
    /// <exception cref="InvalidDataException">It isn't one.</exception>
    internal static RomPatch Read(JsonObject patch, int size)
    {
        if (patch.String("sha256") is not { } hash) { throw Wrong(); }
        List<(int Offset, byte[] Bytes)> changes = [];
        foreach (JsonNode? change in patch.Array("changes") ?? [])
        {
            string? at = change.String("at");
            string? bytes = change.String("bytes");
            bool isPlace = int.TryParse(at.AsSpan().TrimStart('$'), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out int offset);
            if (!isPlace || offset < 0 || bytes is null) { throw Wrong(); }
            try
            {
                changes.Add((offset, Convert.FromHexString(bytes)));
            }
            catch (FormatException)
            {
                throw Wrong();
            }
        }

        return new(new(size, hash.ToUpperInvariant()), patch.String("rom") ?? "a ROM", changes);

        static InvalidDataException Wrong() => new("A ROM's patch needs the 'sha256' of the ROM it is for, and 'changes' with 'at' and 'bytes'.");
    }
}
