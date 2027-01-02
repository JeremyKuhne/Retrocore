// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  The ROMs that the SDK's sources build, by the names that the library's catalogs give them in <c>sdk</c>.
/// </summary>
/// <remarks>
///  <para>
///   The Apple II, the Commodore machines and IBM's have builders of their own, which <see cref="RomSdkBuilds"/> chooses
///   among.
///  </para>
/// </remarks>
internal static partial class SdkRoms
{
    private static readonly Lazy<Dictionary<string, SdkPiece[]>> s_lazy =
        new(() => ((KeyValuePair<string, SdkPiece[]>[])
        [
            .. Sinclair(),
            .. JupiterAce(),
            .. Amstrad(),
            .. Coleco(),
            .. Trs80(),
            .. Kaypro(),
            .. Acorn(),
            .. Msx(),
            .. S100(),
            .. Osi(),
            .. Ti99()
        ]).ToDictionary());

    private static Dictionary<string, SdkPiece[]> Roms => s_lazy.Value;

    /// <summary>
    ///  Gets the names.
    /// </summary>
    internal static IReadOnlyCollection<string> Names => Roms.Keys;

    /// <summary>
    ///  Gets whether a ROM is one of these.
    /// </summary>
    /// <param name="name">The name its catalog entry has for the SDK's build.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Has(string name) => Roms.ContainsKey(name);

    /// <summary>
    ///  Gets whether the sources of a ROM are there.
    /// </summary>
    /// <param name="name">Its name.</param>
    /// <param name="directory">The launch's <c>sdkRoms</c>, or null for the SDK beside the host.</param>
    /// <returns>Whether they are: false for a ROM that isn't one of these.</returns>
    internal static bool HasSources(string name, string? directory = null) =>
        Has(name) && Roms[name].All(piece => piece.Image.Sources(directory).All(SdkFiles.Exists));

    /// <summary>
    ///  Gets what builds a ROM by its name, and builds what several of them are from once.
    /// </summary>
    /// <param name="directory">The launch's <c>sdkRoms</c>, or null for the SDK beside the host.</param>
    /// <returns>The builder, which throws <see cref="InvalidDataException"/> for a source with errors.</returns>
    internal static Func<string, byte[]> Builder(string? directory = null)
    {
        Dictionary<SdkImage, byte[]> built = [];
        return name => [.. Roms[name].SelectMany(Piece)];

        IEnumerable<byte> Piece(SdkPiece piece)
        {
            if (!built.TryGetValue(piece.Image, out byte[]? image))
            {
                built[piece.Image] = image = piece.Image.Build(directory);
            }

            return new ArraySegment<byte>(image, piece.Start, piece.Size ?? image.Length - piece.Start);
        }
    }

    // A ROM that is all that a source assembles to.
    private static KeyValuePair<string, SdkPiece[]> Whole(string name, Func<string?, string> source, Func<string, AssemblyResult> assemble) =>
        new(name, [new(Image(source, assemble))]);

    private static SdkImage Image(Func<string?, string> source, Func<string, AssemblyResult> assemble) =>
        new(directory => [source(directory)], directory => assemble(source(directory)).Sections[0].Bytes.ToArray());
}
