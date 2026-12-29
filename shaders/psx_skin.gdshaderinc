#define CHUNK(v, texels) ((floor((v) * (texels)) + 0.5) / (texels))
#define CHUNK_TEX(tex, uv, texels) textureGrad(tex, CHUNK(uv, texels), dFdx(uv), dFdy(uv))
#define TONES(v, count) (floor((v) * (count) + 0.5) / (count))
#define FACET(n, amount) normalize(mix(n, normalize(cross(dFdx(VERTEX), dFdy(VERTEX))) * sign(dot(cross(dFdx(VERTEX), dFdy(VERTEX)), VIEW)), amount))
