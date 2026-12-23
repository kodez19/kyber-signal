-- PROJECT DEATH STAR | v2.5
-- Kyber Signal / Coruscant / December 2026
-- Developed for kodez19 & Alex, with Nova.
-- CC:Tweaked + BigReactors-Reactor (passive, FE-producing reactor).
-- Original design; inspired by classic ComputerCraft reactor controllers.
-- First launch is MANUAL; later launches restore the saved operating mode.
-- Install as /deathstar.lua, and use /startup.lua to launch at boot.

local VERSION = "2.5"
local R = assert(peripheral.find("BigReactors-Reactor"), "Connect the reactor computer port.")
local M = assert(peripheral.find("monitor"), "Connect the monitor wall.")
local monitorName = peripheral.getName(M)
local C = colors
local colored = M.isColor()
local mode, page, alive = "MANUAL", "main", true
local low, high, warnTemp = 20, 90, 1400
local goal, configNotice = 50, "Settings loaded."
local pollInterval, rodInterval, screenInterval = 0.25, 0.5, 1
local lastCharge, lastSample, lastRod, lastEval, trend = nil, nil, nil, nil, 0
local notice, fault = "Ready. Manual control.", nil
local buttons, history = {}, {}
local W,H
local CFG = "/deathstar.cfg"
local STATE = "/deathstar.state"
local savedActive, resumePending, stateError = nil, false, nil

local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function round(n) return math.floor(n+0.5) end
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function num(n,label)
  assert(finite(n), "Invalid reading: "..label)
  return n
end
local function percent(a,b) return b>0 and clamp(a/b*100,0,100) or 0 end
local function short(n)
  local a=math.abs(n)
  if a>=1e9 then return string.format("%.2fG",n/1e9)
  elseif a>=1e6 then return string.format("%.2fM",n/1e6)
  elseif a>=1e3 then return string.format("%.2fk",n/1e3)
  else return string.format("%.1f",n) end
end
local function normalizeGoal()
  goal=clamp(round(goal),1,100)
end
local function loadConfig()
  if not fs.exists(CFG) then return end
  local f=assert(fs.open(CFG,"r")); local raw=f.readAll(); f.close()
  local ok,v=pcall(textutils.unserialize,raw)
  if ok and type(v)=="table" then
    if finite(v.low) and finite(v.high) and v.low>=0 and v.high<=100 and v.high-v.low>=5 then
      low,high=round(v.low),round(v.high)
      -- Migrate the original untouched default; preserve other custom settings.
      if not v.version and low==20 and high==95 then high=90 end
    end
    if finite(v.warnTemp) and v.warnTemp>=500 and v.warnTemp<=5000 then warnTemp=round(v.warnTemp) end
    if finite(v.goal) then goal=v.goal end
    normalizeGoal()
  end
end
local function saveConfig()
  local ok,err=pcall(function()
    local f=assert(fs.open(CFG,"w")); f.write(textutils.serialize({version=VERSION,low=low,high=high,warnTemp=warnTemp,goal=goal})); f.close()
  end)
  configNotice=ok and "Settings saved." or ("Save failed: "..tostring(err))
  notice=configNotice
end
pcall(loadConfig)

-- Keep operating mode independent of unsaved settings.
-- Only write on mode/fault/power-state changes, not on each sample.
local function persistState()
  local ok,err=pcall(function()
    local f=assert(fs.open(STATE..".tmp","w"))
    f.write(textutils.serialize({version=VERSION,mode=mode,active=savedActive,fault=fault}))
    f.close()
    if fs.exists(STATE) then
      if fs.exists(STATE..".bak") then fs.delete(STATE..".bak") end
      fs.move(STATE,STATE..".bak")
    end
    fs.move(STATE..".tmp",STATE)
  end)
  stateError=not ok and tostring(err) or nil
  if stateError then print("STATE SAVE FAILED: "..stateError) end
  return ok
