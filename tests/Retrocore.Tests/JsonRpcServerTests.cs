// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Hosting;
using System.Diagnostics;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the language server's JSON-RPC: answers by id, errors, notifications in order, and the lifecycle.
/// </summary>
[TestClass]
public sealed class JsonRpcServerTests
{
    /// <summary>
    ///  Each request gets its id back with the handler's result, a null result included.
    /// </summary>
    /// <returns>A task.</returns>
    [TestMethod]
    public async Task AnswersRequestsByTheirIds()
    {
        List<JsonObject> messages = await Serve(
            server =>
            {
                server.OnRequest("echo", parameters => new JsonObject { ["value"] = parameters.Int("value") });
                server.OnRequest("shutdown", (JsonObject? _) => (JsonNode?)null);
            },
            Request(1, "echo", new JsonObject { ["value"] = 5 }),
            Request("two", "shutdown", parameters: null),
            Notification("exit", parameters: null));

        JsonObject echo = messages.Single(message => message["id"]?.ToJsonString() == "1");
        echo.Object("result").Int("value").Should().Be(5);
        echo.String("jsonrpc").Should().Be("2.0");
        JsonObject shutdown = messages.Single(message => message["id"]?.ToJsonString() == "\"two\"");
        shutdown.ContainsKey("result").Should().BeTrue("a null result is still a result");
        shutdown["result"].Should().BeNull();
    }

    /// <summary>
    ///  An unknown request answers method not found; a handler that throws answers internal error with its message;
    ///  an unknown notification, such as a cancellation, is ignored.
    /// </summary>
    /// <returns>A task.</returns>
    [TestMethod]
    public async Task ReportsErrors()
    {
        List<JsonObject> messages = await Serve(
            server => server.OnRequest("fails", (Func<JsonObject?, JsonNode?>)(_ => throw new InvalidOperationException("no analysis"))),
            Request(1, "missing", parameters: null),
            Request(2, "fails", parameters: null),
            Notification("$/cancelRequest", new JsonObject { ["id"] = 1 }));

        messages.Should().HaveCount(2);
        messages.Single(message => message.Int("id") == 1).Object("error").Int("code").Should().Be(-32601);
        JsonObject failed = messages.Single(message => message.Int("id") == 2);
        failed.Object("error").Int("code").Should().Be(-32603);
        failed.Object("error").String("message").Should().Be("no analysis");
        failed.ContainsKey("result").Should().BeFalse();
    }

    /// <summary>
    ///  Cancelling a request stops its wait and replies with the LSP cancellation error for that request.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task CancelsAWaitingRequest()
    {
        using Process host = StartStdioServer();
        Stream input = host.StandardInput.BaseStream;
        var wire = new MessageFraming(host.StandardOutput.BaseStream, Stream.Null);
        try
        {
            input.Write(Request(1, "initialize", new JsonObject { ["capabilities"] = new JsonObject() }));
            input.Flush();
            (await ReadStdioReply(wire, 1).WaitAsync(TimeSpan.FromSeconds(30)))["error"].Should().BeNull();
            input.Write(Request(2, "workspace/symbol", new JsonObject { ["query"] = "ReadLowResCoordinates" }));
            input.Write(Notification("$/cancelRequest", new JsonObject { ["id"] = 2 }));
            input.Flush();

            JsonObject response = await ReadStdioReply(wire, 2).WaitAsync(TimeSpan.FromSeconds(5));
            response.Object("error").Int("code").Should().Be(-32800);
            input.Write(Notification("exit", parameters: null));
            input.Flush();
            await host.WaitForExitAsync().WaitAsync(TimeSpan.FromSeconds(5));
            host.ExitCode.Should().Be(0);
        }
        finally
        {
            if (!host.HasExited) { host.Kill(); }
        }
    }

