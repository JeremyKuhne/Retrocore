// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Tests;

// The instructions of a file whose bytes are being edited.
public partial class MediaImagesTests
{
    /// <summary>
    ///  A file's own bytes come with the address they load at, and are listed and searched as they are being edited.
    /// </summary>
    [TestMethod]
    public void ListsEditedBytesAsInstructions()
    {
        string disk = Disk();
        JsonObject raw = View(disk, "MAZE", "raw");
        ((long?)raw["address"]).Should().Be(0x2000);
        ((bool?)raw["bigEndian"]).Should().BeFalse();

        // LDA #$00, JSR $2000, JSR $FDED and BNE $2000.
        byte[] edited = [0xA9, 0x00, 0x20, 0x00, 0x20, 0x20, 0xED, 0xFD, 0xD0, 0xF6];
        JsonArray? lines = _images.Disassemble(Edited(disk, edited))["lines"]?.AsArray();
        (lines?.Select(line => (string?)line?["text"])).Should().Equal("LDA #$00", "JSR $2000", "JSR $FDED", "BNE $2000");
        (lines?.Select(line => (int?)line?["target"])).Should().Equal(null, 0, null, 0);
        (lines?.Select(line => (string?)line?["kind"])).Should().OnlyContain(kind => kind == "code");

        // Only the lines with the bytes asked for, whole.
        JsonObject some = Edited(disk, edited);
        some["offset"] = 3;
        some["count"] = 3;
        JsonArray? part = _images.Disassemble(some)["lines"]?.AsArray();
        (part?.Select(line => (int?)line?["offset"])).Should().Equal(2, 5);

        Found(from: 0, backward: false, "jsr $????").Should().Be(2);
        Found(from: 3, backward: false, "JSR *").Should().Be(5);
        Found(from: 6, backward: false, "JSR *").Should().Be(2);
        Found(from: 1, backward: true, "JSR *").Should().Be(5);
        Found(from: 0, backward: false, "RTS").Should().BeNull();

        Action other = () => _images.Disassemble(new() { ["path"] = disk, ["file"] = "MAZE", ["data"] = "?" });
        other.Should().Throw<ArgumentException>();

        int? Found(int from, bool backward, string pattern)
        {
            JsonObject request = Edited(disk, edited);
            request["pattern"] = pattern;
            request["from"] = from;
            request["backward"] = backward;
            return (int?)_images.Find(request)["offset"];
        }
    }

    private static JsonObject Edited(string disk, byte[] data) => new()
    {
        ["path"] = disk,
        ["file"] = "MAZE",
        ["data"] = Convert.ToBase64String(data)
    };
}
