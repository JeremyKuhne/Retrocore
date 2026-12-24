// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.ComponentModel;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The LocalTalk cable on the printer port, which the target opens and closes.
internal sealed partial class MacDebugTarget
{
    private LocalTalkUdpCable? _localTalk;
    private bool? _localTalkNetwork;

    // Whether LocalTalk reaches the local network, or null for none.
    private static bool? LocalTalkNetwork(JsonObject args)
    {
        bool? network = args.String("localTalk") switch
        {
            null or "none" => null,
            "computer" => false,
            "network" => true,
            { } other =>
                throw new ArgumentException($"localTalk is \"none\", \"computer\" or \"network\", not \"{other}\".")
        };

        if (network is not null && LaunchPrinter.IsWanted(PrinterArguments(args)))
        {
            throw new ArgumentException("LocalTalk and a printer both go on the printer port: leave one out.");
        }

        return network;
    }

    // Before there was more than one printer, the option for the ImageWriter was imageWriter.
    private static JsonObject PrinterArguments(JsonObject args)
    {
        if (args.String("printer") is not null || args.Bool("imageWriter") != true)
        {
            return args;
        }

        JsonObject named = (JsonObject)args.DeepClone();
        named["printer"] = "imagewriter";
        return named;
    }

    // Puts a LocalTalk box on the printer port and connects it to a cable.
    private void ConnectLocalTalk(bool network)
    {
        // A socket's and the network list's errors are both this.
        try
        {
            _localTalk = new(network);
        }
        catch (Win32Exception e)
        {
            int port = network ? LocalTalkUdpCable.NetworkPort : LocalTalkUdpCable.ComputerPort;
            throw new ArgumentException($"LocalTalk can't open the network, UDP port {port}: {e.Message}", e);
        }

        _machine.Bus.ConnectLocalTalk(_localTalk);
    }

    private HardwareRow LocalTalkRow() => new(
        "localTalk",
        "LocalTalk",
        _localTalkNetwork switch
        {
            null => "None",
            false => "This computer",
            true => "Local network"
        },
        "The launch's localTalk option connects the printer port to other Macintoshes, over UDP.");

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Disconnects the LocalTalk cable.
    ///  </para>
    /// </remarks>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { _localTalk?.Dispose(); }
    }
}