    /// <summary>
    ///  Notifications run in the order they arrive, and diagnostics go out as LSP's notification.
    /// </summary>
    /// <returns>A task.</returns>
    [TestMethod]
    public async Task HandlesNotificationsInOrderAndPublishes()
    {
        List<string> seen = [];
        Diagnostic odd = new()
        {
            Range = new LspRange(1, 2, 1, 5),
            Severity = DiagnosticSeverity.Warning,
            Message = "odd"
        };

        List<JsonObject> messages = await Serve(
            server =>
            {
                server.OnNotification("note", parameters => seen.Add(parameters.String("text") ?? ""));
                server.OnNotification("publish", _ => server.PublishDiagnostics(new DocumentUri("file:///c%3A/a.asm"), [odd]));
            },
            Notification("note", new JsonObject { ["text"] = "a" }),
            Notification("note", new JsonObject { ["text"] = "b" }),
            Notification("publish", parameters: null),
            Notification("note", new JsonObject { ["text"] = "c" }));

        seen.Should().Equal("a", "b", "c");
        JsonObject published = messages.Should().ContainSingle().Subject;
        published.String("method").Should().Be("textDocument/publishDiagnostics");
        published.Object("params").String("uri").Should().Be("file:///c%3A/a.asm");
        JsonObject diagnostic = published.Object("params").Array("diagnostics")?[0] as JsonObject ?? [];
        diagnostic.Int("severity").Should().Be(2);
        diagnostic.Object("range").Object("end").Int("character").Should().Be(5);
    }

    /// <summary>
    ///  Exit ends the server; nothing after it is read.
    /// </summary>
    /// <returns>A task.</returns>
    [TestMethod]
    public async Task StopsAtExit()
    {
        List<JsonObject> messages = await Serve(
            server => server.OnRequest("echo", (JsonObject? _) => new JsonObject()),
            Notification("exit", parameters: null),
            Request(1, "echo", parameters: null));

        messages.Should().BeEmpty();
    }

    /// <summary>
    ///  The first workspace symbol request in a BASIC-only session finds SDK definitions in a cold server.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task FirstWorkspaceSymbolRequestWaitsForSdkDefinitions()
    {
        using Process host = StartStdioServer();
        using CancellationTokenSource timeout = new(TimeSpan.FromSeconds(90));
        Task<string> errors = host.StandardError.ReadToEndAsync(timeout.Token);
        MessageFraming wire = new(host.StandardOutput.BaseStream, Stream.Null);
        try
        {
            string uri = DocumentUri.FromFileSystemPath(Path.Join(AppContext.BaseDirectory, "WorkspaceSymbols.bas")).Text;
            Stream input = host.StandardInput.BaseStream;
            input.Write(Request(1, "initialize", new JsonObject { ["capabilities"] = new JsonObject() }));
            input.Write(Notification("initialized", []));
            input.Write(Notification("textDocument/didOpen", new JsonObject
            {
                ["textDocument"] = new JsonObject
                {
                    ["uri"] = uri,
                    ["languageId"] = LanguageHost.AppleSoftId,
                    ["version"] = 1,
                    ["text"] = "10 PRINT 1\n"
                }
            }));

            input.Write(Request(2, "workspace/symbol", new JsonObject { ["query"] = "ReadLowResCoordinates" }));
            input.Flush();
            JsonObject response = await ReadStdioReply(wire, 2).WaitAsync(timeout.Token);
            response["error"].Should().BeNull();
            (response.Array("result") ?? []).Select(symbol => symbol.String("name"))
                .Should().Equal("ReadLowResCoordinates");

            input.Write(Notification("exit", parameters: null));
            input.Flush();
            await host.WaitForExitAsync(timeout.Token);
            (await errors).Should().BeEmpty();
        }
        finally
        {
            if (!host.HasExited) { host.Kill(); }
        }
    }

