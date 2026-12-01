-- Native-only template gallery. Built-in template_data.lua is never rewritten.
if not NotPlater then return end
local NP=NotPlater
local L=NotPlaterLocals
local dialog=LibStub('AceConfigDialog-3.0',true)
local function contentFrame()
    if not dialog or not dialog.OpenFrames then return nil end
    local root=dialog.OpenFrames['NotPlater']
    if not root or not root.children then return nil end
    for _,child in ipairs(root.children) do
        if child.type=='TreeGroup' and child.content then return child.content end
    end
    return nil
end
function NP:GetTemplateList()
    local result={}
    for name,encoded in pairs(self.TemplateData or {}) do
        if type(name)=='string' and name~='' and type(encoded)=='string' and encoded~='' then
            result[#result+1]={name=name,importString=encoded}
        end
    end
    table.sort(result,function(a,b) return a.name<b.name end)
    return result
end
function NP:GetSelectedTemplateName() return self.selectedTemplateName end
function NP:SelectTemplate(name)
    self.selectedTemplateName=name
    if self.templateGallery and self.templateGallery.cards then
        for _,card in ipairs(self.templateGallery.cards) do
            if card.select then
                card.select:SetText(card.templateName==name and 'Selected' or 'Select')
            end
        end
    end
end
function NP:ActivateSelectedTemplate()
    local name=self:GetSelectedTemplateName()
    local encoded=name and self.TemplateData and self.TemplateData[name]
    if not encoded then self:Print('Select a template first.');return end
    local sharing=self:GetModule('ProfileSharing',true)
    if not sharing then self:Print('Profile sharing is not available.');return end
    -- Original import behaviour: create a new profile then activate it.
    local success=sharing:ImportProfileFromString(encoded,name,true)
    local summary=sharing.GetLastImportSummary and sharing:GetLastImportSummary()
    if summary then self:Print(summary)
    elseif not success then self:Print('Template import failed.') end
end
function NP:HookTemplateGalleryWatcher(frame)
    if self.templateGalleryWatcher then return end
    local anchor=frame and frame.frame or frame
    if not anchor or not anchor.SetScript then return end
    self.templateGalleryWatcher=true
    local elapsed=0
    local function tick(_,dt)
        elapsed=elapsed+dt
        if elapsed<.3 then return end
        elapsed=0
        NP:UpdateTemplateGalleryVisibility()
    end
    if anchor.GetScript and anchor:GetScript('OnUpdate') then
        anchor:HookScript('OnUpdate',tick)
    else anchor:SetScript('OnUpdate',tick) end
end
function NP:UpdateTemplateGalleryVisibility()
    if not dialog or not dialog.GetStatusTable then return end
    local status=dialog:GetStatusTable('NotPlater')
    local key=status and status.groups and status.groups.selected
    if key=='templates' then
        if not self.templateGallery or not self.templateGallery:IsShown() then self:ShowTemplateGallery() end
    else self:HideTemplateGallery() end
end
function NP:HideTemplateGallery()
    if self.templateGallery and self.templateGallery:IsShown() then self.templateGallery:Hide() end
end
local function cardStyle(card)
    card:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',
        edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1,
        insets={left=1,right=1,top=1,bottom=1}})
    card:SetBackdropColor(.09,.1,.13,.87)
    card:SetBackdropBorderColor(.3,.35,.43,1)
end
function NP:CreateTemplateGallery(parent)
    local gallery=CreateFrame('Frame',nil,parent)
    gallery:SetAllPoints(parent)
    gallery.cards={}
    gallery.previewElapsed=0
    gallery.cycle=0
 gallery:SetScript('OnUpdate',function(self,elapsed)
  if NP.CoANativeSkin then NP.CoANativeSkin:AnimateTemplateGallery(self,elapsed,self.scrollFrame) end
 end)

    local heading=gallery:CreateFontString(nil,'OVERLAY','GameFontHighlightLarge')
    heading:SetPoint('TOPLEFT',gallery,'TOPLEFT',10,-12)
    heading:SetText('Templates')
    local hint=gallery:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
    hint:SetPoint('TOPLEFT',heading,'BOTTOMLEFT',0,-7)
    hint:SetText('Select a template and import it as a new profile. Original templates are unchanged.')
    local activate=CreateFrame('Button',nil,gallery,'UIPanelButtonTemplate')
    activate:SetSize(175,23)
    activate:SetPoint('TOPLEFT',hint,'BOTTOMLEFT',0,-10)
    activate:SetText('Activate Selected Template')
    activate:SetScript('OnClick',function() NP:ActivateSelectedTemplate() end)
    gallery.activateButton=activate
    local scroll=CreateFrame('ScrollFrame',nil,gallery,'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT',activate,'BOTTOMLEFT',0,-10)
    scroll:SetPoint('BOTTOMRIGHT',gallery,'BOTTOMRIGHT',-27,7)
    local content=CreateFrame('Frame',nil,scroll)
    content:SetSize(460,80)
    scroll:SetScrollChild(content)
    gallery.scrollChild=content
    gallery.scrollFrame=scroll
    scroll:SetScript('OnSizeChanged',function() NP:LayoutTemplateGallery() end)
    return gallery
