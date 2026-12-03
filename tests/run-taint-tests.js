// Run with Node and an installed fengari module (or pass its absolute path).
const fs = require('fs');
const path = require('path');
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require(process.argv[2] || 'fengari');
const suite = process.env.JMO_SUITE_ROOT || path.resolve(__dirname, '..');
const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
function fail() { throw new Error(to_jsstring(lua.lua_tostring(L, -1))); }
for (const file of fs.readdirSync(suite).filter(f => f.endsWith('.lua'))) {
  const source = fs.readFileSync(path.join(suite, file));
  if (lauxlib.luaL_loadbuffer(L, source, source.length, to_luastring(file)) !== lua.LUA_OK) fail();
  lua.lua_pop(L, 1);
}
if (lauxlib.luaL_loadfile(L, to_luastring(path.join(__dirname, 'taint.lua'))) !== lua.LUA_OK) fail();
lua.lua_pushstring(L, to_luastring(suite.replace(/\\/g, '/')));
lua.lua_pushboolean(L, process.argv.includes('--benchmark'));
if (lua.lua_pcall(L, 2, 0, 0) !== lua.LUA_OK) fail();
if (lauxlib.luaL_loadfile(L, to_luastring(path.join(__dirname, 'macro-builder.lua'))) !== lua.LUA_OK) fail();
lua.lua_pushstring(L, to_luastring(suite.replace(/\\/g, '/')));
if (lua.lua_pcall(L, 1, 0, 0) !== lua.LUA_OK) fail();
if (lauxlib.luaL_loadfile(L, to_luastring(path.join(__dirname, 'friendly-plates.lua'))) !== lua.LUA_OK) fail();
lua.lua_pushstring(L, to_luastring(suite.replace(/\\/g, '/')));
if (lua.lua_pcall(L, 1, 0, 0) !== lua.LUA_OK) fail();
if (lauxlib.luaL_loadfile(L, to_luastring(path.join(__dirname, 'mana-bar.lua'))) !== lua.LUA_OK) fail();
lua.lua_pushstring(L, to_luastring(suite.replace(/\\/g, '/')));
if (lua.lua_pcall(L, 1, 0, 0) !== lua.LUA_OK) fail();
if (lauxlib.luaL_loadfile(L, to_luastring(path.join(__dirname, 'weapon-stones.lua'))) !== lua.LUA_OK) fail();
lua.lua_pushstring(L, to_luastring(suite.replace(/\\/g, '/')));
if (lua.lua_pcall(L, 1, 0, 0) !== lua.LUA_OK) fail();
if (lauxlib.luaL_loadfile(L, to_luastring(path.join(__dirname, 'reminder-snooze.lua'))) !== lua.LUA_OK) fail();
lua.lua_pushstring(L, to_luastring(suite.replace(/\\/g, '/')));
if (lua.lua_pcall(L, 1, 0, 0) !== lua.LUA_OK) fail();
if (lauxlib.luaL_loadfile(L, to_luastring(path.join(__dirname, 'nameplate-dr.lua'))) !== lua.LUA_OK) fail();
lua.lua_pushstring(L, to_luastring(suite.replace(/\\/g, '/')));
if (lua.lua_pcall(L, 1, 0, 0) !== lua.LUA_OK) fail();
if (lauxlib.luaL_loadfile(L, to_luastring(path.join(__dirname, 'whats-new.lua'))) !== lua.LUA_OK) fail();
lua.lua_pushstring(L, to_luastring(suite.replace(/\\/g, '/')));
if (lua.lua_pcall(L, 1, 0, 0) !== lua.LUA_OK) fail();
console.log('All addon Lua files parsed; addon regression checks passed.');