    /// <summary>
    ///  A cold workspace search is cancelled on exit or end of input instead of holding the server open.
    /// </summary>
    /// <param name="notifyExit">Whether to send an exit notification rather than close stdin.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public async Task ServerExitCancelsAColdWorkspaceSearch(bool notifyExit)
    {
        using Process host = StartStdioServer();
        Stream input = host.StandardInput.BaseStream;
        var wire = new MessageFraming(host.StandardOutput.BaseStream, Stream.Null);
        try
        {
            input.Write(Request(1, "initialize", new JsonObject { ["capabilities"] = new JsonObject() }));
            input.Flush();
            (await ReadStdioReply(wire, 1).WaitAsync(TimeSpan.FromSeconds(30)))["error"].Should().BeNull();
            input.Write(Request(2, "workspace/symbol", new JsonObject { ["query"] = "ReadLowResCoordinates" }));
            input.Write(Request(3, "shutdown", parameters: null));
            input.Flush();
            (await ReadStdioReply(wire, 3).WaitAsync(TimeSpan.FromSeconds(30)))["error"].Should().BeNull();
            if (notifyExit)
            {
                input.Write(Notification("exit", parameters: null));
                input.Flush();
            }
            else
            {
                host.StandardInput.Close();
            }

            using CancellationTokenSource deadline = new(TimeSpan.FromSeconds(5));
            await host.WaitForExitAsync(deadline.Token);
            host.ExitCode.Should().Be(0);
            JsonObject search = await ReadStdioReply(wire, 2).WaitAsync(deadline.Token);
            search.Object("error").Int("code").Should().Be(-32800);
        }
        finally
        {
            if (!host.HasExited) { host.Kill(); }
        }
    }

    /// <summary>
    ///  The actual stdio server completes W65C816 instructions and uses assembled bytes, not 6502 help, in hover.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task W65C816StdioCompletesAndHoversInItsOwnCpu()
    {
        TimeSpan timeout = TimeSpan.FromSeconds(30);
        using Process host = StartStdioServer();
        Stream input = host.StandardInput.BaseStream;
        Task<string> errors = host.StandardError.ReadToEndAsync();
        MessageFraming wire = new(host.StandardOutput.BaseStream, Stream.Null);
        try
        {
            Send(Request(1, "initialize", new JsonObject { ["capabilities"] = new JsonObject() }));
            (await Read(message => message.Int("id") == 1)).Object("result").Object("capabilities")
                .Bool("hoverProvider").Should().BeTrue();

            Send(Notification("initialized", []));

            string path = Path.Join(AppContext.BaseDirectory, $"W65C816Stdio-{Guid.NewGuid():N}.asm");
            string uri = DocumentUri.FromFileSystemPath(path).Text;
            Open(uri, ".cpu W65C816\n.section Program, $128000, 8, 0, 1\n.if 0\n.cpu Mos6502\n.endif\n    lda l:$123456\n    jml $128000");

            JsonObject? published = (await Read(message => message.String("method") == "textDocument/publishDiagnostics")).Object("params");
            published.String("uri").Should().Be(uri);
            published.Array("diagnostics").Should().BeEmpty();

            Send(Request(2, "textDocument/completion", Position(uri, 6, 4)));
            JsonArray completions = (await Reply(2)).Array("result") ?? [];
            completions.Select(item => item.String("label")).Should().Contain(["jml", "sep", ".cpu"]).And.NotContain("lax");

            Send(Request(3, "textDocument/hover", Position(uri, 5, 5)));
            string? hover = (await Reply(3)).Object("result").Object("contents").String("value");
            hover.Should().Be("`$128000`: `AF 56 34 12` (4 bytes)");

            JsonObject modes = new()
            {
                ["cpu"] = "W65C816",
                ["mnemonic"] = "LDA"
            };

            Send(Request(4, "retrocore/instructionModes", modes));
            (await Reply(4)).Object("result").String("markdown").Should().BeNull();

            string emptyUri = DocumentUri.FromFileSystemPath(Path.ChangeExtension(path, ".empty.asm")).Text;
            Open(emptyUri, ".if 0\n.cpu W65C816\n.endif\n    ");
            _ = await Read(message => message.String("method") == "textDocument/publishDiagnostics"
                && message.Object("params").String("uri") == emptyUri);

            Send(Request(5, "textDocument/completion", Position(emptyUri, 3, 4)));
            JsonArray inactive = (await Reply(5)).Array("result") ?? [];
            inactive.Select(item => item.String("label")).Should().Contain("lda").And.NotContain(["jml", "sep"]);

            Send(Request(6, "shutdown", parameters: null));
            _ = await Reply(6);
            Send(Notification("exit", parameters: null));
            await host.WaitForExitAsync().WaitAsync(timeout);
            host.ExitCode.Should().Be(0);
            (await errors).Should().BeEmpty();

            void Open(string sourceUri, string text) => Send(Notification("textDocument/didOpen", new JsonObject
            {
                ["textDocument"] = new JsonObject
                {
                    ["uri"] = sourceUri,
                    ["languageId"] = LanguageHost.LanguageId,
                    ["version"] = 1,
                    ["text"] = text
                }
            }));

            static JsonObject Position(string sourceUri, int line, int character) => new()
            {
                ["textDocument"] = new JsonObject { ["uri"] = sourceUri },
                ["position"] = new JsonObject { ["line"] = line, ["character"] = character }
            };
        }
        finally
        {
            if (!host.HasExited)
            {
                host.Kill();
                await host.WaitForExitAsync().WaitAsync(timeout);
            }
        }

        void Send(byte[] message)
        {
            input.Write(message);
            input.Flush();
        }

        async Task<JsonObject> Reply(int id)
        {
            JsonObject response = await Read(message => message.Int("id") == id);
            response["error"].Should().BeNull();
            response.ContainsKey("result").Should().BeTrue();
            return response;
        }

        Task<JsonObject> Read(Func<JsonObject, bool> matches) => Task.Run(() =>
        {
            while (wire.Read() is { } message)
            {
                if (matches(message)) { return message; }
            }

            throw new AssertFailedException("The language server closed stdout before replying.");
        }).WaitAsync(timeout);
    }

