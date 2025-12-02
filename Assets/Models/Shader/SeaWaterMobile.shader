Shader "SeaWater/MobileVersion"
{
    Properties
    {
        // Основные цвета воды
        _Color0("Shallow Color", Color) = (0.188, 0.912, 0.642, 0.8)
        _Color1("Mid Color", Color) = (0.188, 0.642, 0.912, 0.6)
        _Color2("Deep Color", Color) = (0.171, 0.238, 0.485, 0.4)
        _Gradient1("Gradient 1", Float) = 1
        _Gradient2("Gradient 2", Float) = 2
        _Transparency("Transparency", Range(0, 1)) = 0.8
        _DepthTransparency("Depth Transparency", Range(0, 2)) = 1.0
        
        // Рефракция
        _RefractionStrength("Refraction Strength", Range(0, 0.1)) = 0.02
        
        // Нормали
        _NormalMap("Normal Map", 2D) = "bump" {}
        _NormalStrength("Normal Strength", Range(0, 2)) = 0.5
        _NormalTiling("Normal Tiling", Float) = 1.0
        _NormalScrollSpeed("Normal Scroll Speed", Float) = 0.05
        
        // Френель
        _FresnelColor("Fresnel Color", Color) = (0.721, 0.908, 1, 0.5)
        _FresnelExp("Fresnel Exponent", Float) = 5
        
        // Пена
        _FoamTex("Foam Texture", 2D) = "white" {}
        _MainFoamIntensity("Main Foam Intensity", Float) = 1
        _MainFoamScale("Main Foam Scale", Float) = 1
        _MainFoamOpacity("Main Foam Opacity", Range(0, 1)) = 1
        _SecondaryFoamIntensity("Secondary Foam Intensity", Float) = 1
        _SecondaryFoamScale("Secondary Foam Scale", Float) = 1
        _SecondaryFoamOpacity("Secondary Foam Opacity", Range(0, 1)) = 1

        // Foam offset (для внешнего скрипта)
        _FoamOffset("Foam Offset", Vector) = (0,0,0,0)
        
        // Отражения
        _SunReflectionStrength("Sun Reflection Strength", Float) = 10
        _SunReflectionSize("Sun Reflection Size", Range(0, 1)) = 0.5
        _SunReflectionDistortion("Sun Reflection Distortion", Range(0, 2)) = 0.49
        
        // Основные волны
        _WaveFrequency("Wave Frequency", Float) = 1.0
        _WaveAmplitude("Wave Amplitude", Float) = 0.1
        _WaveSpeed("Wave Speed", Float) = 1.0
        _WaveDirection("Wave Direction", Vector) = (1, 0, 0, 0)
        
        // Настройки рендеринга
        [Toggle]_ZWrite("ZWrite", Float) = 0
        [Enum(UnityEngine.Rendering.CullMode)]_Cull("Cull", Float) = 2
        _ShadowStrength("Shadow Strength", Range(0, 1)) = 0.3
    }
    
    SubShader
    {
        Tags
        {
            "RenderType" = "Transparent"
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Transparent"
            "IgnoreProjector" = "True"
        }
        
        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }
            
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite [_ZWrite]
            Cull [_Cull]
            ZTest LEqual
            
            HLSLPROGRAM
            
            #pragma vertex vert
            #pragma fragment frag
            
            #pragma multi_compile_fog
            #pragma multi_compile_instancing
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS_CASCADE
            
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareOpaqueTexture.hlsl"
            
            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float4 tangentOS : TANGENT;
                float2 texcoord : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            
            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
                float3 normalWS : TEXCOORD2;
                float3 tangentWS : TEXCOORD3;
                float3 bitangentWS : TEXCOORD4;
                float4 screenPos : TEXCOORD5;
                float fogCoord : TEXCOORD6;
                float3 viewDirWS : TEXCOORD7;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };
            
            CBUFFER_START(UnityPerMaterial)
                float4 _Color0;
                float4 _Color1;
                float4 _Color2;
                float4 _FresnelColor;
                
                float _Gradient1;
                float _Gradient2;
                float _Transparency;
                float _DepthTransparency;
                
                float _FresnelExp;
                
                float _MainFoamIntensity;
                float _MainFoamScale;
                float _MainFoamOpacity;
                float _SecondaryFoamIntensity;
                float _SecondaryFoamScale;
                float _SecondaryFoamOpacity;
                
                float4 _FoamOffset;
                
                float _SunReflectionStrength;
                float _SunReflectionSize;
                float _SunReflectionDistortion;
                
                float _WaveFrequency;
                float _WaveAmplitude;
                float _WaveSpeed;
                float4 _WaveDirection;
                
                float _NormalStrength;
                float _NormalTiling;
                float _NormalScrollSpeed;
                
                float _RefractionStrength;
                float _ShadowStrength;
            CBUFFER_END
            
            TEXTURE2D(_FoamTex);
            SAMPLER(sampler_FoamTex);
            
            TEXTURE2D(_NormalMap);
            SAMPLER(sampler_NormalMap);
            
            float3 ApplyWave(float3 positionOS, float2 worldXZ)
            {
                float2 waveDir = normalize(_WaveDirection.xy);
                float wave = sin(dot(worldXZ, waveDir) * _WaveFrequency + _Time.y * _WaveSpeed);
                float2 waveDir2 = float2(waveDir.x * 0.5 - waveDir.y * 0.866, waveDir.x * 0.866 + waveDir.y * 0.5);
                float wave2 = sin(dot(worldXZ, waveDir2) * _WaveFrequency * 1.37 + _Time.y * _WaveSpeed * 1.17) * 0.5;
                float totalWave = (wave + wave2) * _WaveAmplitude;
                positionOS.y += totalWave;
                return positionOS;
            }
            
            float3 CalculateNormalMap(Varyings input)
            {
                float2 normalUV = input.uv * _NormalTiling + 
                                float2(_Time.y * _NormalScrollSpeed, 
                                      _Time.y * _NormalScrollSpeed * 0.7);
                
                float3 normal = UnpackNormal(SAMPLE_TEXTURE2D(_NormalMap, sampler_NormalMap, normalUV));
                normal.xy *= _NormalStrength;
                normal = normalize(normal);
                
                float3x3 TBN = float3x3(
                    normalize(input.tangentWS),
                    normalize(input.bitangentWS),
                    normalize(input.normalWS)
                );
                
                return mul(normal, TBN);
            }
            
            float CalculateShadow(float3 positionWS)
            {
                #ifdef _MAIN_LIGHT_SHADOWS
                    float4 shadowCoord = TransformWorldToShadowCoord(positionWS);
                    float shadow = MainLightRealtimeShadow(shadowCoord);
                    return lerp(1.0, shadow, _ShadowStrength);
                #else
                    return 1.0;
                #endif
            }
            
            float3 CalculateRefraction(Varyings input, float3 normalTS)
            {
                float2 screenUV = input.screenPos.xy / input.screenPos.w;
                float2 refractionOffset = normalTS.xy * _RefractionStrength;
                float2 refractedUV = screenUV + refractionOffset;
                float3 sceneColor = SAMPLE_TEXTURE2D(_CameraOpaqueTexture, sampler_CameraOpaqueTexture, refractedUV).rgb;
                return sceneColor;
            }
            
            float3 SunReflection(float3 lightDir, float3 viewDir, float3 normal, float distortion, float size, float strength)
            {
                float3 reflectionNormal = normalize(normal + (normal * distortion));
                float3 reflectVector = reflect(-viewDir, reflectionNormal);
                float specular = saturate(dot(reflectVector, lightDir));
                specular = pow(specular, lerp(64, 8196, size));
                return specular * strength;
            }
            
            Varyings vert(Attributes input)
            {
                Varyings output = (Varyings)0;
                
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, output);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
                
                VertexPositionInputs vertexInput = GetVertexPositionInputs(input.positionOS.xyz);
                
                float2 worldXZ = float2(vertexInput.positionWS.x, vertexInput.positionWS.z);
                float3 positionOSWithWave = ApplyWave(input.positionOS.xyz, worldXZ);
                
                vertexInput = GetVertexPositionInputs(positionOSWithWave);
                VertexNormalInputs normalInput = GetVertexNormalInputs(input.normalOS, input.tangentOS);
                
                output.positionCS = vertexInput.positionCS;
                output.positionWS = vertexInput.positionWS;
                output.normalWS = normalInput.normalWS;
                output.tangentWS = normalInput.tangentWS;
                output.bitangentWS = normalInput.bitangentWS;
                output.uv = input.texcoord;
                output.screenPos = ComputeScreenPos(output.positionCS);
                output.fogCoord = ComputeFogFactor(output.positionCS.z);
                output.viewDirWS = GetWorldSpaceNormalizeViewDir(vertexInput.positionWS);
                
                return output;
            }
            
            half4 frag(Varyings input) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                
                float3 normalTS = CalculateNormalMap(input);
                
                float2 screenUV = input.screenPos.xy / input.screenPos.w;
                float sceneDepth = LinearEyeDepth(SampleSceneDepth(screenUV), _ZBufferParams);
                float surfaceDepth = input.screenPos.w;
                float depthDifference = sceneDepth - surfaceDepth;
                
                float3 refractionColor = CalculateRefraction(input, normalTS);
                
                // Пена (с учётом внешнего смещения)
                float2 mainFoamUV = input.uv * _MainFoamScale + _Time.y * 0.02 + _FoamOffset.xy;
                float mainFoamTex = SAMPLE_TEXTURE2D(_FoamTex, sampler_FoamTex, mainFoamUV).r;
                float mainFoam = _MainFoamIntensity * mainFoamTex;
                float mainFoamFinal = _MainFoamOpacity * (1.0 - saturate(depthDifference / (0.2 * _MainFoamIntensity + mainFoam * mainFoam)));
                
                float2 secondaryFoamUV = input.uv * _SecondaryFoamScale + _Time.y * -0.01 + _FoamOffset.xy * 0.5;
                float secondaryFoamTex = SAMPLE_TEXTURE2D(_FoamTex, sampler_FoamTex, secondaryFoamUV).r;
                float secondaryFoamFinal = lerp((_SecondaryFoamOpacity * secondaryFoamTex * secondaryFoamTex), 0.0, saturate(depthDifference / _SecondaryFoamIntensity));
                
                float foamCombined = saturate(mainFoamFinal + secondaryFoamFinal);
                
                // Цвет воды по глубине
                float depthFactor1 = saturate(depthDifference / _Gradient1);
                float4 intermediateColor = lerp(_Color0, _Color1, depthFactor1);
                
                float depthFactor2 = saturate(depthDifference / _Gradient2);
                float4 waterBaseColor = lerp(intermediateColor, _Color2, depthFactor2);
                
                float depthAlpha = saturate(depthDifference * _DepthTransparency);
                float finalAlpha = lerp(_Transparency, waterBaseColor.a, depthAlpha);
                float3 waterColor = waterBaseColor.rgb;
                
                // Рефракция
                float refractionBlend = 1.0 - saturate(depthAlpha * 2.0);
                waterColor = lerp(waterColor, refractionColor, refractionBlend * 0.3);
                
                // Френель
                float fresnel = pow(1.0 - saturate(dot(normalTS, input.viewDirWS)), _FresnelExp);
                float3 baseColor = lerp(waterColor, _FresnelColor.rgb, fresnel * _FresnelColor.a);
                
                // Отражения солнца
                Light mainLight = GetMainLight();
                float3 sunReflection = SunReflection(
                    mainLight.direction,
                    input.viewDirWS,
                    normalTS,
                    _SunReflectionDistortion,
                    _SunReflectionSize,
                    _SunReflectionStrength
                );
                float3 reflectionColor = sunReflection * mainLight.color;
                
                // Комбинируем все эффекты
                float3 finalColor = baseColor + foamCombined + reflectionColor;
                
                // Освещение
                float NdotL = saturate(dot(normalTS, mainLight.direction));
                float3 lighting = mainLight.color * (NdotL * 0.7 + 0.3);
                
                float shadow = CalculateShadow(input.positionWS);
                lighting *= shadow;
                
                finalColor *= lighting;
                
                finalColor = MixFog(finalColor, input.fogCoord);
                
                return half4(finalColor, finalAlpha);
            }
            
            ENDHLSL
        }
    }
    
    Fallback "Universal Render Pipeline/Unlit"
}
