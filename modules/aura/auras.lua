-- Compatibility facade: CoANativeSkin owns the single aura scan/render path.
if not NotPlater then return end
NotPlater.Auras = {
    Init=function(self) end,
    Enable=function(self) end,
    ApplyProfile=function(self)
        local native=NotPlater.CoANativeSkin
        if native and native.MarkAllDirty then native:MarkAllDirty(true) end
    end,
}