end
local function loadOperatingState()
  for _,path in ipairs({STATE,STATE..".bak"}) do
    if fs.exists(path) then
      local ok,v=pcall(function()
        local f=assert(fs.open(path,"r")); local raw=f.readAll(); f.close()
        return textutils.unserialize(raw)
      end)
      if ok and type(v)=="table" and (v.mode=="MANUAL" or v.mode=="AUTO" or v.mode=="ADAPTIVE") then
        if type(v.fault)=="string" and #v.fault>0 then
          mode="MANUAL"; fault=v.fault; notice="Saved fault; inspect reactor and RETRY."
        else
          mode=v.mode
          if type(v.active)=="boolean" then savedActive=v.active end
          resumePending=mode~="MANUAL" and savedActive==true
          notice="Restored "..mode.." mode."
        end
        return
      end
    end
  end
end
pcall(loadOperatingState)

local required={"mbIsAssembled","getActive","setActive","getEnergyStored",
  "getEnergyCapacity","getEnergyProducedLastTick","getFuelTemperature",
  "getCasingTemperature","getFuelConsumedLastTick","getFuelAmount",
  "getFuelAmountMax","getNumberOfControlRods","getControlRodLevel","setAllControlRodLevels"}
for _,name in ipairs(required) do assert(type(R[name])=="function","Missing reactor API: "..name) end

local function readState()
  assert(R.mbIsAssembled(),"Reactor is not assembled")
  local s={}
  s.active=R.getActive(); assert(type(s.active)=="boolean","Invalid reactor status")
  s.energy=num(R.getEnergyStored(),"energy")
  s.capacity=num(R.getEnergyCapacity(),"capacity")
  assert(s.capacity>0,"No usable FE capacity (passive reactor required)")
  s.output=num(R.getEnergyProducedLastTick(),"output")
  s.fuel=num(R.getFuelAmount(),"fuel")
  s.fuelMax=num(R.getFuelAmountMax(),"fuel capacity")
  s.burn=num(R.getFuelConsumedLastTick(),"fuel burn")
  s.core=num(R.getFuelTemperature(),"core temp")
  s.casing=num(R.getCasingTemperature(),"casing temp")
  s.count=num(R.getNumberOfControlRods(),"rod count")
  assert(s.count>=1 and s.count==math.floor(s.count),"Invalid control rod count")
  local sum=0
  s.rodMin,s.rodMax=100,0
  for i=0,s.count-1 do
    local v=num(R.getControlRodLevel(i),"rod")
    assert(v>=0 and v<=100,"Invalid rod level")
    sum=sum+v; s.rodMin=math.min(s.rodMin,v); s.rodMax=math.max(s.rodMax,v)
  end
  s.rods=sum/s.count
  s.charge=percent(s.energy,s.capacity)
  s.fuelPct=percent(s.fuel,s.fuelMax)
  return s
end

-- AUTO switches power; ADAPTIVE also follows the energy buffer with rod control.
-- If telemetry fails in an automatic mode, attempt OFF and latch MANUAL.
local function fail(err)
  if not fault then
    local attempt=""
    if mode~="MANUAL" then
      local ok,result=pcall(R.setActive,false)
      attempt=(ok and result~=false) and " | OFF sent" or " | OFF failed"
    end
    fault=tostring(err)..attempt
    mode="MANUAL"
    savedActive=nil; resumePending=false
    persistState()
    notice="FAULT: inspect reactor; use RETRY."
  end
end
local function switch(on)
  local result=R.setActive(on)
  assert(result~=false,"Reactor rejected power command")
end
local function resetAdaptive()
  lastCharge, lastSample, lastRod, lastEval, trend = nil, nil, nil, nil, 0
end
local function setMode(value)
  mode=value
  savedActive=nil; resumePending=false
  persistState()
  resetAdaptive()
  notice=value=="MANUAL" and "Manual control." or (value.." enabled.")
end
local function adjustRods(s, delta)
  local level=clamp(round(s.rods)+delta,0,100)
  if level==round(s.rods) and s.rodMin==s.rodMax then return false end
  assert(R.setAllControlRodLevels(level)~=false,"Reactor rejected rod command")
  return true,level
end
local function targetCharge()
  return goal
end
local function startThreshold()
  return low
