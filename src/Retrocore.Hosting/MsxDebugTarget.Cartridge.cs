// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Msx;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class MsxDebugTarget
{
    private const string AutoBoard = "auto";

    // The launch's cartridge, by its image's hash, with its board; and its cartridgeRam file. The file is that
    // cartridge's alone: another put in its place has RAM of its own, which lasts until it comes out.
    private string? _launchCartridgeHash;
    private MsxCartridgeBoard _launchCartridgeBoard;
    private BatteryRamFile? _cartridgeRam;

    /// <summary>
    ///  Gets the file the launch's cartridge keeps its RAM in between sessions, or null when the launch named none.
    /// </summary>
    internal string? CartridgeRamPath => _cartridgeRam?.Path;

    /// <inheritdoc/>
    public string RecordingName => IsNms ? "The cartridge's or the clock's memory file" : "The cartridge RAM file";

    // The RAM the file keeps: that of the launch's cartridge while it is in the slot.
    private MsxCartridge? KeptCartridge => _machine.Bus.CartridgeSlot is { Cartridge: { } cartridge } slot
        && slot.SourceHash == _launchCartridgeHash ? cartridge : null;

    /// <inheritdoc/>
    public void SaveRecordings() => SaveFiles(onlyChanged: false);

    /// <inheritdoc/>
    public void CheckpointRecordings() => SaveFiles(onlyChanged: true);

    // A cartridge RAM file that can't be written doesn't keep the clock's from being.
    private void SaveFiles(bool onlyChanged)
    {
        try
        {
            SaveCartridgeRam(onlyChanged);
        }
        finally
        {
            SaveClockMemory(onlyChanged);
        }
    }

    private void SaveClockMemory(bool onlyChanged)
    {
        if (_clockMemory is { } file && _machine.Bus.Clock is { } clock) { file.Save(clock.Memory, onlyChanged); }
    }

    private void SaveCartridgeRam(bool onlyChanged)
    {
        if (_cartridgeRam is { } file && KeptCartridge is { } cartridge) { file.Save(cartridge.Ram, onlyChanged); }
    }

    private void InsertLaunchCartridge(JsonObject args)
    {
        string name = args.String("cartridgeBoard") ?? AutoBoard;
        MsxCartridgeBoard? named = MsxCartridgeBoards.Find(name);
        if (named is null && name != AutoBoard)
        {
            throw new ArgumentException(
                $"cartridgeBoard is {AutoBoard} or one of {string.Join(", ", MsxCartridgeBoards.Names)}, not {name}.");
        }

        string? ram = args.FullPath("cartridgeRam");
        string? inserted = args.String("cartridge");
        if (args.FullPath(LaunchMedia.LaunchCartridge) is { } own)
        {
            // A restored session's slot has another cartridge, or none. The launch's own may be gone by now.
            if (File.Exists(own)) { SetLaunchCartridge(own, named, ram); }
        }
        else if (inserted is not null) { SetLaunchCartridge(inserted, named, ram); }
        else if (ram is not null)
        {
            throw new ArgumentException("cartridgeRam keeps a cartridge's RAM, and the launch has no cartridge.");
        }

        if (inserted is null) { return; }
        (string full, byte[] bytes, string format, string hash) =
            MediaActions.CartridgeImage(inserted, expectedHash: null);

        MsxCartridge cartridge = CartridgeOf(bytes, hash);
        string board = MsxCartridgeBoards.NameOf(cartridge.Board);
        _machine.Bus.MountCartridgeAtLaunch(new(cartridge, full, format, board, full, hash));
    }

    private void SetLaunchCartridge(string path, MsxCartridgeBoard? named, string? ram)
    {
        (_, byte[] bytes, _, string hash) = MediaActions.CartridgeImage(path, expectedHash: null);
        MsxCartridge cartridge = new(bytes, named ?? MsxCartridgeBoards.Guess(bytes));
        if (ram is not null && cartridge.Ram.IsEmpty)
        {
            string board = MsxCartridgeBoards.NameOf(cartridge.Board);
            throw new ArgumentException(
                $"cartridgeRam keeps a cartridge's RAM, and this one's board, {board}, has none: leave it out, or name "
                    + "the board with cartridgeBoard.");
        }

        _launchCartridgeHash = hash;
        _launchCartridgeBoard = cartridge.Board;
        if (ram is not null) { _cartridgeRam = new(ram); }
    }

    // The launch's cartridge has its board, and its RAM as the file has it; another has the board that its bytes tell.
    private MsxCartridge CartridgeOf(byte[] bytes, string hash)
    {
        if (hash != _launchCartridgeHash) { return new(bytes); }
        MsxCartridge cartridge = new(bytes, _launchCartridgeBoard);
        if (_cartridgeRam is { } file && file.Load(cartridge.Ram, "cartridgeRam file", "the cartridge's RAM"))
        {
            file.MarkSaved(cartridge.Ram);
        }

        return cartridge;
    }
}
