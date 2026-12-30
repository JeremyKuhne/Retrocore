// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The game that a launcher, such as ES-DE, started a machine for, which its <see cref="MachineFile"/> keeps so that
///  the game's next start leads back to it.
/// </summary>
/// <remarks>
///  <code>
///   "launched": { "image": "D:\\Games\\c64\\Game.d64", "model": "c64", "sha256": "…", "media": { "disk8": "Disks/Game.d64" } }
///  </code>
/// </remarks>
/// <param name="Image">The full path of the file the launcher gave: an image, or a <see cref="DiskList"/>.</param>
/// <param name="Model">The catalog machine it starts in.</param>
/// <param name="Sha256">
///  The file's hash as the machine was made, or as the person last chose to keep playing with a newer file; null when it
///  could not be read.
/// </param>
/// <param name="Part">The image's name in the file, for an archive with several, or null.</param>
/// <param name="Retired">Whether another machine is to be made the next time the game starts.</param>
/// <param name="Media">
///  What each drive has as the game starts, by the drive's id: the path in the machine's folder. Null until its images
///  are copied there.
/// </param>
/// <param name="Disks">
///  The disks of a game on several, in order, the one it starts with first: the paths in the machine's folder, or until
///  they are copied there, the full paths they are copied from. Null for a game that changes no disks.
/// </param>
internal sealed record LaunchedGame(
    string Image,
    string Model,
    string? Sha256,
    string? Part = null,
    bool Retired = false,
    IReadOnlyDictionary<string, string>? Media = null,
    IReadOnlyList<string>? Disks = null)
{
    /// <summary>
    ///  The machine file's key for it.
    /// </summary>
    internal const string Key = "launched";

    /// <summary>
    ///  Reads a machine file's game.
    /// </summary>
    /// <param name="value">What the file has.</param>
    /// <returns>The game, or null for none or for what names no image and model.</returns>
    internal static LaunchedGame? Read(JsonNode? value)
    {
        if (value is not JsonObject game || Text(game["image"]) is not { } image || Text(game["model"]) is not { } model)
        {
            return null;
        }

        return new(
            image,
            model,
            Text(game["sha256"]),
            Text(game["part"]),
            game["retired"] is JsonValue flag && flag.TryGetValue(out bool retired) && retired,
            game["media"] is JsonObject media
                ? media.Where(each => Text(each.Value) is not null).ToDictionary(each => each.Key, each => Text(each.Value) ?? "")
                : null,
            game["disks"] is JsonArray disks ? [.. disks.Select(Text).OfType<string>()] : null);

        static string? Text(JsonNode? value) => value is JsonValue text && text.TryGetValue(out string? given) ? given : null;
    }

    /// <summary>
    ///  Gets it as a machine file has it.
    /// </summary>
    /// <returns>A new object.</returns>
    internal JsonObject ToJson()
    {
        JsonObject game = new()
        {
            ["image"] = Image,
            ["model"] = Model,
        };

        if (Sha256 is not null)
        {
            game["sha256"] = Sha256;
        }

        if (Part is not null)
        {
            game["part"] = Part;
        }

        if (Retired)
        {
            game["retired"] = true;
        }

        if (Media is not null)
        {
            game["media"] = new JsonObject(Media.Select(each => KeyValuePair.Create(each.Key, (JsonNode?)each.Value)));
        }

        if (Disks is not null)
        {
            game["disks"] = new JsonArray([.. Disks.Select(disk => (JsonNode?)disk)]);
        }

        return game;
    }
}
