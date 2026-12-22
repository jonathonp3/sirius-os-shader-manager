// AtmosphericBliss.fx v2 - Bliss-inspired cinematic grade for vkBasalt (ReShade FX)
// Uses only the color buffer: no depth, normals or game lighting required.

#include "ReShade.fxh"

// ---------------- Lighting ----------------
uniform float Exposure < ui_type = "slider"; ui_min = -1.0; ui_max = 1.0; > = 0.05;
uniform float SunIntensity < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.22;
uniform float2 SunPosition < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = float2(0.80, 0.08);
uniform float SunRadius < ui_type = "slider"; ui_min = 0.1; ui_max = 1.5; > = 0.60;
uniform float3 SunColor < ui_type = "color"; > = float3(1.00, 0.78, 0.50);
uniform float HighlightWarmth < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.20;

// ---------------- Shadows ----------------
uniform float ShadowDepth < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.25;
uniform float ShadowLift < ui_type = "slider"; ui_min = 0.0; ui_max = 0.2; > = 0.03;
uniform float3 ShadowTint < ui_type = "color"; > = float3(0.45, 0.52, 0.65);
uniform float ShadowTintAmount < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.15;

// ---------------- Reflections: sheen ----------------
uniform float ReflectionIntensity < ui_type = "slider"; ui_min = 0.0; ui_max = 3.0; > = 1.0;
uniform float ReflectionThreshold < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.40;
uniform float3 ReflectionTint < ui_type = "color"; > = float3(0.75, 0.85, 1.00);

// ---------------- Reflections: mirror ----------------
uniform float MirrorStrength < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.45;
uniform float Horizon < ui_type = "slider"; ui_min = 0.2; ui_max = 0.9; > = 0.55;
uniform float MirrorFlatness < ui_type = "slider"; ui_min = 1.0; ui_max = 40.0; > = 12.0;
uniform float WaterHueBias < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.6;
uniform float RippleAmount < ui_type = "slider"; ui_min = 0.0; ui_max = 0.05; > = 0.012;
uniform float RippleSpeed < ui_type = "slider"; ui_min = 0.0; ui_max = 5.0; > = 1.0;
uniform float Timer < source = "timer"; >;

// ---------------- Reflections: glint streaks ----------------
uniform float StreakIntensity < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.30;
uniform float StreakThreshold < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.65;
uniform float StreakLength < ui_type = "slider"; ui_min = 0.5; ui_max = 3.0; > = 1.2;

// ---------------- Curve & color ----------------
uniform float CurveStrength < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.35;
uniform float Saturation < ui_type = "slider"; ui_min = 0.0; ui_max = 2.0; > = 1.08;

// ---------------- Atmosphere ----------------
uniform float HazeStrength < ui_type = "slider"; ui_min = 0.0; ui_max = 0.5; > = 0.10;
uniform float HazeFalloff < ui_type = "slider"; ui_min = 0.5; ui_max = 4.0; > = 1.8;
uniform float3 HazeColor < ui_type = "color"; > = float3(0.88, 0.86, 0.82);

// ---------------- Bloom & vignette ----------------
uniform float BloomThreshold < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.70;
uniform float BloomIntensity < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.18;
uniform float BloomRadius < ui_type = "slider"; ui_min = 0.5; ui_max = 3.0; > = 1.0;
uniform float Vignette < ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.25;

// ---------------- Textures ----------------
texture BlissBloomA { Width = BUFFER_WIDTH / 4; Height = BUFFER_HEIGHT / 4; Format = RGBA16F; };
texture BlissBloomB { Width = BUFFER_WIDTH / 4; Height = BUFFER_HEIGHT / 4; Format = RGBA16F; };
texture BlissStreak { Width = BUFFER_WIDTH / 4; Height = BUFFER_HEIGHT / 4; Format = RGBA16F; };
sampler sBlissA { Texture = BlissBloomA; };
sampler sBlissB { Texture = BlissBloomB; };
sampler sBlissS { Texture = BlissStreak; };

// ---------------- Helpers ----------------
float BL_Luma(float3 c) { return dot(c, float3(0.2126, 0.7152, 0.0722)); }

float3 BL_Blur(sampler s, float2 uv, float2 dir)
{
    float3 c = tex2D(s, uv).rgb * 0.2270270;
    c += (tex2D(s, uv + dir * 1.3846154).rgb + tex2D(s, uv - dir * 1.3846154).rgb) * 0.3162162;
    c += (tex2D(s, uv + dir * 3.2307692).rgb + tex2D(s, uv - dir * 3.2307692).rgb) * 0.0702703;
    return c;
}

// ---------------- Passes ----------------
float4 PS_Downsample(float4 p : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    float2 o = float2(BUFFER_RCP_WIDTH, BUFFER_RCP_HEIGHT);
    float3 c = tex2D(ReShade::BackBuffer, uv + o * float2(-1.0, -1.0)).rgb
             + tex2D(ReShade::BackBuffer, uv + o * float2( 1.0, -1.0)).rgb
             + tex2D(ReShade::BackBuffer, uv + o * float2(-1.0,  1.0)).rgb
             + tex2D(ReShade::BackBuffer, uv + o * float2( 1.0,  1.0)).rgb;
    return float4(c * 0.25, 1.0);
}

float4 PS_BlurH(float4 p : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    return float4(BL_Blur(sBlissA, uv, float2(BUFFER_RCP_WIDTH * 4.0 * BloomRadius, 0.0)), 1.0);
}

float4 PS_BlurV(float4 p : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    return float4(BL_Blur(sBlissB, uv, float2(0.0, BUFFER_RCP_HEIGHT * 4.0 * BloomRadius)), 1.0);
}

