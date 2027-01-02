// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class ColecoDebugTarget
{
    // OS7's dump by MAME's name in each set, and the Adam's copy of the same chip.
    private const string NtscOs7 = "313_10031-4005_73108a.u2";
    private const string PalOs7 = "r72114a_8317.u2";
    private const string AdamOs7 = "os7.u2";

    // The machine's variable, and its folder in the cache, where the plans repository's coleco-roms assets go.
    private const string RomVariable = "RETROCORE_COLECO_ROMS";
    private const string RomFolder = "coleco-roms/extract";

    private const string RomsNeeded = "MAME's coleco set (colecop for PAL) unzipped, in its folder or alone";

    /// <summary>
    ///  Builds a ColecoVision from a launch's arguments: OS7, the cartridge in <c>cartridge</c> (a file, or a list of
    ///  files put together in order, as MAME's software list splits them), <c>video</c> <c>ntsc</c> (the default) or
    ///  <c>pal</c>, <c>superGameModule</c> true to put a Super Game Module in the expansion port, <c>sound</c>
    ///  <c>speaker</c> (the default) or <c>off</c>, <c>controllers</c> false to leave game controllers out, and
    ///  <c>rollerController</c> true to make the first game controller's right stick the Roller Controller's ball.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   OS7 is the library's (<see cref="LibraryRoms"/>), unless <c>roms</c> is text or there is a
    ///   <c>romDirectory</c>. Then it is MAME's dump, in <c>romDirectory</c>, <c>RETROCORE_COLECO_ROMS</c> or the cache's
    ///   <c>coleco-roms/extract</c> folder: <c>313_10031-4005_73108a.u2</c> in the folder or its <c>coleco</c> folder
    ///   (or the Adam's <c>os7.u2</c>, in the folder or its <c>adam</c> folder), and for PAL <c>r72114a_8317.u2</c> in
    ///   it or its <c>colecop</c> folder. When neither <c>romDirectory</c> nor the variable names a folder and the
    ///   cache's has no whole set (and <c>roms</c> is not <c>dumps</c>), or with <c>roms: sdk</c>, the machine runs the
    ///   SDK's build of OS7 from <c>Os7.asm</c> (in <c>sdkRoms</c>, else beside the host), with <c>PAL</c> set to 1
    ///   for PAL, which is byte-identical to that chip.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static ColecoDebugTarget Launch(JsonObject args)
    {
        bool pal = (args.String("video") ?? "ntsc") switch
        {
            "ntsc" => false,
            "pal" => true,
            string other => throw new ArgumentException($"video is ntsc or pal, not {other}.")
        };

        LibraryRoms? library = LibraryRoms.For(args);
        (ColecoRoms roms, string? directory) = library is not null
            ? (new ColecoRoms(library.Choose(args, pal ? "colecovision-pal" : "colecovision").Read("os7")), null)
            : LaunchRoms.Choose(
                args,
                RomVariable,
                RomFolder,
                dumps => LaunchRoms.Load(() => LoadOs7(dumps, pal), RomsNeeded),
                () => new ColecoRoms(BuildOs7(args, pal)));

        ColecoVisionMachine machine = new(
            roms,
            pal ? Tms9918Model.Tms9929A : Tms9918Model.Tms9928A,
            args.Bool("superGameModule") ?? false);

        ColecoDebugTarget target = new(machine) { Library = library, SdkRoms = directory is null };
        if (LoadCartridge(args) is { } cartridge)
        {
            string[] paths = CartridgePaths(args);
            string[] full = [.. paths.Select(Path.GetFullPath)];
            string source = full.Length == 1 ? full[0] : MediaActions.CartridgeSplit;
            string format = full.Length == 1 ? MediaActions.CartridgeFormat(full[0]) : "ROM";
            machine.Bus.MountCartridgeAtLaunch(
                new(cartridge.Cartridge, full.Length == 1 ? full[0] : cartridge.Name, format,
                    board: null, source, MediaActions.CartridgeHash(cartridge.Cartridge.ToArray())),
                launchOnly: full.Length > 1);

            target.CartridgeName = cartridge.Name;
        }

        if (args.String("screen") is { } screen) { target.Screen = screen; }
        target.SetSound(args.String("sound") ?? "speaker");
        target._input.Start(args);
        return target;
    }

    // OS7, NTSC or PAL, assembled from the SDK's source.
    private static byte[] BuildOs7(JsonObject args, bool pal) =>
        ColecoSdkModules.AssembleOs7(
            Path.Join(ColecoSdkModules.SourceDirectory(args.FullPath("sdkRoms")), ColecoSdkModules.Os7Source),
            pal)
            .Sections[0].Bytes.ToArray();

    // OS7 from a folder of dumps, or from its set's folder in it.
    private static ColecoRoms LoadOs7(string directory, bool pal)
    {
        (string Folder, string Name)[] places = pal
            ? [("", PalOs7), ("colecop", PalOs7)]
            : [("", NtscOs7), ("coleco", NtscOs7), ("", AdamOs7), ("adam", AdamOs7)];

        foreach ((string folder, string name) in places)
        {
            string path = Path.Join(directory, folder, name);
            if (File.Exists(path)) { return new(File.ReadAllBytes(path)); }
        }

        throw new ArgumentException(pal
            ? $"There is no {PalOs7} in {directory}."
            : $"There is no {NtscOs7} or {AdamOs7} in {directory}.");
    }

    /// <summary>
    ///  Loads a launch's <c>cartridge</c>, a file or a list of files put together in order.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The cartridge and its name for the Machine view, or null without one.</returns>
    internal static (ColecoCartridge Cartridge, string Name)? LoadCartridge(JsonObject args)
    {
        string[] paths = CartridgePaths(args);
        if (paths.Length == 0) { return null; }
        string[] full = [.. paths.Select(Path.GetFullPath)];
        try
        {
            byte[] image = [.. full.SelectMany(File.ReadAllBytes)];
            return (new ColecoCartridge(image), string.Join(", ", full.Select(Path.GetFileName)));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            throw new ArgumentException($"The cartridge cannot be loaded: {exception.Message}");
        }
    }

    private static string[] CartridgePaths(JsonObject args)
    {
        JsonNode? node = args["cartridge"];
        if (node is null || node.GetValueKind() == JsonValueKind.Null) { return []; }
        return node switch
        {
            JsonArray list => [.. list.Select(item => item?.GetValueKind() == JsonValueKind.String
                ? item.GetValue<string>()
                : throw new ArgumentException("cartridge lists file paths."))],
            JsonValue value when value.GetValueKind() == JsonValueKind.String => [value.GetValue<string>()],
            _ => throw new ArgumentException("cartridge is a file path or a list of them.")
        };
    }
}
