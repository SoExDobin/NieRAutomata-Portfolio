#ifndef ENGINE_SHADER_DEFINE_HLSLI
#define ENGINE_SHADER_DEFINE_HLSLI

RasterizerState RS_Default
{
    FillMode = Solid;
    CullMode = Back;
    FrontCounterClockwise = false;
};

RasterizerState RS_Scissor
{
    FillMode = Solid;
    CullMode = Back;
    FrontCounterClockwise = false;
    ScissorEnable = true;
};

RasterizerState RS_CullClockWise
{
    FillMode = Solid;
    CullMode = Front;
    FrontCounterClockwise = false;
};

// Two-sided: hair cards, foliage. Flip the normal on back faces with SV_IsFrontFace.
RasterizerState RS_CullNone
{
    FillMode = Solid;
    CullMode = None;
    FrontCounterClockwise = false;
};

RasterizerState RS_ShadowDepth
{
    FillMode = Solid;
    CullMode = None;
    FrontCounterClockwise = false;
    DepthBias = 0;
    SlopeScaledDepthBias = 2.f;
    DepthBiasClamp = 0.f;
    DepthClipEnable = false;
};

DepthStencilState DSS_Default
{
    DepthEnable = true;
    DepthWriteMask = All;
    DepthFunc = Less_Equal;
};

DepthStencilState DSS_None
{
    DepthEnable = false;
    DepthWriteMask = Zero;
};

DepthStencilState DSS_TestNoWrite
{
    DepthEnable = true;
    DepthWriteMask = Zero;
    DepthFunc = Less_Equal;
};

BlendState BS_Default
{
    BlendEnable[0] = false;
    BlendEnable[1] = false;
};

BlendState BS_AlphaBlend
{
    BlendEnable[0] = true;
    BlendEnable[1] = true;
    SrcBlend = Src_Alpha;
    DestBlend = Inv_Src_Alpha;
    BlendOp = Add;
    SrcBlendAlpha = One;
    DestBlendAlpha = Inv_Src_Alpha;
    BlendOpAlpha = Add;
};

BlendState BS_Additive
{
    BlendEnable[0] = true;
    BlendEnable[1] = true;
    SrcBlend = One;
    DestBlend = One;
    BlendOp = Add;
    SrcBlendAlpha = One;
    DestBlendAlpha = One;
    BlendOpAlpha = Add;
};

BlendState BS_PremultipliedAlpha
{
    BlendEnable[0] = true;
    SrcBlend = One;
    DestBlend = Inv_Src_Alpha;
    BlendOp = Add;
    SrcBlendAlpha = One;
    DestBlendAlpha = Inv_Src_Alpha;
    BlendOpAlpha = Add;
};

BlendState BS_GBufferMultiply
{
    BlendEnable[0] = true;
    SrcBlend[0] = Dest_Color;
    DestBlend[0] = Zero;
    BlendOp[0] = Add;
    SrcBlendAlpha[0] = Zero;
    DestBlendAlpha[0] = One;
    BlendOpAlpha[0] = Add;
    RenderTargetWriteMask[0] = 0x0F;
    RenderTargetWriteMask[1] = 0x00;
    RenderTargetWriteMask[2] = 0x00;
    RenderTargetWriteMask[3] = 0x00;
};

BlendState BS_GBufferAlphaBlend
{
    BlendEnable[0] = true;
    SrcBlend[0] = Src_Alpha;
    DestBlend[0] = Inv_Src_Alpha;
    BlendOp[0] = Add;
    SrcBlendAlpha[0] = Zero;
    DestBlendAlpha[0] = One;
    BlendOpAlpha[0] = Add;
    BlendEnable[1] = true;
    SrcBlend[1] = Src_Alpha;
    DestBlend[1] = Inv_Src_Alpha;
    BlendOp[1] = Add;
    SrcBlendAlpha[1] = Zero;
    DestBlendAlpha[1] = One;
    BlendOpAlpha[1] = Add;
    BlendEnable[2] = true;
    SrcBlend[2] = Src_Alpha;
    DestBlend[2] = Inv_Src_Alpha;
    BlendOp[2] = Add;
    SrcBlendAlpha[2] = Zero;
    DestBlendAlpha[2] = One;
    BlendOpAlpha[2] = Add;
    RenderTargetWriteMask[0] = 0x0F;
    RenderTargetWriteMask[1] = 0x0F;
    RenderTargetWriteMask[2] = 0x0F;
    RenderTargetWriteMask[3] = 0x00;
};

sampler LinearWrapSampler = sampler_state
{
    Filter = MIN_MAG_MIP_LINEAR;
    AddressU = Wrap;
    AddressV = Wrap;
    AddressW = Wrap;
};

sampler LinearClampSampler = sampler_state
{
    Filter = MIN_MAG_MIP_LINEAR;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
};

sampler PointClampSampler = sampler_state
{
    Filter = MIN_MAG_MIP_POINT;
    AddressU = Clamp;
    AddressV = Clamp;
};

// Cascaded shadow map: hardware 2x2 comparison per tap; outside the map counts as lit.
SamplerComparisonState ShadowSampler
{
    Filter = COMPARISON_MIN_MAG_LINEAR_MIP_POINT;
    AddressU = Border;
    AddressV = Border;
    BorderColor = float4(1.f, 1.f, 1.f, 1.f);
    ComparisonFunc = LESS_EQUAL;
};

#endif
