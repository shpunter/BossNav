-- A soft, pulsing orange glow around the round picture of a party portrait frame.
-- Made of a few see-through circles, each a little bigger than the last, so it
-- fades towards the outside.
local ADDON, ns = ...

local MASK    = "Interface\\CharacterFrame\\TempPortraitAlphaMask"   -- a filled circle
local COLOR   = { 1, 0.5, 0 }
local ALPHA   = 0.2    -- of one circle; they add up near the picture
local RING    = 4      -- pixels the ring around the picture takes
local WIDTH   = 9      -- pixels the glow shows outside the ring, one circle for each
local DIM     = 0.2    -- how much of the glow is left at the weakest point of a pulse
local PULSE   = 0.7    -- seconds from strongest to weakest

-- fades the circle down and up again for as long as it plays
local function NewPulse(circle)
    local group = circle:CreateAnimationGroup()
    group:SetLooping("BOUNCE")
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(DIM)
    fade:SetDuration(PULSE)
    fade:SetSmoothing("IN_OUT")
    return group
end

local function NewCircle(frame, portrait, offset)
    local t = frame:CreateTexture(nil, "BACKGROUND", nil, -8)   -- behind the picture and its ring
    t:SetColorTexture(COLOR[1], COLOR[2], COLOR[3], ALPHA)
    t:SetPoint("TOPLEFT", portrait, "TOPLEFT", -offset, offset)
    t:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", offset, -offset)
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(t)
    t:AddMaskTexture(mask)
    t.pulse = NewPulse(t)
    return t
end

local glows = {}   -- frame -> its circles

-- Turns the glow around portrait (a texture of frame) on or off
local function SetPortraitGlow(frame, portrait, on)
    local circles = glows[frame]
    if not circles then
        if not on or not frame.CreateMaskTexture then return end
        circles = {}
        for i = 1, WIDTH do circles[i] = NewCircle(frame, portrait, RING + i) end
        glows[frame] = circles
    end
    for _, t in ipairs(circles) do
        t:SetShown(on)
        if not on then
            t.pulse:Stop()
        elseif not t.pulse:IsPlaying() then
            t.pulse:Play()
        end
    end
end

-- shared with the other BossNav files
ns.SetPortraitGlow = SetPortraitGlow