end
function NP:LayoutTemplateGallery()
    local gallery=self.templateGallery
    if not gallery then return end
    local width=math.max(220,(gallery.scrollFrame:GetWidth()-15)/2)
    local rowHeight=260
    for i,card in ipairs(gallery.cards) do
        if card:IsShown() then
            local col=(i-1)%2
            local row=math.floor((i-1)/2)
            card:SetSize(width,rowHeight)
            if card.npTemplateProfile then card.npNeedsFit=true end
            card:ClearAllPoints()
            card:SetPoint('TOPLEFT',gallery.scrollChild,'TOPLEFT',col*(width+8),-row*(rowHeight+9))
        end
    end
    gallery.scrollChild:SetSize(width*2+8,math.max(100,math.ceil(#gallery.cards/2)*(rowHeight+9)))
end
function NP:CreateTemplateCard(gallery)
    local card=CreateFrame('Frame',nil,gallery.scrollChild)
    cardStyle(card)
    card.label=card:CreateFontString(nil,'OVERLAY','GameFontNormal')
    card.label:SetPoint('TOPLEFT',card,'TOPLEFT',10,-8)
    card.label:SetWidth(170)
    card.label:SetJustifyH('LEFT')
    card.select=CreateFrame('Button',nil,card,'UIPanelButtonTemplate')
    card.select:SetSize(70,19)
    card.select:SetPoint('TOPRIGHT',card,'TOPRIGHT',-6,-5)
    card.select:SetText('Select')
    card.select:SetScript('OnClick',function() NP:SelectTemplate(card.templateName) end)
    card.errorText=card:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
    card.errorText:SetPoint('CENTER',card,'CENTER',0,-17)
    card.errorText:SetTextColor(1,.35,.35,1)
    local host=CreateFrame('Button',nil,card)
    host:SetSize(138,28)
    host:SetPoint('CENTER',card,'CENTER',0,-20)
    host.simulatedTarget=true
    host.npSampleSpell='Spellname'
    host.defaultHealthFrame=CreateFrame('StatusBar',nil,host)
    host.defaultHealthFrame:SetMinMaxValues(0,100)
    host.defaultHealthFrame:SetValue(100)
    host.defaultHealthFrame:SetAlpha(0)
    card.previewFrame=host
    host:RegisterForClicks('AnyUp')
    host:SetScript('OnClick',function() NP:SelectTemplate(card.templateName) end)
    return card
end
function NP:RefreshTemplateGallery()
    local gallery=self.templateGallery
    if not gallery then return end
    local templates=self:GetTemplateList()
    for i,info in ipairs(templates) do
        local card=gallery.cards[i]
        if not card then
            card=self:CreateTemplateCard(gallery)
            gallery.cards[i]=card
        end
        card.templateName=info.name
        card.label:SetText(info.name)
        card:Show()
        local sharing=self:GetModule('ProfileSharing',true)
        local profile=sharing and sharing.GetTemplatePreviewProfile and
            sharing:GetTemplatePreviewProfile(info.importString)
        if type(profile)=='table' then
            card.errorText:Hide()
            card.previewFrame:Show()
            card.npTemplateProfile=profile
            card.npHealthStep=nil
            card.previewFrame.npTemplateName=info.name
            if self.CoANativeSkin and self.CoANativeSkin.RenderPreview then
                self.CoANativeSkin:RenderPreview(card.previewFrame,profile,'caster')
                card.npNeedsFit=true
            end
        else
            card.npTemplateProfile=nil
            card.previewFrame:Hide()
            if card.previewFrame.npNativeSimulator then card.previewFrame.npNativeSimulator:Hide() end
            card.errorText:SetText('Invalid profile data')
            card.errorText:Show()
        end
    end
    for i=#templates+1,#gallery.cards do gallery.cards[i]:Hide() end
    if not self.selectedTemplateName and #templates>0 then self.selectedTemplateName=templates[1].name end
    self:SelectTemplate(self.selectedTemplateName)
    self:LayoutTemplateGallery()
end
function NP:ShowTemplateGallery()
    local parent=contentFrame()
    if not parent then return end
    if not self.templateGallery then self.templateGallery=self:CreateTemplateGallery(parent) end
    self.templateGallery:SetParent(parent)
    self.templateGallery:ClearAllPoints()
    self.templateGallery:SetAllPoints(parent)
    self.templateGallery:Show()
    self:RefreshTemplateGallery()
end
