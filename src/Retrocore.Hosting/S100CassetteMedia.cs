// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;
using Retrocore.Media.Altair;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The tapes of an S-100 machine's cassette recorder, from and to files.
/// </summary>
internal static class S100CassetteMedia
{
    /// <summary>
    ///  Plays a tape's file. It is read before the tape in the recorder comes out, so a file that cannot be read leaves
    ///  that one in.
    /// </summary>
    /// <param name="cassette">The recorder.</param>
    /// <param name="path">The file.</param>
    internal static void Insert(S100Cassette cassette, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        AltairTape tape = new(bytes);
        MediaActions.Register(tape, full, new AltairTapeCodec(), bytes);
        cassette.Eject();
        cassette.Play(tape, full);
    }

    /// <summary>
    ///  Puts in a blank tape to record onto. Its file is written blank first, so a bad path leaves the tape in the
    ///  recorder.
    /// </summary>
    /// <param name="cassette">The recorder.</param>
    /// <param name="args">The action's arguments: <c>path</c>, and <c>new</c> to replace no file.</param>
    internal static void Record(S100Cassette cassette, JsonObject args)
    {
        AltairTape blank = new();
        string full = TapeMedia.Record(
            args.String("path"),
            blank,
            new AltairTapeCodec(),
            args.Bool("new") == true,
            MediaActions.Authorized(args));

        cassette.Eject();
        cassette.Record(blank, full);
    }

    /// <summary>
    ///  Describes the recorder for <c>retro/media</c>.
    /// </summary>
    /// <param name="cassette">The recorder, or null without one.</param>
    /// <returns>The description, or null.</returns>
    internal static JsonObject? State(S100Cassette? cassette) => cassette is null
        ? null
        : new()
        {
            ["path"] = cassette.Media?.Label,
            ["recording"] = cassette.Transport.Mode == TapeMode.Recording,
            ["motor"] = cassette.Transport.Motor,
            ["atEnd"] = cassette.AtEnd
        };
}