    private static Process StartStdioServer() => Process.Start(new ProcessStartInfo("dotnet")
    {
        ArgumentList = { typeof(LanguageHost).Assembly.Location, "--language-server" },
        RedirectStandardInput = true,
        RedirectStandardOutput = true,
        RedirectStandardError = true,
        UseShellExecute = false,
        CreateNoWindow = true
    }) ?? throw new AssertFailedException("Could not start the language server.");

    private static Task<JsonObject> ReadStdioReply(MessageFraming wire, int id) => Task.Run(() =>
    {
        while (wire.Read() is { } message)
        {
            if (message.Int("id") == id) { return message; }
        }

        throw new AssertFailedException($"The language server closed stdout without answering request {id}.");
    });

    private static async Task<List<JsonObject>> Serve(Action<JsonRpcServer> register, params byte[][] messages)
    {
        MemoryStream output = new();
        JsonRpcServer server = new(new MemoryStream([.. messages.SelectMany(message => message)]), output);
        register(server);
        await server.Run();
        List<JsonObject> written = [];
        MessageFraming framing = new(new MemoryStream(output.ToArray()), Stream.Null);
        while (framing.Read() is { } message) { written.Add(message); }
        return written;
    }

    private static byte[] Request(JsonNode id, string method, JsonObject? parameters) =>
        Frame(new JsonObject { ["jsonrpc"] = "2.0", ["id"] = id, ["method"] = method, ["params"] = parameters });

    private static byte[] Notification(string method, JsonObject? parameters) =>
        Frame(new JsonObject { ["jsonrpc"] = "2.0", ["method"] = method, ["params"] = parameters });

    private static byte[] Frame(JsonObject message)
    {
        byte[] json = Encoding.UTF8.GetBytes(message.ToJsonString());
        return [.. Encoding.ASCII.GetBytes($"Content-Length: {json.Length}\r\n\r\n"), .. json];
    }
}
