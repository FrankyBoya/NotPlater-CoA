-- Native shared text abbreviation; no WorldFrame renderer.
if not NotPlater then return end
local function initial(word)
    local b=string.byte(word,1)
    if not b then return '' end
    local size=b>=240 and 4 or (b>=224 and 3 or (b>=192 and 2 or 1))
    return string.sub(word,1,size)
end
function NotPlater:AbbreviateName(value)
    if type(value)~='string' then return value end
    local parts={}
    for word in value:gmatch('%S+') do parts[#parts+1]=word end
    if #parts<=1 then return value end
    for i=1,#parts-1 do parts[i]=initial(parts[i])..'.' end
    return table.concat(parts,' ')
end