end
local function regulate(s, sample)
  if mode=="MANUAL" then return s end
  local resume=resumePending
  resumePending=false
  if s.active and s.fuel<=0 then
    switch(false)
    resetAdaptive()
    notice=mode..": fuel empty; stopped."
    return readState()
  end
  if mode=="AUTO" then
    if s.active and s.charge>=high then
      switch(false)
      notice="AUTO: upper threshold; stopped."
      return readState()
    elseif not s.active and s.fuel>0 and (s.charge<=low or (resume and s.charge<high)) then
      switch(true)
      notice=resume and "AUTO: previous run resumed." or "AUTO: lower threshold; started."
      return readState()
    end
    return s
  end
  -- Adaptive is a continuous governor. At a restart, insert all rods
  -- before energizing if already at/above target; otherwise resume
  -- the last rod position and let the governor ramp as needed.
  if not s.active then
    if s.fuel<=0 then notice="ADAPTIVE: waiting for fuel."; return s end
    if s.charge>=goal then adjustRods(s,100-round(s.rods)) end
    switch(true)
    resetAdaptive()
    notice="ADAPTIVE: regulating continuously."
    return readState()
  end
  if not sample then return s end

  -- Time-normalized charge slope (%/second), exponentially filtered.
  -- Discard a stale sample after a long pause rather than overreact.
  local now=os.clock()
  if lastSample and now>lastSample and now-lastSample<=3 then
    local dt=now-lastSample
    local rate=(s.charge-lastCharge)/dt
    local alpha=1-math.exp(-dt/0.75)
    trend=trend+alpha*(rate-trend)
  elseif not lastSample or now-lastSample>3 then
    trend=0
  end
  lastSample,lastCharge=now,s.charge
  if not lastEval then lastEval,lastRod=now,now; return s end
  if now-lastEval+0.0001<rodInterval then return s end
  lastEval=now
  local target=targetCharge()
  local error=s.charge-target
  local deadband=target==100 and 0.5 or 1.0
  -- Slope damping: aim for a gradual ~16-second correction rather
  -- than accumulating rod changes while the plant is already recovering.
  local predicted=error+16*trend
  local delta=0
  -- No accumulation at saturation. At a full buffer, go to minimum
  -- output. A falling buffer immediately re-enables normal regulation.
  if s.charge>=100 and trend>=-0.05 then
    delta=100-round(s.rods)
  elseif math.abs(error)<=deadband and math.abs(trend)<=0.15 then
    delta=0
  elseif math.abs(predicted)>deadband then
    -- Gentle near the setpoint; stronger only well outside it.
    local step=math.abs(predicted)>=20 and 5 or (math.abs(predicted)>=10 and 3 or 1)
    delta=predicted>0 and step or -step
    -- Near target, allow extra time for thermal response between
    -- successive rod moves. Still evaluate slope every half-second.
    if math.abs(error)<5 and math.abs(predicted)<5 and now-lastRod<1.5 then return s end
  end
  if delta~=0 then
    local changed,level=adjustRods(s,delta)
    if changed then
      lastRod=now
      notice="ADAPTIVE: rods "..level.."% | target "..round(target).."%."
      return readState()
    else
      notice=delta<0 and "ADAPTIVE: maximum output requested." or "ADAPTIVE: minimum output requested."
    end
  else
    notice="ADAPTIVE: holding rods | target "..round(target).."%."
  end
  return s
end

local function layout()
  -- Prefer comfortably readable text on a 4x4; smaller monitors use 0.5.
  M.setTextScale(1)
  W,H=M.getSize()
  if W<39 or H<24 then M.setTextScale(0.5); W,H=M.getSize() end
  return W>=39 and H>=24
end
local function ink(fg,bg)
  M.setTextColor(colored and fg or C.white)
  M.setBackgroundColor(colored and bg or C.black)
end
local function put(x,y,t,fg,bg)
  t=tostring(t)
  if y<1 or y>H or x>W then return end
  if x<1 then t=t:sub(2-x); x=1 end
  ink(fg or C.white,bg or C.black); M.setCursorPos(x,y)
  M.write(t:sub(1,W-x+1))
