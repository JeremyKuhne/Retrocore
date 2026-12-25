// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Apple II SCSI Card's launch option, saved name and row, which the Apple II and the Apple IIgs share.
/// </summary>
internal static class ScsiCards
{
    /// <summary>
    ///  The card as a saved machine keeps it.
    /// </summary>
    internal const string Saved = "scsi";

    /// <summary>
    ///  The hardware action that puts a card in.
    /// </summary>
    internal const string Add = "addScsi";

    // The places for hard disks that a card has when the launch names fewer disks.
    private const int FewestPlaces = 2;

    /// <summary>
    ///  Reads the launch's <c>scsiCards</c> as the arguments of the actions that put them in.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>Each card's slot and the arguments of its <see cref="Add"/>, in the order given.</returns>
    /// <exception cref="ArgumentException">The option is not an array of objects with a slot.</exception>
    internal static List<(int Slot, JsonObject Args)> LaunchCards(JsonObject args)
    {
        List<(int, JsonObject)> cards = [];
        if (args["scsiCards"] is not { } option) { return cards; }
        if (option is not JsonArray array)
        {
            throw new ArgumentException("scsiCards must be an array of { slot, rom, disks }.");
        }

        foreach (JsonNode? node in array)
        {
            if (node is not JsonObject card || card.Int("slot") is not { } slot)
            {
                throw new ArgumentException("Each of scsiCards needs a slot: a free slot, 1 to 7.");
            }

            cards.Add((slot, card));
        }

        return cards;
    }

    /// <summary>
    ///  Reads the ROM dump that a card's arguments name.
    /// </summary>
    /// <param name="args">The arguments of <see cref="Add"/>.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="ArgumentException">There is none, the file is missing, or it is not 16 KB.</exception>
    internal static byte[] Rom(JsonObject args)
    {
        if (args.String("rom") is not { Length: > 0 } path)
        {
            throw new ArgumentException(
                "An Apple II SCSI Card needs a dump of its ROM, 341-0437-A: give it as rom in the launch's scsiCards.");
        }

        if (!File.Exists(path)) { throw new ArgumentException($"The Apple II SCSI Card's ROM {path} was not found."); }
        long length = new FileInfo(path).Length;
        return length == Apple2ScsiCard.RomSize
            ? File.ReadAllBytes(path)
            : throw new ArgumentException($"The Apple II SCSI Card's ROM is 16 KB, and {path} is {length} bytes.");
    }

    /// <summary>
    ///  Gets how many places for hard disks a card's arguments give it.
    /// </summary>
    /// <param name="args">The arguments of <see cref="Add"/>.</param>
    /// <returns>The places: one for each of its disks, and at least two.</returns>
    /// <exception cref="ArgumentException">The disks are not an array, or are more than the bus takes.</exception>
    internal static int Places(JsonObject args) => Math.Max(FewestPlaces, Images(args).Count);

    /// <summary>
    ///  Connects the hard disks that a card's arguments name.
    /// </summary>
    /// <param name="card">The card, as made with <see cref="Places"/>.</param>
    /// <param name="args">The arguments of <see cref="Add"/>.</param>
    /// <exception cref="ArgumentException">The disks are not an array of paths.</exception>
    /// <exception cref="InvalidDataException">An image is not one of a hard disk.</exception>
    internal static void InsertDisks(Apple2ScsiCard card, JsonObject args)
    {
        List<string?> images = Images(args);
        for (int i = 0; i < images.Count; i++)
        {
            if (images[i] is { Length: > 0 } image) { HardDiskMedia.Insert(card.Disks[i], image); }
        }
    }

    private static List<string?> Images(JsonObject args)
    {
        if (args["disks"] is not { } disks) { return []; }
        if (disks is not JsonArray { Count: <= Apple2ScsiCard.MostDisks } images
            || images.Any(image => image is not null && image.GetValueKind() != System.Text.Json.JsonValueKind.String))
        {
            throw new ArgumentException(
                $"An Apple II SCSI Card's disks are an array of up to {Apple2ScsiCard.MostDisks} images, null for none.");
        }

        return [.. images.Select(image => image?.GetValue<string>())];
    }

    /// <summary>
    ///  Says why a saved card stays out: only the launch names the dump of its ROM.
    /// </summary>
    /// <param name="slot">The saved card's slot.</param>
    /// <returns>The message.</returns>
    internal static string NotRestored(int slot) =>
        $"Slot {slot}'s saved SCSI card stays out: it needs the launch's scsiCards, whose rom names a dump of ROM 341-0437-A.";

    /// <summary>
    ///  Gets a card's row.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <param name="note">What else the machine has to say of it, or empty.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(Apple2ScsiCard card, string note = "") => new(
        $"slot{card.Slot}",
        $"Slot {card.Slot}",
        "Apple II SCSI Card",
        $"Apple's SCSI card, with Apple's firmware, and the hard disks on it. The first, from ID 6 down, is the one to start from: PR#{card.Slot} "
            + "starts it on every model, and the startup scan on an enhanced IIe or a IIgs. The firmware looks for disks as "
            + "the power comes on, so one inserted later may not show until the next launch. The "
            + $"launch's scsiCards installs it; Remove Card takes it out.{(note.Length == 0 ? "" : " ")}{note}",
        [.. card.Disks.Select(disk => disk.Id)],
        ["removeCard"]);
}
