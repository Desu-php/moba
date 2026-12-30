--!strict
-- Russian is the source language. Column order is part of the catalog format.
local Help = require("./TechniqueHelp")
local Text = {}
Text.columns = table.freeze({"en","es","pt","fr","de","it","pl","tr","id","vi","th","ja","ko","zh-cn","zh-tw","ar","hi"})
-- Endonyms are constant so a user can always switch back from an unfamiliar language.
Text.names = table.freeze({
	ru="Русский",en="English",es="Español",pt="Português",fr="Français",de="Deutsch",
	it="Italiano",pl="Polski",tr="Türkçe",id="Bahasa Indonesia",vi="Tiếng Việt",th="ไทย",
	ja="日本語",ko="한국어",["zh-cn"]="简体中文",["zh-tw"]="繁體中文",ar="العربية",hi="हिन्दी",
} :: {[string]:string})
local supported = table.clone(Text.columns)
table.insert(supported,1,"ru")
Text.languages = table.freeze(supported)

function Text.locale(id: string): string
	local tag = id:lower():gsub("_","-")
	local language = tag:match("^[a-z]+") or ""
	if language == "zh" then
		local region = tag:split("-")[2]
		return if region == "tw" or region == "hk" or region == "mo" or region == "hant" then "zh-tw" else "zh-cn"
	end
	if language == "in" then return "id" end
	return if language == "ru" or table.find(Text.columns, language) then language else "en"
end

function Text.resolve(choice:unknown, roblox:string):string
	if choice==nil or choice=="auto" then return Text.locale(roblox) end
	return if type(choice)=="string" and Text.names[choice] then choice else "en"
end

type Catalog = {[string]:string}
type Entry = {from:string, to:string, pattern:string?}
type Index = {[string]:{Entry}}
local placeholder = "%%[%+%-]?%d*%.?%d*[dfgs]"
local function pattern(source: string): string?
	if not source:find(placeholder) then return nil end
	local parts = {"^"}
	local start = 1
	while true do
		local first,last = source:find(placeholder, start)
		local literal = source:sub(start, if first then first-1 else -1)
		table.insert(parts, (literal:gsub("%%%%","%%"):gsub("(%W)","%%%1")))
		if not last then break end
		local spec = source:sub(last,last)
		table.insert(parts, if spec == "s" then (if last==#source then "(.+)" else "(.-)")
			elseif spec == "d" then "([%+%-]?%d+)" else "([%+%-]?%d+%.?%d*)")
		start = last+1
	end
	return table.concat(parts)
end

-- Only process authored strings. Numbers have already been formatted by the HUD.
-- Substitute captured values literally so a percent sign never becomes a format directive.
local function substitute(template: string, args: {string}): string
	local i = 0
	local result = template:gsub("%%[%+%-]?%d*%.?%d*[dfgs%%]", function(spec)
		if spec == "%%" then return "%" end
		i += 1
		return args[i] or spec
	end)
	return result
end

function Text.compile(catalogs: {Catalog}, locale: string): (string) -> string
	if locale == "ru" then return function(source: string) return source end end
	local column = table.find(Text.columns, locale) or 1
	local exact: Catalog = {}
	local index: Index = {}
	local numeric: {Entry} = {}
	local function read(values:string):string
		-- Keep only the requested column. Splitting the entire dictionary
		-- allocated all 17 translations per row on every language switch.
		local start=1
		for _=2,column do
			local pipe=values:find("|",start,true)
			if not pipe then return values:match("^[^|]+") or "" end
			start=pipe+1
		end
		local stop=values:find("|",start,true) or #values+1
		return if stop>start then values:sub(start,stop-1) else values:match("^[^|]+") or ""
	end
	local terms: Catalog = {}
	for token,values in Help.terms do terms[token] = read(values) end
	for _,catalog in catalogs do
		for source,values in catalog do
			local value = read(values)
			if value ~= "" then exact[source] = value end
		end
	end
	for token,name in Help.names do terms[token]=exact[name] end
	for source,template in Help.hints do
		exact[source] = template:gsub("{(%w+)}",terms)
	end
	for from,to in exact do
		local key = from:sub(1,2)
		local p = pattern(from)
		local bucket = index[key]
		if p and from:find("^"..placeholder) then
			bucket = numeric
		elseif not bucket then
			bucket = {}
			index[key] = bucket
		end
		table.insert(bucket,{from=from,to=to,pattern=p})
	end
	local function longest(a: Entry,b: Entry): boolean
		return #a.from > #b.from
	end
	for _,bucket in index do table.sort(bucket,longest) end
	table.sort(numeric,longest)

	-- Pre-existing HUD lines combine localized fragments, hotkeys, timers and
	-- symbols. Match longest phrases at word boundaries; never translate a substring
	-- of a different word. Exact labels take the dictionary fast path.
	local function translate(source:string, depth:number):string
		if exact[source] then return exact[source] end
		if depth>3 or not source:find("[\208\209]") then return source end
		local out: {string} = {}
		local pos, start = 1,1
		while pos <= #source do
			local key = source:sub(pos,pos+1)
			local bucket = index[key]
			if not bucket and key:find("^%d") then bucket = numeric end
			local advance = 0
			if bucket and not (key:find("^[\208\209]") and source:sub(pos-2,pos-2):find("[\208\209]") and pos>2) then
				for _,entry in bucket do
					local size = #entry.from
					if size > #source-pos+1 and not entry.pattern then continue end
					local replacement = entry.to
					if entry.pattern then
						local captures = {source:find(entry.pattern,pos)}
						if captures[1] == nil then continue end
						size = (captures[2] :: number) - pos + 1
						local args: {string} = {}
						for i=3,#captures do table.insert(args,translate(tostring(captures[i]),depth+1)) end
						replacement = substitute(replacement,args)
					elseif source:sub(pos,pos+size-1) ~= entry.from then
						continue
					end
					local after = pos+size
					if source:sub(after,after):find("[\208\209]") and source:sub(after-2,after-2):find("[\208\209]") then continue end
					table.insert(out,source:sub(start,pos-1))
					table.insert(out,replacement)
					advance = size
					start = after
					break
				end
			end
			pos += math.max(1,advance)
		end
		if start == 1 then return source end
		table.insert(out,source:sub(start))
		return table.concat(out)
	end
	return function(source:string):string return translate(source,0) end
end

return Text