// Wide horizontal streak of bright highlights only
float4 PS_Streak(float4 p : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    float3 s = 0.0;
    float  w = 0.0;
    [unroll]
    for (int i = -6; i <= 6; i++)
    {
        float  wt = exp(-abs((float)i) * 0.35);
        float3 c  = tex2D(sBlissB, uv + float2(i * BUFFER_RCP_WIDTH * 8.0 * StreakLength, 0.0)).rgb;
        c *= smoothstep(StreakThreshold, 1.0, BL_Luma(c));
        s += c * wt;
        w += wt;
    }
    return float4(s / w, 1.0);
}

float4 PS_Composite(float4 p : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    float3 col  = tex2D(ReShade::BackBuffer, uv).rgb;
    float3 blur = tex2D(sBlissA, uv).rgb;

    // Lighting: exposure
    col *= exp2(Exposure);

    // Lighting: warm sun glow (screen blend)
    float aspect = BUFFER_WIDTH * BUFFER_RCP_HEIGHT;
    float2 dv = (uv - SunPosition) * float2(aspect, 1.0);
    float glow = exp(-dot(dv, dv) / (SunRadius * SunRadius)) * SunIntensity;
    col = 1.0 - (1.0 - col) * (1.0 - SunColor * glow);

    // Local contrast: pixel vs. its blurred neighbourhood
    float lum   = BL_Luma(col);
    float local = lum - BL_Luma(blur);

    // --- Mirror reflection on flat areas below the horizon ---
    float below = uv.y - Horizon;
    if (below > 0.0 && MirrorStrength > 0.0)
    {
        float t = Timer * 0.001 * RippleSpeed;
        float2 ruv = float2(uv.x, Horizon - below);
        ruv.x += sin(uv.y * 300.0 + t * 2.0) * RippleAmount * saturate(below * 4.0);
        ruv.y += sin(uv.x * 120.0 + t * 1.3) * RippleAmount * 0.5 * saturate(below * 4.0);
        float3 refl = lerp(tex2D(ReShade::BackBuffer, saturate(ruv)).rgb,
                           tex2D(sBlissA, saturate(ruv)).rgb, 0.4);   // slightly soft

        float flat  = 1.0 - saturate(abs(local) * MirrorFlatness);
        float3 c0   = tex2D(ReShade::BackBuffer, uv).rgb;
        float blue  = saturate((c0.b - max(c0.r, c0.g)) * 4.0 + 0.5);
        float hue   = lerp(1.0, blue, WaterHueBias);
        float fres  = smoothstep(0.0, 0.03, below) * (1.0 - saturate(below / (1.0 - Horizon)) * 0.7);

        float m = MirrorStrength * flat * hue * fres;
        col = lerp(col, refl * ReflectionTint * 1.1, m);
    }

    // --- Glossy sheen on locally bright highlights ---
    lum = BL_Luma(col);
    float hlMask = smoothstep(ReflectionThreshold, 1.0, lum);
    float sheen  = saturate(local * 6.0) * hlMask;
    col += (col + ReflectionTint * 0.5) * sheen * ReflectionIntensity;

    // Shadows: deepen locally dark areas
    col *= 1.0 - ShadowDepth * saturate(-local * 4.0);

    // Split toning: cool shadows, warm highlights
    lum = BL_Luma(col);
    float shadowW = 1.0 - smoothstep(0.0, 0.5, lum);
    float highW   = smoothstep(0.5, 1.0, lum);
    col = lerp(col, col * ShadowTint * 2.0, shadowW * ShadowTintAmount);
    col = lerp(col, col * float3(1.08, 1.00, 0.88), highW * HighlightWarmth);

    // Curve: filmic S-curve + shadow lift
    col = saturate(col);
    float3 sCurve = col * col * (3.0 - 2.0 * col);
    col = lerp(col, sCurve, CurveStrength);
    col += ShadowLift * (1.0 - col) * (1.0 - col);

    // Saturation
    lum = BL_Luma(col);
    col = lerp(lum.xxx, col, Saturation);

    // Atmospheric haze
    float hazeAmt = HazeStrength * pow(saturate(1.0 - uv.y), HazeFalloff) * (1.0 - 0.5 * lum);
    col = lerp(col, HazeColor, hazeAmt);

    // Bloom (soft threshold, screen blend)
    float bl = BL_Luma(blur);
    float3 bloom = blur * smoothstep(BloomThreshold, 1.0, bl) * BloomIntensity;
    bloom *= lerp(float3(1.0, 1.0, 1.0), SunColor, 0.5);
    col = 1.0 - (1.0 - saturate(col)) * (1.0 - bloom);

    // Glint streaks (screen blend, cool tint)
    float3 streak = tex2D(sBlissS, uv).rgb * ReflectionTint * StreakIntensity * 2.0;
    col = 1.0 - (1.0 - saturate(col)) * (1.0 - saturate(streak));

    // Vignette
    float2 vc = uv - 0.5;
    col *= 1.0 - Vignette * dot(vc, vc) * 1.5;

    return float4(saturate(col), 1.0);
}

technique AtmosphericBliss
{
    pass Downsample { VertexShader = PostProcessVS; PixelShader = PS_Downsample; RenderTarget = BlissBloomA; }
    pass BlurH      { VertexShader = PostProcessVS; PixelShader = PS_BlurH;      RenderTarget = BlissBloomB; }
    pass BlurV      { VertexShader = PostProcessVS; PixelShader = PS_BlurV;      RenderTarget = BlissBloomA; }
    pass Streak     { VertexShader = PostProcessVS; PixelShader = PS_Streak;     RenderTarget = BlissStreak; }
    pass Composite  { VertexShader = PostProcessVS; PixelShader = PS_Composite; }
}
