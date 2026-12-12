-- Compatibility facade: CoANativeSkin owns the single aura scan/render path.
if not NotPlater then return end
NotPlater.Auras = {
    Init=function(self) end,
    Enable=function(self) end,
    ApplyProfile=function(self,g,layout)
        local native=NotPlater.CoANativeSkin
        if native and native.InvalidateAuraGroup then native:InvalidateAuraGroup(g,layout) end
        if native and native.RefreshSimulatorPreview and NotPlater.simulatorFrame
            and NotPlater.simulatorFrame:IsShown() then native:RefreshSimulatorPreview() end
    end,
}
