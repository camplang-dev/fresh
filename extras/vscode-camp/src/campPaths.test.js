const assert = require("assert");
const test = require("node:test");
// The fake file system uses POSIX paths, on Windows too.
const path = require("path").posix;
const {
  createCompilerInvocation,
  detectCompilerFlavor,
  flavorFromHelp,
  forgetCompilerFlavor,
  createDebugConfiguration,
  createTestDebugConfiguration,
  findNearestCampBuild,
  getCompilerPath,
  getDebugAdapterPath,
  normalizeTestCommandArgument
} = require("./campPaths");

function fakeFs(files, directories = []) {
  const fileSet = new Set(files);
  const directorySet = new Set(directories);
  return {
    statSync(value) {
      return {
        isDirectory() {
          return directorySet.has(value);
        }
      };
    },
    existsSync(value) {
      return fileSet.has(value) || directorySet.has(value);
    },
    readdirSync(directory) {
      const prefix = directory.endsWith(path.sep) ? directory : directory + path.sep;
      const names = new Set();
      for (const file of fileSet) {
        if (file.startsWith(prefix)) {
          const rest = file.slice(prefix.length);
          if (rest.length > 0 && !rest.includes(path.sep)) {
            names.add(rest);
          }
        }
      }
      return Array.from(names);
    }
  };
}

test("derives campc and camp-dap beside camp-lsp", () => {
  assert.strictEqual(getCompilerPath("/repo/bin/camp-lsp", "darwin"), "/repo/bin/campc");
  assert.strictEqual(getDebugAdapterPath("", "/repo/bin/camp-lsp", "darwin"), "/repo/bin/camp-dap");
  assert.strictEqual(getCompilerPath("C:\\repo\\bin\\camp-lsp.exe", "win32"), "C:\\repo\\bin\\campc.exe");
  assert.strictEqual(getDebugAdapterPath("", "C:\\repo\\bin\\camp-lsp.exe", "win32"), "C:\\repo\\bin\\camp-dap.exe");
});

test("configured debug adapter path wins", () => {
  assert.strictEqual(getDebugAdapterPath("/custom/camp-dap", "/repo/bin/camp-lsp", "darwin"), "/custom/camp-dap");
});

test("finds nearest campbuild and builds launch config", () => {
  const source = "/work/app/src/main.camp";
  const project = "/work/app/app.campbuild";
  const fsImpl = fakeFs([source, project], ["/", "/work", "/work/app", "/work/app/src"]);
  assert.strictEqual(findNearestCampBuild(source, fsImpl, path), project);

  assert.deepStrictEqual(createDebugConfiguration(source, "camp", "lldb", fsImpl, path), {
    name: "Debug Camp",
    type: "camp",
    request: "launch",
    project,
    cwd: "/work/app",
    args: [],
    stopOnEntry: false,
    backend: "lldb"
  });
});

test("falls back to active camp file when no campbuild exists", () => {
  const source = "/work/tool/main.camp";
  const fsImpl = fakeFs([source], ["/", "/work", "/work/tool"]);
  assert.deepStrictEqual(createDebugConfiguration(source, "camp", "auto", fsImpl, path), {
    name: "Debug Camp",
    type: "camp",
    request: "launch",
    project: source,
    cwd: "/work/tool",
    args: [],
    stopOnEntry: false,
    backend: "auto"
  });
});

test("normalizes LSP test command arguments and builds test debug config", () => {
  const argument = normalizeTestCommandArgument({
    Project: "/work/app/app.campbuild",
    Cwd: "/work/app",
    Filter: "Tests::validCase",
    Sourcefile: "src/main.camp",
    Sourceline: 12
  });
  assert.deepStrictEqual(argument, {
    project: "/work/app/app.campbuild",
    cwd: "/work/app",
    filter: "Tests::validCase",
    sourcefile: "src/main.camp",
    sourceline: 12
  });

  assert.deepStrictEqual(createTestDebugConfiguration(argument, "gdb"), {
    name: "Debug Camp Test Tests::validCase",
    type: "camp",
    request: "launch",
    project: "/work/app/app.campbuild",
    cwd: "/work/app",
    args: [],
    stopOnEntry: false,
    backend: "gdb",
    testFilter: "Tests::validCase"
  });
});

test("flavorFromHelp recognises beta and treats everything else as bootstrap", () => {
  assert.strictEqual(flavorFromHelp("Usage: campc COMMAND [options] INPUT\n\nCommands:\n"), "beta");
  assert.strictEqual(flavorFromHelp("Description:\n  Camp compiler\n\nUsage:\n  campc [command] [options]\n"), "bootstrap");
  assert.strictEqual(flavorFromHelp(""), "bootstrap");
});

test("detectCompilerFlavor asks the compiler once per path", async () => {
  forgetCompilerFlavor();
  let calls = 0;
  const fake = (file, args, options, callback) => {
    calls++;
    callback(null, "Usage: campc COMMAND [options] INPUT\n", "");
  };
  assert.strictEqual(await detectCompilerFlavor("/x/campc", fake), "beta");
  assert.strictEqual(await detectCompilerFlavor("/x/campc", fake), "beta");
  assert.strictEqual(calls, 1);
  const missing = (file, args, options, callback) => callback(new Error("ENOENT"), "", "");
  assert.strictEqual(await detectCompilerFlavor("/y/campc", missing), "bootstrap");
  forgetCompilerFlavor();
});

test("bootstrap invocations keep the original command lines", () => {
  assert.deepStrictEqual(createCompilerInvocation("bootstrap", "build", "/p/p.campbuild", "/p"), { args: ["build", "/p/p.campbuild"] });
  assert.deepStrictEqual(createCompilerInvocation("bootstrap", "run", "/p/p.campbuild", "/p"), { args: ["run", "/p/p.campbuild"] });
  assert.deepStrictEqual(createCompilerInvocation("bootstrap", "cover", "/p/p.campbuild", "/p"),
    { args: ["cover", "/p/p.campbuild", "--coverage-format", "json"] });
});

test("beta build names a .wir output under bin and asks for the directory", () => {
  const invocation = createCompilerInvocation("beta", "build", path.join("/p", "demo.campbuild"), "/p", path);
  assert.deepStrictEqual(invocation, {
    args: ["build", path.join("/p", "demo.campbuild"), "-o", path.join("/p", "bin", "demo.wir")],
    outputDirectory: path.join("/p", "bin")
  });
});

test("beta run and test pass the project only; cover asks for json results", () => {
  assert.deepStrictEqual(createCompilerInvocation("beta", "run", "/p/demo.campbuild", "/p"), { args: ["run", "/p/demo.campbuild"] });
  assert.deepStrictEqual(createCompilerInvocation("beta", "test", "/p/demo.campbuild", "/p"), { args: ["test", "/p/demo.campbuild"] });
  assert.deepStrictEqual(createCompilerInvocation("beta", "cover", "/p/demo.campbuild", "/p"), { args: ["cover", "/p/demo.campbuild", "--coverage-format", "json"] });
});
