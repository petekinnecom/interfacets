import * as MRuby from "./test.mjs";

let mruby;

export async function init(clientSystemJson) {
  global.logs = [];
  global.console = {
    log: (...msgs) => {
      global.logs.push({
        type: "log",
        value: msgs.map(m => m.toString()).join(" ")
      });
    },
    error: (...msgs) => {
      global.logs.push({
        type: "error",
        value: msgs.map(m => m.toString()).join(" ")
      });
    },
  };

  mruby = await MRuby.default();

  const assets = clientSystemJson.assets;

  // Define ENV first, as mruby does not have an ENV constant by default
  mruby._ruby_eval(
    mruby.stringToNewUTF8("ENV = { 'DEFAULT_LOG_LEVEL' => 'debug' }"),
    mruby.stringToNewUTF8("env.rb")
  );

  // Let's find assets.rb from the const_map or direct lookup
  const assetsPath = assets.const_map["Interfacets::Client::Assets"][0];
  const assetsCode = assets.fs_map[assetsPath];

  // Eval assets.rb
  mruby._ruby_eval(
    mruby.stringToNewUTF8(assetsCode),
    mruby.stringToNewUTF8(assetsPath)
  );

  // Call Interfacets::Client::Assets.bootstrap
  mruby._ruby_call(
    mruby.stringToNewUTF8(JSON.stringify({
      receiver: "Interfacets::Client::Assets",
      method: "bootstrap",
      args: [assets]
    }))
  );
}

export function executeRuby(code) {
  global.evaluationResult = null;
  mruby._ruby_eval(
    mruby.stringToNewUTF8(code),
    mruby.stringToNewUTF8("test_eval.rb")
  );
  return global.evaluationResult;
}

export function getLogs() {
  const currentLogs = [...global.logs];
  global.logs = [];
  return currentLogs;
}
