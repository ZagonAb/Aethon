// Aethon
// Copyright (C) 2026 Gonzalo Abbate
//
// Licensed under Creative Commons
// Attribution-NonCommercial-ShareAlike 4.0 International.
//
// https://creativecommons.org/licenses/by-nc-sa/4.0/
#ifdef GL_ES
precision mediump float;
#endif

varying highp vec2 qt_TexCoord0;

uniform lowp float qt_Opacity;
uniform highp float uTime;
uniform highp float uBuildProgress;
uniform highp vec2 uResolution;
uniform sampler2D uLogoTex;

uniform lowp vec4 uPixelColor;
uniform highp float uGridRows;
uniform lowp float uPixelGap;
uniform highp float uLogoScale;
uniform highp float uBuildDirection;

uniform lowp float uBgActivity;
uniform lowp float uLogoBrightness;
uniform lowp float uFlashIntensity;

uniform lowp float uCenterAlpha;
uniform lowp float uEdgeAlpha;
uniform lowp float uCenterWidth;

highp float hash21(highp vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

void main() {
    highp vec2 uv = qt_TexCoord0;
    highp float aspect = uResolution.x / max(uResolution.y, 1.0);

    highp float rows = max(uGridRows, 4.0);
    highp vec2 gridCount = vec2(floor(rows * aspect), rows);
    highp vec2 cellId = floor(uv * gridCount);
    highp vec2 cellUV = fract(uv * gridCount);

    highp vec2 blockCenterUV = (cellId + 0.5) / gridCount;
    highp vec2 logoUV = blockCenterUV - 0.5;
    logoUV.x *= aspect;
    logoUV = (logoUV / max(uLogoScale, 0.05)) + 0.5;

    lowp float isLogo = 0.0;
    if (logoUV.x >= 0.0 && logoUV.x <= 1.0 && logoUV.y >= 0.0 && logoUV.y <= 1.0) {
        lowp vec4 texSample = texture2D(uLogoTex, logoUV);
        lowp float luma = dot(texSample.rgb, vec3(0.333));
        isLogo = step(0.45, luma * texSample.a);
    }

    highp float rnd = hash21(cellId);
    highp float buildOrder = mix(rnd, 1.0 - uv.y, clamp(uBuildDirection, 0.0, 1.0));

    lowp float pixelAppear = smoothstep(buildOrder - 0.06, buildOrder + 0.02, uBuildProgress * 1.08);
    lowp float spawnFlash = smoothstep(0.12, 0.0, abs((uBuildProgress * 1.08) - buildOrder))
    * step(0.01, uBuildProgress) * step(uBuildProgress, 0.99);

    highp float stepTime = floor(uTime * 4.0 + rnd * 8.0);
    lowp float flicker = hash21(cellId + stepTime);
    lowp float wave = 0.5 + 0.5 * sin((cellId.x + cellId.y) * 0.25 - uTime * 2.0);
    lowp float bgIntensity = (pow(flicker, 3.0) * 0.7 + wave * 0.3) * uBgActivity;

    lowp float logoPresence = isLogo * pixelAppear;
    lowp float logoPulse = (0.85 + 0.15 * sin(uTime * 2.5 + rnd * 6.28)) * uLogoBrightness;

    lowp float blockLight = mix(bgIntensity, logoPulse + (spawnFlash * uFlashIntensity), logoPresence);
    lowp vec3 finalRGB = mix(uPixelColor.rgb, vec3(1.0), spawnFlash * logoPresence * uFlashIntensity);

    lowp float gap = clamp(uPixelGap, 0.0, 0.45);
    lowp float pixelMask = 1.0;
    if (gap > 0.001) {
        lowp float borderX = smoothstep(0.0, gap, cellUV.x) * smoothstep(1.0, 1.0 - gap, cellUV.x);
        lowp float borderY = smoothstep(0.0, gap, cellUV.y) * smoothstep(1.0, 1.0 - gap, cellUV.y);
        pixelMask = borderX * borderY;
    }

    lowp float distFromCenterX = abs(uv.x - 0.5) * 2.0;
    lowp float horizontalFade = 1.0 - smoothstep(uCenterWidth * 0.3, min(uCenterWidth + 0.40, 1.0), distFromCenterX);
    lowp float spatialAlpha = mix(uEdgeAlpha, uCenterAlpha, horizontalFade);

    lowp float finalAlpha = clamp(blockLight * pixelMask * spatialAlpha, 0.0, 1.0);

    gl_FragColor = vec4(finalRGB * finalAlpha, finalAlpha) * qt_Opacity;
}
