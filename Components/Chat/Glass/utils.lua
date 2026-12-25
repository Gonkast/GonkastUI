local Core, _, Utils = unpack(select(2, ...).Chat)

Utils.TabBarHeight = function ()
  return Core.db.profile.tabBarHeight or 20
end

Utils.TabPadding = function ()
  return Core.db.profile.tabPadding or 15
end

Utils.TabBarAtBottom = function ()
  return Core.db.profile.tabBarPosition == "bottom"
end

Utils.PlainText = function (text)
  if type(text) ~= "string" then return nil end
  if issecretvalue and issecretvalue(text) then return nil end
  if not text:find("|", 1, true) then return text end

  text = text:gsub("|Hglassurl:.-|h%[(.-)%]|h", "%1")
  text = text:gsub("|H.-|h(.-)|h", "%1")
  text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
  text = text:gsub("|cn.-:", "")
  text = text:gsub("|r", "")
  text = text:gsub("|T.-|t", "")
  text = text:gsub("|A.-|a", "")
  text = text:gsub("||", "|")
  return text
end

Utils.super = function (obj)
  return getmetatable(obj).__index
end

Utils.print = function (str, t)
  if _G.ViragDevTool_AddData then
    _G.ViragDevTool_AddData(t, str)
  else
    table.insert(Core.printBuffer, {str, t})
  end
end

Utils.notify = function (message)
  print("|c00DFBA69GonkastUI Chat|r: ", message)
end
