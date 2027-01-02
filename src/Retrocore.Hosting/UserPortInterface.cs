// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What a launched VIC-20, 64 or 128 has on its user port, from its <c>userPort</c>, as the debugger shows it.
/// </summary>
internal static class UserPortInterface
{
    /// <summary>
    ///  Connects what a launch asks for: an RS-232 interface, whose other end runs at <c>serialBaud</c>.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="connect">Connects the interface, given the baud rate.</param>
    /// <exception cref="ArgumentException">An option is invalid.</exception>
    internal static void Connect(JsonObject args, Action<int> connect)
    {
        bool isRs232 = (args.String("userPort") ?? "none") switch
        {
            "none" => false,
            "rs232" => true,
            _ => throw new ArgumentException("userPort must be none or rs232.")
        };

        int baud = args.Int("serialBaud") ?? UserPortRs232.DefaultBaudRate;
        if (baud is < UserPortRs232.LowestBaudRate or > UserPortRs232.HighestBaudRate)
        {
            throw new ArgumentException(
                $"serialBaud must be {UserPortRs232.LowestBaudRate} to {UserPortRs232.HighestBaudRate}.");
        }

        if (isRs232) { connect(baud); }
    }

    /// <summary>
    ///  Gets the Machine view's row.
    /// </summary>
    /// <param name="rs232">The interface, or null for none.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(UserPortRs232? rs232) => new(
        "userPort",
        "User port",
        rs232 is null ? "empty" : $"RS-232 interface, {rs232.BaudRate} baud",
        "The launch's userPort option: none, or rs232 for an RS-232 interface, which programs use as device 2. What it "
            + "sends goes to a file named with Record or to a terminal, whose typing it takes, at the launch's serialBaud, "
            + "which has to be the program's rate too.",
        rs232 is null ? null : [rs232.Device.Id]);
}
