// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The 3.5 controller that runs Apple's firmware, as a launch installs it and a debugger sees it.
/// </summary>
[TestClass]
public sealed class SuperDriveLaunchTests
{
    private const string ThreadName = "3.5 controller 65C02";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  disk35Mode hardware puts the card in the launch's slot with its images in the drives, and saves it as its own
    ///  kind of card.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheLaunchInstallsTheCardWithItsDisks()
    {
        string image = Path.Join(Path.GetTempPath(), $"superdrive-{Guid.NewGuid():N}.po");
        File.WriteAllBytes(image, new byte[800 * 1024]);
        try
        {
            using DapTestClient client = new();
            Launch(client, Arguments(image));
            JsonObject body = client.Request("retro/devices", []);
            JsonObject[] drives = [.. (body.Array("devices") ?? []).OfType<JsonObject>()
                .Where(device => (device.String("id") ?? "").StartsWith("disk35", StringComparison.Ordinal))];

            drives.Select(drive => drive.String("id")).Should().Equal("disk35d1", "disk35d2");
            drives[0].Object("media").String("label").Should().Be(image);
            drives[1]["media"].Should().BeNull();
            body.Object("configuration").Object("cards").String("5").Should().Be("superDrive");
            (body.Array("hardware") ?? []).OfType<JsonObject>()
                .Single(row => row.String("id") == "slot5")
                .String("value").Should().Be("3.5 disk controller (Apple's firmware)");

            client.Request("retro/device", new()
            {
                ["id"] = "disk35d1",
                ["action"] = "eject"
            });

            Drive(client, "disk35d1")["media"].Should().BeNull();
            client.Request("retro/device", new()
            {
                ["id"] = "disk35d2",
                ["action"] = "insert",
                ["path"] = image
            });

            Drive(client, "disk35d2").Object("media").String("label").Should().Be(image);
        }
        finally
        {
            File.Delete(image);
        }
    }

    /// <summary>
    ///  A saved machine moves the card to its slot, and the launch's kind of card stays, whichever was saved.
    /// </summary>
    /// <param name="saved">The kind saved.</param>
    [TestMethod]
    [DataRow("superDrive")]
    [DataRow("disk35")]
    [Timeout(120000)]
    public void ASavedMachineMovesTheCardAndKeepsTheLaunchesKind(string saved)
    {
        using DapTestClient client = new();
        JsonObject arguments = Arguments();
        arguments["machineState"] = new JsonObject
        {
            ["cards"] = new JsonObject
            {
                ["2"] = saved,
                ["5"] = "empty"
            }
        };

        Launch(client, arguments);
        JsonObject? cards = client.Request("retro/devices", []).Object("configuration").Object("cards");
        cards.String("2").Should().Be("superDrive");
        cards.String("5").Should().Be("empty");
        Threads(client).Should().ContainKey(ThreadName);
    }

    /// <summary>
    ///  Stopped, the card's processor is a thread whose stack is in the firmware's source and whose memory is the card's.
    ///  A breakpoint in the firmware stops the machine on that thread, and a step there goes to its next line.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheCardsProcessorIsAThread()
    {
        using DapTestClient client = new();
        Launch(client, Arguments());
        int card = Threads(client)[ThreadName];
        JsonObject set = BreakAtMainLoop(client, out int loop);
        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>() ?? false).Should().BeTrue();
        client.Request("continue", new() { ["threadId"] = 1 });
        JsonObject stopped = client.Event("stopped");
        stopped.Int("threadId").Should().Be(card);
        stopped.String("reason").Should().Be("breakpoint");
        JsonObject top = TopFrame(client, card);
        top.Int("line").Should().Be(loop);
        top.String("instructionPointerReference").Should().StartWith("disk35:");
        for (int line = loop + 1; line <= loop + 2; line++)
        {
            client.Request("next", new() { ["threadId"] = card });
            client.Event("stopped").Int("threadId").Should().Be(card);
            TopFrame(client, card).Int("line").Should().Be(line);
        }

