// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  What a drive's pane says of the disk or tape in the drive, and offers to put in its place.
/// </summary>
/// <param name="Held">
///  What the libraries say of the image in the drive, or null for an empty drive or an image in none.
/// </param>
/// <param name="SameTitle">The other images of its title.</param>
/// <param name="Recent">The images used lately, the latest first.</param>
/// <param name="Library">The libraries' images for the drive and the machine, in the libraries' order.</param>
internal sealed record DriveOffers(DriveOffer? Held, IReadOnlyList<DriveOffer> SameTitle, IReadOnlyList<DriveOffer> Recent, IReadOnlyList<DriveOffer> Library)
{
    /// <summary>
    ///  Offers nothing, as until the libraries are read.
    /// </summary>
    internal static readonly DriveOffers None = new(Held: null, [], [], []);

    /// <summary>
    ///  Finds what a drive is offered. It reads the libraries, so not on the window's thread.
    /// </summary>
    /// <param name="fit">The drive and its machine.</param>
    /// <param name="held">The full path of the image in the drive, or null for none.</param>
    /// <param name="originalOf">
    ///  Gets what a file is the machine's copy of, as <see cref="MachineHome.OriginalOf"/> gives it, or null for none.
    /// </param>
    /// <param name="own">The images the machine's drives held last.</param>
    /// <param name="recent">
    ///  The images opened lately for any machine, the latest first. Only those that the libraries list for the drive count.
    /// </param>
    /// <returns>The offers.</returns>
    internal static DriveOffers Find(
        DriveFit fit,
        string? held,
        Func<string, JsonObject?> originalOf,
        IEnumerable<string> own,
        IEnumerable<string> recent)
    {
        List<DriveOffer> library = [];
        Dictionary<string, DriveOffer> known = [with(DesktopMachines.PathComparer)];
        IEnumerable<JsonObject> images = (fit.Images()["images"] as JsonArray ?? []).OfType<JsonObject>();
        library.AddRange(images.Select(DriveOffer.Of).OfType<DriveOffer>());
        foreach (DriveOffer offer in library) { known.TryAdd(offer.File, offer); }

        DriveOffer? inDrive = held is null ? null : InLibrary(held);

        List<DriveOffer> same = inDrive?.Title is null
            ? []
            : [.. library.Where(offer => offer != inDrive && offer.Title == inDrive.Title && offer.Library == inDrive.Library)];

        // Another machine's disk can have the same kind of file, so an image of no library counts only if this machine had it.
        HashSet<string> seen = [with(DesktopMachines.PathComparer), .. same.Select(offer => offer.File)];
        if (held is not null) { seen.Add(held); }
        if (inDrive is not null) { seen.Add(inDrive.File); }
        List<DriveOffer> lately = [];
        foreach (string path in own.Where(fit.Takes))
        {
            // The machine's own copy of an archive's image is that image, whose insertion puts the copy in.
            DriveOffer? offer = InLibrary(path) ?? DriveOffer.OfFile(path);
            if (offer is not null && seen.Add(offer.File)) { lately.Add(offer); }
        }

        foreach (string path in recent)
        {
            string image = ArchivedImages.LibraryImageOf(path) ?? path;
            if (known.TryGetValue(image, out DriveOffer? offer) && seen.Add(image)) { lately.Add(offer); }
        }

        return new(inDrive, same, lately, library);

        DriveOffer? InLibrary(string path)
        {
            if (known.TryGetValue(ArchivedImages.LibraryImageOf(path) ?? path, out DriveOffer? found)) { return found; }
            return originalOf(path) is { } original ? library.Find(offer => offer.Is(original)) : null;
        }
    }

    /// <summary>
    ///  Gets what is suggested: with no words, the images used lately and then the libraries' others; with some, every
    ///  image found by them.
    /// </summary>
    /// <param name="words">What is sought, in any order, or none.</param>
    /// <returns>The images, without the one in the drive and, with no words, those of its title.</returns>
    internal IEnumerable<DriveOffer> Suggested(string? words)
    {
        IEnumerable<DriveOffer> all = Recent.Concat(Library).Distinct().Where(offer => offer != Held);
        return string.IsNullOrWhiteSpace(words)
            ? all.Except(SameTitle)
            : all.Where(offer => LibrarySearch.HasWords(offer.Words, words));
    }
}
