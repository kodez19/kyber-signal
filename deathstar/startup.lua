-- PROJECT DEATH STAR | startup launcher v2.4
-- Wait for the reactor multiblock and display to become available after boot.
-- No internet access needed once installed. Ctrl+T can cancel the wait.
if not fs.exists("/deathstar.lua") then
  print("Death Star missing: install /deathstar.lua first.")
  return
end
print("Death Star: waiting for reactor and monitor...")
while true do
  local reactor=peripheral.find("BigReactors-Reactor")
  local monitor=peripheral.find("monitor")
  if reactor and monitor and type(reactor.mbIsAssembled)=="function" then
    local ok,ready=pcall(reactor.mbIsAssembled)
    if ok and ready then break end
  end
  sleep(1)
end
shell.run("/deathstar.lua")
