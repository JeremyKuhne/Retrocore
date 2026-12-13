// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Sending characters into a machine's serial ports through the debug protocol: <c>retro/device</c>'s <c>send</c>
///  and <c>stopSending</c> on the Color Computer's serial I/O port and RS-232 Pak.
/// </summary>
[TestClass]
public class SerialInputProtocolTests
{
    /// <summary>
    ///  Both ports offer <c>send</c>; text goes with its line endings as CR, a file as its bytes or as text, characters
    ///  with no byte are left out and counted, <c>stopSending</c> forgets what waits, and what is sent drains as the
    ///  machine runs.
    /// </summary>
    [TestMethod]
    public void CocoPortsTakeTextAndFiles()
    {
        string folder = Path.Join(Path.GetTempPath(), $"serial-input-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "coco",
                ["model"] = "coco2",
                ["serialCable"] = "line",
                ["rs232Pak"] = true,
                ["stopOnEntry"] = true,
                ["speed"] = "max",
                ["sound"] = "off"
            });

            client.Request("configurationDone", []);
            client.Event("stopped");

            JsonObject devices = client.Request("retro/devices", []);
            foreach (string id in (string[])["serial", "rs232"])
            {
                JsonObject port = Device(devices, id);
                (port.Array("operations") ?? []).Select(node => node?.GetValue<string>()).Should().Contain("send");
                JsonObject input = port.Object("input") ?? throw new AssertFailedException($"{id} has no input.");
                input.Int("pending").Should().Be(0);
                input["refusal"].Should().BeNull();
            }

            // CR LF, LF and CR each go as one CR; é is a byte, the emoji is not.
            JsonObject answer = Send(client, "serial", new() { ["text"] = "A\r\nB\nC\ré😀" });
            answer.Int("sent").Should().Be(7);
            answer.Int("skipped").Should().Be(1);
            answer.Int("pending").Should().Be(7);
            Device(answer, "serial").Object("input")?.Int("pending").Should().Be(7, "the answer carries the devices");

            client.Request("retro/device", new JsonObject { ["id"] = "serial", ["action"] = "stopSending" });
            Pending(client, "serial").Should().Be(0);

            // A file goes as its bytes, or with asText as text.
            string file = Path.Join(folder, "hello.txt");
            File.WriteAllBytes(file, "10 PRINT\n"u8.ToArray());
            Send(client, "rs232", new() { ["path"] = file }).Int("sent").Should().Be(9);
            Send(client, "rs232", new() { ["path"] = file, ["asText"] = true }).Int("pending").Should().Be(18);

            // The pak's ACIA is off until a program sets it up, so what is sent to it waits; the serial I/O port's line
            // carries what is sent at its baud rate whether or not anything reads it.
            Send(client, "serial", new() { ["text"] = "XYZ" });
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            DateTime limit = DateTime.UtcNow + TimeSpan.FromSeconds(30);
            while (Pending(client, "serial") != 0)
            {
                DateTime.UtcNow.Should().BeBefore(limit, "three characters at 600 baud take 50 ms of the machine's time");
                Thread.Sleep(20);
            }

