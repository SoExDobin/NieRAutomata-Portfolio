# 04 PBR, IBL 조명

[← README](../README.md) | [이전: 03 공용 셰이더 구조와 Render Target 셰이딩](03-shader-render-target.md) | [다음: 05 캐릭터 전투 시스템](05-combat.md)

기술: PBR, Cook-Torrance GGX, IBL, HDR

원작 화면과 Blender 렌더를 기준으로 텍스처에 재질 값을 넣었지만, 확산광만 계산하는 기존 식으로는 머리카락이 의도한 색과 음영으로 나오지 않았습니다. 머리카락은 다른 부위보다 Metallic 값이 높아 주변이 비치는 반사가 색을 정하므로, 반사에 쓸 주변 데이터가 필요했습니다. 그래서 Metallic과 Roughness를 G-buffer(`RT_MATERIAL`)에 담아 PBR 조명으로 계산하고, 주변 장면을 큐브맵으로 찍어 반사에 쓰는 IBL을 더했습니다.

```text
// Node_ShadingSurface (EngineShaderMaterial.hlsli)
f0 = lerp(0.04, albedo, metallic)              // DIELECTRIC_F0 = 0.04
environmentBRDF = (A, B)                       // BRDF LUT(N·V, roughness), 준비 전에는 근사식
diffuse  = albedo × (1 - metallic) × (Irradiance(normal) + 직접광)
radiance = Prefilter(reflect(-toEye, normal), mip = roughness × 마지막 mip)
specular = radiance × (f0 × A + B) + 직접광 GGX
```

## 직접광

`Node_DirectLight`가 Cook-Torrance GGX로 계산합니다. 분포는 `Node_DistributionGGX`, 가시성은 `Node_VisibilitySmithGGXCorrelated`, 프레넬은 `Node_FresnelSchlick`입니다.

## 환경 캡처와 필터: `Renderer`

1. 방향광이 있는 화면에서만, 카메라 자리에서 큐브 한 면(128×128, RGBA16F)을 프레임마다 하나씩 찍습니다(`Begin_EnvironmentFace`, `End_EnvironmentFace`). 타이틀, 로딩 화면은 찍지 않습니다.
2. 여섯 면이 모이면 `Filter_Environment`가 `EnvironmentShader.hlsl`의 Compute 패스로 거릅니다.
   - `Prefilter`: 거칠기별 반사 큐브, mip 6단계(mip m의 거칠기 = m / 5)
   - `Irradiance`: 확산 조도 큐브(32×32)
   - `BrdfLut`: split-sum LUT(128×128)
3. 조명 셰이더는 `Bind_Environment`로 이 결과를 받습니다. LUT가 준비되기 전에는 근사식으로 (A, B)를 구합니다(`Node_EnvironmentBRDF`).

## 결과

Metallic이 1에 가까우면 확산광 몫이 거의 0이 되고, 반사 색 f0는 albedo, 곧 머리카락 색이 됩니다. 윗면은 하늘을, 아랫면은 바닥을 비추므로 텍스처의 재질 값을 바꾸지 않고도 머리카락이 은색으로 보이고 위아래 명암이 나뉩니다. 드레스와 무기도 같은 조명으로 계산됩니다.

## 관련 파일

| 파일 | 내용 |
| --- | --- |
| [`Engine/bin/shaders/EngineShaderMaterial.hlsli`](../Engine/bin/shaders/EngineShaderMaterial.hlsli) | `Node_ShadingSurface`, `Node_DirectLight`, `Node_EnvironmentBRDF`, GGX 함수 |
| [`Engine/bin/shaders/EnvironmentShader.hlsl`](../Engine/bin/shaders/EnvironmentShader.hlsl) | `BrdfLut`, `Prefilter`, `Irradiance` 패스 |
| [`Engine/bin/shaders/DeferredShader.hlsl`](../Engine/bin/shaders/DeferredShader.hlsl) | 조명 패스에서 PBR, IBL 적용 |
| [`Engine/private/Renderer.cpp`](../Engine/private/Renderer.cpp) | 환경 큐브 생성, 면 캡처, 필터, 바인딩 |
| [`Engine/public/Engine_Rendering_Const.h`](../Engine/public/Engine_Rendering_Const.h) | `ENVIRONMENT_CAPTURE_SIZE`, `ENVIRONMENT_MIP_COUNT`, `IRRADIANCE_SIZE`, `BRDF_LUT_SIZE` |
