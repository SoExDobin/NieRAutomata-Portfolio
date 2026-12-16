#ifndef ENGINE_SHADER_NOISE_HLSLI
#define ENGINE_SHADER_NOISE_HLSLI

// Engine-wide hash and noise (the role of Unreal Random.ush). Every shader takes its random values from here instead
// of keeping its own copy; effects differ only by the arguments they pass. The functions are pure, like
// EngineShaderCommon; the only globals are the two engine noise textures below, which no constant buffer holds.
// All hashes run on PCG integer mixing, so they give the same bits on every GPU and do not lose precision for large
// inputs as frac(sin(x) * 43758.5453) does.

// Engine noise textures, generated once on the CPU with the same PCG hash (ResourceManager::Create_NoiseTextures) and
// bound by ResourceManager when it loads a shader and by Renderer for its own shaders, so draw code never binds them. Both tile; sample with a wrap sampler.
// Prefer a texture fetch to the ALU noise below when the pattern does not need to be continuous past one tile.
//   g_NoiseTexture2D 256x256: r value noise (16 cells per tile), g fBm in 0..1 (5 octaves, 8 cells at the base),
//                             b Worley F1 in cells (8 cells), a white noise.
//   g_NoiseTexture3D 64x64x64: fBm in 0..1 (4 octaves, 4 cells at the base).
Texture2D g_NoiseTexture2D;
Texture3D g_NoiseTexture3D;

// Interleaved gradient noise (Jimenez 2014): a per-pixel dither in 0..1 whose neighbours differ as much as possible,
// for jittering ray-march starts and sample rotations. A screen pattern, not a hash: keep it apart from Node_Hash*.
float Node_IGN(float2 pixel)
{
    return frac(52.9829189f * frac(dot(pixel, float2(0.06711056f, 0.00583715f))));
}

// PCG hash (Jarzynski and Olano 2020, "Hash Functions for GPU Rendering"): one uint in, one well-mixed uint out.
uint Node_PCG(uint v)
{
    const uint state = v * 747796405u + 2891336453u;
    const uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}

// pcg2d from the same paper: two uints in, both mixed with each other.
uint2 Node_PCG2D(uint2 v)
{
    v = v * 1664525u + 1013904223u;
    v.x += v.y * 1664525u;
    v.y += v.x * 1664525u;
    v = v ^ (v >> 16u);
    v.x += v.y * 1664525u;
    v.y += v.x * 1664525u;
    return v ^ (v >> 16u);
}

// Top 24 bits of a hash as a float in 0..1 (exact: a float holds 24 bits).
float Node_UintToUnit(uint v)
{
    return float(v >> 8u) * (1.f / 16777216.f);
}

// Hashes in 0..1. Float inputs are hashed by their bits, so any two different values (lattice cells, particle
// index * k + seed) give unrelated results.
float Node_HashUint(uint n)
{
    return Node_UintToUnit(Node_PCG(n));
}

float Node_Hash11(float x)
{
    return Node_UintToUnit(Node_PCG(asuint(x)));
}

float2 Node_Hash22(float2 p)
{
    const uint2 h = Node_PCG2D(asuint(p));
    return float2(Node_UintToUnit(h.x), Node_UintToUnit(h.y));
}

float Node_Hash21(float2 p)
{
    return Node_UintToUnit(Node_PCG2D(asuint(p)).x);
}

// Value noise in 0..1: a hash per lattice corner, blended with a smoothstep fade. Period 1 per cell.
float Node_ValueNoise(float2 p)
{
    const float2 cell = floor(p);
    const float2 f = frac(p);
    const float2 s = f * f * (3.f - 2.f * f);
    const float a = Node_Hash21(cell);
    const float b = Node_Hash21(cell + float2(1.f, 0.f));
    const float c = Node_Hash21(cell + float2(0.f, 1.f));
    const float d = Node_Hash21(cell + float2(1.f, 1.f));
    return lerp(lerp(a, b, s.x), lerp(c, d, s.x), s.y);
}

// Fractal sum of value noise: octave k has amplitude gain^k and frequency lacunarity^k. Not normalized: with gain g
// the result lies in 0..(1 - g^octaves) / (1 - g).
float Node_FBM(float2 p, uint octaves, float gain, float lacunarity)
{
    float total = 0.f;
    float amplitude = 1.f;
    for (uint octave = 0; octave < octaves; ++octave)
    {
        total += amplitude * Node_ValueNoise(p);
        amplitude *= gain;
        p *= lacunarity;
    }
    return total;
}

// Voronoi with one random feature point per cell (Quilez, "Voronoi edges"): distance from p to the nearest cell
// border, and the id (lattice coordinate) of the cell p lies in.
float Node_VoronoiEdge(float2 p, out float2 cellId)
{
    const float2 cell = floor(p);
    const float2 f = frac(p);

    float2 nearest = 0.f;
    float best = 8.f;
    cellId = cell;
    [unroll] for (int y = -1; y <= 1; ++y)
    [unroll] for (int x = -1; x <= 1; ++x)
    {
        const float2 g = float2(x, y);
        const float2 r = g + Node_Hash22(cell + g) - f;
        const float d = dot(r, r);
        if (d < best)
        {
            best = d;
            nearest = r;
            cellId = cell + g;
        }
    }

    best = 8.f;
    [unroll] for (int j = -2; j <= 2; ++j)
    [unroll] for (int i = -2; i <= 2; ++i)
    {
        const float2 g = float2(i, j);
        const float2 r = g + Node_Hash22(cell + g) - f;
        const float2 between = r - nearest;
        if (dot(between, between) > 1e-5f)
            best = min(best, dot(0.5f * (nearest + r), normalize(between)));
    }
    return best;
}

#endif