            Pending(client, "rs232").Should().Be(18);
            client.Request("pause", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped");

            // A file too big to send is refused before anything is queued.
            string big = Path.Join(folder, "big.bin");
            File.WriteAllBytes(big, new byte[MediaActions.MaximumSendFile + 1]);
            JsonObject tooBig = new() { ["id"] = "rs232", ["action"] = "send", ["path"] = big };
            client.Fails("retro/device", tooBig).Should().Contain("takes files of up to");
            JsonObject nothing = new() { ["id"] = "rs232", ["action"] = "send" };
            client.Fails("retro/device", nothing).Should().Contain("text or path is required");
            Pending(client, "rs232").Should().Be(18);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The serial I/O port on a printer's cable, the default, carries nothing to the machine: it says why, and a send
    ///  is refused with that reason.
    /// </summary>
    [TestMethod]
    public void PrinterCableRefusesToSend()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "coco",
            ["model"] = "coco2",
            ["stopOnEntry"] = true,
            ["sound"] = "off"
        });

        client.Request("configurationDone", []);
        client.Event("stopped");
        JsonObject devices = client.Request("retro/devices", []);
        string? refusal = Device(devices, "serial").Object("input")?.String("refusal");
        refusal.Should().Contain("serialCable");
        devices.Array("devices")?.OfType<JsonObject>().Select(device => device.String("id")).Should().NotContain("rs232");

        JsonObject send = new() { ["id"] = "serial", ["action"] = "send", ["text"] = "A" };
        client.Fails("retro/device", send).Should().Contain("printer's cable");
        Pending(client, "serial").Should().Be(0);
    }

    /// <summary>
    ///  A watched port's output comes as <c>retro/serial</c> events: a 6809 program on the RS-232 Pak says READY, and
    ///  sends back what the host sends it.
    /// </summary>
    [TestMethod]
    public void WatchedPakSendsWhatAProgramSends()
    {
        string folder = Path.Join(Path.GetTempPath(), $"serial-watch-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            string source = Path.Join(folder, "echo.asm");
            File.WriteAllText(source, Echo);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "coco",
                ["model"] = "coco2",
                ["rs232Pak"] = true,
                ["source"] = source,
                ["stopOnEntry"] = true,
                ["speed"] = "max",
                ["sound"] = "off"
            });

            client.Request("configurationDone", []);
            client.Event("stopped");
            client.Request("retro/device", Watch(watching: true));
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            Watched(client, "READY\r").Should().Be("READY\r");

            Send(client, "rs232", new() { ["text"] = "PING\n" });
            Watched(client, "PING\r").Should().Be("PING\r", "the program sends back what it got, the line ending as CR");

            client.Request("retro/device", Watch(watching: false));
            Send(client, "rs232", new() { ["text"] = "QUIET" });
            client.NoEvent("retro/serial", TimeSpan.FromSeconds(1));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // A 6809 program that sets the RS-232 Pak's 6551 to 9600 baud, 8 bits, says READY and then sends back each
    // character it receives.
    private const string Echo = """
        .cpu M6809
        .org $3000
        START:  orcc #$50
                lda #$1E
                sta $FF6B
                lda #$0B
                sta $FF6A
                leax HELLO,pcr
        SAY:    lda ,x+
                beq ECHO
                bsr PUT
                bra SAY
        ECHO:   lda $FF69
                bita #$08
                beq ECHO
                lda $FF68
                bsr PUT
                bra ECHO
        PUT:    ldb $FF69
                bitb #$10
                beq PUT
                sta $FF68
                rts
        HELLO:  .byte "READY", 13, 0
        """;

    private static JsonObject Watch(bool watching) => new()
    {
        ["id"] = "rs232",
        ["action"] = "watch",
        ["watching"] = watching
    };

    // What the rs232 port sends, from its retro/serial events, until there is as much as wanted.
    private static string Watched(DapTestClient client, string wanted)
    {
        string text = "";
        while (text.Length < wanted.Length)
        {
            JsonObject output = client.Event("retro/serial");
            output.String("id").Should().Be("rs232");
            text += System.Text.Encoding.Latin1.GetString(Convert.FromBase64String(output.String("data") ?? ""));
        }

        return text;
    }

    private static JsonObject Send(DapTestClient client, string id, JsonObject args)
    {
        args["id"] = id;
        args["action"] = "send";
        return client.Request("retro/device", args);
    }

    private static int Pending(DapTestClient client, string id) =>
        Device(client.Request("retro/devices", []), id).Object("input")?.Int("pending")
            ?? throw new AssertFailedException($"{id} has no input.");

    private static JsonObject Device(JsonObject body, string id) =>
        (body.Array("devices") ?? []).OfType<JsonObject>().First(device => device.String("id") == id);
}