        // The slot page the card gives the host starts LDX #$20.
        JsonObject memory = client.Request("readMemory", new()
        {
            ["memoryReference"] = "disk35:0x7B00",
            ["count"] = 2
        });

        Convert.FromBase64String(memory.String("data") ?? "").Should().Equal(0xA2, 0x20);
        TopFrame(client, 1).String("instructionPointerReference").Should().NotStartWith("disk35:");
    }

    /// <summary>
    ///  Taking the card out ends its thread, and putting it in starts one.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheThreadComesAndGoesWithTheCard()
    {
        using DapTestClient client = new();
        Launch(client, Arguments());
        Threads(client).Should().ContainKey(ThreadName);
        client.Request("retro/hardware", new()
        {
            ["id"] = "slot5",
            ["action"] = "removeCard"
        });

        Threads(client).Should().NotContainKey(ThreadName);
        client.Request("retro/hardware", new()
        {
            ["id"] = "slot5",
            ["action"] = "addSuperDrive"
        });

        Threads(client).Should().ContainKey(ThreadName);
        client.Fails("retro/hardware", new()
        {
            ["id"] = "slot2",
            ["action"] = "addDisk35"
        }).Should().Contain("already in slot 5");
    }

    /// <summary>
    ///  A breakpoint set in the firmware's source before the card is there stops the card's processor once the card goes
    ///  in.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void ACardAddedLaterHasItsSource()
    {
        using DapTestClient client = new();
        JsonObject arguments = Arguments();
        arguments.Remove("disk35");
        arguments.Remove("disk35Mode");
        arguments.Remove("disk35Images");
        Launch(client, arguments);
        JsonObject set = BreakAtMainLoop(client, out int line);
        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>() ?? true).Should().BeFalse();
        client.Request("retro/hardware", new()
        {
            ["id"] = "slot5",
            ["action"] = "addSuperDrive"
        });

        int card = Threads(client)[ThreadName];
        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").Int("threadId").Should().Be(card);
        TopFrame(client, card).Int("line").Should().Be(line);
    }

    // Sets a breakpoint at the first instruction of the firmware's main loop.
    private static JsonObject BreakAtMainLoop(DapTestClient client, out int line)
    {
        string path = Path.Join(Inputs, "Apple2", "Disk35", "Disk35Card.asm");
        string[] lines = File.ReadAllLines(path);
        line = Array.FindIndex(lines, text => text.StartsWith(".proc MainLoop", StringComparison.Ordinal)) + 2;
        line.Should().BeGreaterThan(1);
        return client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject
            {
                ["line"] = line
            })
        });
    }

    private static JsonObject Arguments(params string[] images) => new()
    {
        ["machine"] = "apple2",
        ["model"] = "iie-enhanced",
        ["sdkRoms"] = Inputs,
        ["disk35"] = 5,
        ["disk35Mode"] = "hardware",
        ["disk35Images"] = new JsonArray([.. images.Select(image => (JsonNode)image)]),
        ["controllers"] = false,
        ["stopOnEntry"] = true,
        ["speed"] = "max",
        ["sound"] = "off"
    };

    private static void Launch(DapTestClient client, JsonObject arguments)
    {
        client.Request("initialize", []);
        client.Request("launch", arguments);
        client.Request("configurationDone", []);
        client.Event("stopped");
    }

    private static JsonObject Drive(DapTestClient client, string id) =>
        (client.Request("retro/devices", []).Array("devices") ?? []).OfType<JsonObject>().Single(device => device.String("id") == id);

    private static Dictionary<string, int> Threads(DapTestClient client) =>
        (client.Request("threads", [])["threads"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .ToDictionary(thread => thread.String("name") ?? "", thread => thread.Int("id") ?? 0);

    private static JsonObject TopFrame(DapTestClient client, int thread) =>
        (client.Request("stackTrace", new() { ["threadId"] = thread })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .First();
}