end
local function center(y,t,fg,bg)
  put(math.max(1,math.floor((W-#t)/2)+1),y,t,fg,bg)
end
local function field(x,y,width,label,value,fg)
  put(x,y,label,C.lightGray)
  put(x,y+1,tostring(value):sub(1,width),fg or C.white)
end
local function bar(y,p,fg)
  local n=W-4
  local filled=round(n*p/100)
  if colored then
    put(3,y,string.rep(" ",filled),C.white,fg)
    put(3+filled,y,string.rep(" ",n-filled),C.white,C.gray)
  else
    put(3,y,string.rep("#",filled)..string.rep("-",n-filled))
  end
end
local function button(x,y,w,h,label,action,bg)
  if w<=0 or h<=0 then return end
  label=label:sub(1,w)
  for j=0,h-1 do
    local t=string.rep(" ",w)
    if j==math.floor((h-1)/2) then
      local p=math.floor((w-#label)/2)
      t=string.rep(" ",p)..label..string.rep(" ",w-p-#label)
    end
    if colored then put(x,y+j,t,C.white,bg or C.gray)
    else
      local p=math.floor((w-#label)/2)
      put(x,y+j,j==math.floor((h-1)/2) and (string.rep(" ",p)..label) or string.rep("-",w))
    end
  end
  buttons[#buttons+1]={x=x,y=y,w=w,h=h,action=action}
end
local function rowButtons(y,h,items)
  local n=#items
  local width=math.floor((W-2-(n-1))/n)
  for i,v in ipairs(items) do
    local x=2+(i-1)*(width+1)
    local w=i==n and (W-x) or width
    button(x,y,w,h,v[1],v[2],v[3])
  end
end
local function header(title)
  ink(C.white,C.black); M.clear(); buttons={}
  center(1,"PROJECT DEATH STAR",C.cyan)
  center(2,"KYBER SIGNAL | "..title,C.lightGray)
  put(2,3,string.rep("=",W-2),C.gray)
end
local function historyGraph(top,bottom)
  local height=bottom-top+1
  if height<2 then return end
  local width=W-4; local first=math.max(1,#history-width+1)
  local max=1
  for i=first,#history do max=math.max(max,history[i]) end
  put(3,top-1,("OUTPUT HISTORY | peak "..short(max).." FE/t"):sub(1,width),C.lightGray)
  for i=first,#history do
    local count=history[i]>0 and math.max(1,round(height*history[i]/max)) or 0
    local x=3+i-first
    for y=top,bottom do
      if y>bottom-count then
        if colored then put(x,y," ",C.white,C.cyan) else put(x,y,"#") end
      else put(x,y,".",C.gray) end
    end
  end
end
local function draw(s)
  W,H=M.getSize()
  if W<39 or H<24 then
    buttons={}; ink(C.white,C.black); M.clear()
    center(1,"MONITOR TOO SMALL"); center(2,"Need 39x24 at scale 0.5"); return
  end
  local bh=H>=32 and 2 or 1
  local nav=H-bh+1
  header(page=="main" and ("CONTROL | v"..VERSION) or "SETTINGS")
  if fault then
    center(5,"TELEMETRY / CONTROL FAULT",C.red)
    put(2,7,fault,C.white)
    put(2,9,"See computer terminal for details.",C.lightGray)
    put(2,10,"AUTO locked out. Check reactor manually.",C.yellow)
    rowButtons(nav-2*bh-1,bh,{{"RETRY","retry",C.blue},{"STOP / OFF","stop",C.red}})
    center(H,"Keyboard: R retry | X stop | Q quit",C.lightGray)
    return
  end
  if page=="settings" then
    center(5,"ADAPTIVE / AUTOMATIC SETTINGS",C.cyan)
    local y=6
    local stride=bh+2
    center(y,"BUFFER GOAL         "..goal.."%",C.cyan)
    rowButtons(y+1,bh,{{"-5%","goal-5",C.gray},{"-1%","goal-1",C.gray},{"+1%","goal1",C.gray},{"+5%","goal5",C.gray}})
    y=y+stride
    center(y,"AUTO START AT      "..low.."%")
    rowButtons(y+1,bh,{{"-5","lowDown",C.gray},{"+5","lowUp",C.gray}})
    y=y+stride
    center(y,"AUTO STOP AT       "..high.."%")
    rowButtons(y+1,bh,{{"-5","highDown",C.gray},{"+5","highUp",C.gray}})
    y=y+stride
    center(y,"CORE WARNING        "..warnTemp.." C")
    rowButtons(y+1,bh,{{"-100","tempDown",C.gray},{"+100","tempUp",C.gray}})
    center(y+bh+2,"ADAPTIVE: goal only | Temp warning only.",C.yellow)
    center(H-bh-2,configNotice:sub(1,W-2),C.lightGray)
    center(H-bh-1,"SAVE settings; mode resumes on boot.",C.lightGray)
    rowButtons(nav,bh,{{"SAVE","save",C.green},{"DASHBOARD","main",C.blue}})
    return
  end
  center(4,(s.active and "REACTOR ONLINE" or "REACTOR OFFLINE").."  |  "..mode,s.active and C.lime or C.red)
  put(3,5,string.format("ENERGY  %.1f%%  %s/%s FE",s.charge,short(s.energy),short(s.capacity)),C.white)
  bar(6,s.charge,s.charge<low and C.red or C.lime)
  put(3,7,string.format("FUEL     %.1f%%  %s/%s mB",s.fuelPct,short(s.fuel),short(s.fuelMax)),C.white)
  bar(8,s.fuelPct,s.fuelPct<10 and C.red or C.yellow)
  local half=math.floor(W/2)
  local compact = H==24
  local offset = compact and -1 or 0
  field(3,10+offset,half-3,"PRODUCTION",short(s.output).." FE/t",C.cyan)
  field(half+1,10+offset,W-half-1,"FUEL USE",string.format("%.4f mB/t",s.burn),C.yellow)
  field(3,12+offset,half-3,"CORE TEMP",string.format("%.0f C",s.core),s.core>=warnTemp and C.red or C.white)
  field(half+1,12+offset,W-half-1,"CASING TEMP",string.format("%.0f C",s.casing))
  put(3,14+offset,string.format("RODS: %d%% insertion | %d rods%s",round(s.rods),s.count,s.rodMin~=s.rodMax and " MIXED" or ""),C.cyan)
  bar(15+offset,s.rods,C.cyan)
  local rodsY=compact and 18 or H-4*bh-3
  local powerY=rodsY+bh+1
  local modeY=powerY+bh+1
  if compact then historyGraph(16,17)
  elseif rodsY>=19 then historyGraph(17,rodsY-1) end
  rowButtons(rodsY,bh,{{"-10%","r-10",C.gray},{"-1%","r-1",C.gray},{"+1%","r1",C.gray},{"+10%","r10",C.gray}})
  rowButtons(powerY,bh,{{"START","start",C.green},{"STOP","stop",C.red}})
  rowButtons(modeY,bh,{{"MANUAL","manual",mode=="MANUAL" and C.blue or C.gray},{"AUTO","auto",mode=="AUTO" and C.blue or C.gray},{"ADAPTIVE","adaptive",mode=="ADAPTIVE" and C.blue or C.gray},{"SETTINGS","settings",C.gray}})
  local msg=stateError and "WARNING: MODE NOT SAVED - CHECK TERMINAL"
        or s.core>=warnTemp and "WARNING: CORE TEMPERATURE HIGH"
        or s.fuelPct<10 and "WARNING: LOW FUEL" or notice
  center(compact and 23 or H-bh-1,msg:sub(1,W-2),(stateError or s.core>=warnTemp or s.fuelPct<10) and C.yellow or C.lightGray)
  center(H,mode=="ADAPTIVE" and ("CONTINUOUS | TARGET "..round(targetCharge()).."% | Q quit") or ("AUTO "..startThreshold().."/"..high.."% | TARGET "..round(targetCharge()).."% | Q quit"),C.lightGray)
end

local ready=layout()
assert(ready,"Monitor needs at least 39x24 characters at scale 0.5.")
term.clear(); term.setCursorPos(1,1)
print("PROJECT DEATH STAR v"..VERSION)
print("Touch monitor or use keyboard:")
print("S start | X stop | M manual")
print("A auto | D adaptive")
print("Arrows: rod +/-1 or +/-10")
print("T settings | R retry | Q quit")
print("Q exits; saved mode resumes next launch.")
local last=nil
local function refresh(sample, redraw)
  if not fault then
    local ok,result=pcall(function() return regulate(readState(),sample) end)
    if ok then
      last=result
      if mode~="MANUAL" and savedActive~=last.active then
        savedActive=last.active
        persistState()
      end
      if sample and redraw then
        history[#history+1]=math.max(0,last.output)
        if #history>160 then table.remove(history,1) end
      end
    else fail(result); print("FAULT: "..fault) end
  end
  if redraw or fault then draw(last) end
end
local function act(a)
  if a=="quit" then alive=false; return end
  if a=="retry" then fault=nil; setMode("MANUAL"); page="main"; notice="Retrying in MANUAL."; return end
  if a=="stop" then
    setMode("MANUAL"); switch(false); notice="Manual stop."; return
  end
  if fault then return end
  if a=="start" then
    setMode("MANUAL"); local s=readState(); assert(s.fuel>0,"No fuel")
    switch(true); notice="Manual start."
  elseif a=="manual" then setMode("MANUAL")
  elseif a=="auto" then setMode("AUTO")
  elseif a=="adaptive" then setMode("ADAPTIVE")
  elseif a=="settings" then page="settings"
  elseif a=="main" then page="main"
  elseif a=="save" then saveConfig()
  elseif a:sub(1,4)=="goal" and tonumber(a:sub(5)) then
    goal=clamp(goal+tonumber(a:sub(5)),1,100)
    configNotice="Goal "..goal.."%; save to retain."
    normalizeGoal()
    resetAdaptive()
  elseif a=="lowDown" or a=="lowUp" or a=="highDown" or a=="highUp" then
    if a=="lowDown" then low=clamp(low-5,0,high-5)
    elseif a=="lowUp" then low=clamp(low+5,0,high-5)
    elseif a=="highDown" then high=clamp(high-5,low+5,100)
    else high=clamp(high+5,low+5,100) end
    normalizeGoal()
    resetAdaptive()
    configNotice="Thresholds changed; save to retain."
  elseif a=="tempDown" or a=="tempUp" then
    warnTemp=clamp(warnTemp+(a=="tempDown" and -100 or 100),500,5000)
    configNotice="Temperature changed; save to retain."
  elseif a:sub(1,1)=="r" and tonumber(a:sub(2)) then
    if mode=="ADAPTIVE" then setMode("MANUAL") end
    local s=readState()
    local changed,level=adjustRods(s,tonumber(a:sub(2)))
    notice=changed and ("All rods set to "..level.."%.") or "Rod limit reached."
  end
end
local keysToAction={[keys.s]="start",[keys.x]="stop",[keys.a]="auto",
  [keys.m]="manual",[keys.d]="adaptive",[keys.q]="quit",[keys.r]="retry",[keys.t]="settings",[keys.up]="r1",
  [keys.down]="r-1",[keys.right]="r10",[keys.left]="r-10",[keys.backspace]="main"}
local function handle(a)
  local ok,err=pcall(act,a)
  if not ok then fail(err); print("FAULT: "..tostring(err)) end
  if alive then refresh(false,true) end
end
local ok,err=pcall(function()
  refresh(true,true)
  local lastDraw=os.clock()
  local timer=os.startTimer(pollInterval)
  while alive do
    local e,a,b,c=os.pullEventRaw()
    if e=="terminate" then alive=false
    elseif e=="timer" and a==timer then
      local now=os.clock()
      local redraw=now-lastDraw+0.0001>=screenInterval
      if redraw then lastDraw=now end
      refresh(true,redraw); timer=os.startTimer(pollInterval)
    elseif e=="key" and keysToAction[a] and not b then handle(keysToAction[a])
    elseif e=="monitor_touch" and a==monitorName and colored then
      for _,v in ipairs(buttons) do
        if b>=v.x and b<v.x+v.w and c>=v.y and c<v.y+v.h then handle(v.action); break end
      end
    elseif e=="monitor_resize" and a==monitorName then refresh(false,true) end
  end
  os.cancelTimer(timer)
end)
if not ok then
  fail(err); print("Controller fault: "..tostring(err))
  pcall(function() if fault then draw(last) end end)
else
  pcall(function() ink(C.white,C.black); M.clear(); center(2,"DEATH STAR CONTROL OFFLINE",C.yellow); center(4,"Reactor state unchanged."); center(5,"Use computer to restart program.") end)
  print("Controller stopped. Reactor state unchanged.")
end
