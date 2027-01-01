// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as path from "node:path";
import { test } from "node:test";
import { runsHost, runtimeVersion } from "../dotnetRuntime";

test("a runtime of the host's major version runs it, and the ASP.NET one or another major does not", () => {
    assert.equal(runsHost("Microsoft.NETCore.App 10.0.16 [/usr/lib/dotnet]\r\nMicrosoft.NETCore.App 11.0.0 [/usr/lib/dotnet]\r\n"), true);
    assert.equal(runsHost("Microsoft.NETCore.App 11.1.2 [/usr/lib/dotnet]"), true);
    assert.equal(runsHost("Microsoft.AspNetCore.App 11.0.0 [/usr/lib/dotnet]\nMicrosoft.NETCore.App 10.0.16 [/usr/lib/dotnet]"), false);
    assert.equal(runsHost("Microsoft.NETCore.App 12.0.0 [/usr/lib/dotnet]"), false);
    assert.equal(runsHost("Microsoft.NETCore.App 11.0.0-rc.1.25451.107 [/usr/lib/dotnet]"), false);
    assert.equal(runsHost(""), false);
});

test("the version is the one the host is built for", () => {
    const project = fs.readFileSync(path.join(__dirname, "../../../src/Retrocore.Debug/Retrocore.Debug.csproj"), "utf8");
    assert.ok(project.includes(`<TargetFramework>net${runtimeVersion}</TargetFramework>`));
});
