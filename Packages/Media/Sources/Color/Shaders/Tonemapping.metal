#include <metal_stdlib>
using namespace metal;

// MARK: - Constants

/// SMPTE ST 2084 (PQ) EOTF constants
constant float PQ_M1 = 0.1593017578125f;  // 2610.0 / 4096.0 / 4.0
constant float PQ_M2 = 78.84375f;         // (2610.0 / 4096.0) * 128.0
constant float PQ_C1 = 0.8359375f;        // 3424.0 / 4096.0
constant float PQ_C2 = 18.8515625f;       // (2413.0 / 4096.0) * 32.0
constant float PQ_C3 = 18.6875f;          // (2392.0 / 4096.0) * 32.0

/// HLG OOTF constants (for HLG -> SDR conversion)
constant float HLG_A = 0.17883277f;
constant float HLG_B = 0.28466892f;  // 1 - 4 * HLG_A
constant float HLG_C = 0.55991073f;  // 0.5 - HLG_A * ln(4 * HLG_A)

/// Maximum luminance values (nits)
constant float SDR_WHITE_LEVEL = 100.0f;
constant float HLG_PEAK_LUMINANCE = 1000.0f;

// MARK: - Transfer Functions

/// SMPTE ST 2084 (PQ) EOTF: converts PQ-encoded value to linear light (nits).
/// Input: PQ-encoded value in [0, 1]
/// Output: Linear light in nits (0 to 10000)
float pq_eotf(float pq_value) {
    float Np = pow(pq_value, 1.0f / PQ_M2);
    float numerator = max(Np - PQ_C1, 0.0f);
    float denominator = PQ_C2 - PQ_C3 * Np;
    float linear = pow(numerator / denominator, 1.0f / PQ_M1);
    return linear * 10000.0f;  // Scale to nits
}

/// SMPTE ST 2084 (PQ) inverse EOTF: converts linear light (nits) to PQ-encoded.
/// Input: Linear light in nits
/// Output: PQ-encoded value in [0, 1]
float pq_inverse_eotf(float linear_nits) {
    float Y = linear_nits / 10000.0f;
    float Yp = pow(Y, PQ_M1);
    float numerator = PQ_C1 + PQ_C2 * Yp;
    float denominator = 1.0f + PQ_C3 * Yp;
    return pow(numerator / denominator, PQ_M2);
}

/// HLG OETF inverse: converts HLG signal to scene-linear light.
/// Input: HLG-encoded value in [0, 1]
/// Output: Scene-linear light (relative, 1.0 = reference white)
float hlg_inverse_oetf(float hlg_value) {
    if (hlg_value <= 0.5f) {
        return (hlg_value * hlg_value) / 3.0f;
    } else {
        return (exp((hlg_value - HLG_C) / HLG_A) + HLG_B) / 12.0f;
    }
}

// MARK: - BT.2390 Tone Mapping

/// BT.2390 knee function for HDR -> SDR tone mapping.
/// Implements the reference tone mapping curve from ITU-R BT.2390.
///
/// Parameters:
///   hdr_linear - Linear HDR luminance in nits
///   source_max - Source content max luminance (nits)
///   target_max - Target display max luminance (nits)
/// Returns: Tone-mapped SDR luminance in nits
float bt2390_tonemap(float hdr_linear, float source_max, float target_max) {
    // Normalize to [0, 1] range relative to source
    float s = hdr_linear / source_max;
    s = clamp(s, 0.0f, 1.0f);
    
    // Scaling ratio
    float rho = target_max / source_max;
    
    // BT.2390 knee curve parameters
    // The knee point is where compression starts
    float knee_s = 1.0f;  // Simplified: full range mapping
    
    // Apply the BT.2390 parametric curve
    // For s <= knee_s: linear mapping
    // For s > knee_s: compressed mapping
    if (s <= knee_s * rho) {
        return s * source_max;
    }
    
    // Compressed region using smooth knee function
    float t = (s - knee_s * rho) / (1.0f - knee_s * rho);
    t = clamp(t, 0.0f, 1.0f);
    
    // Smooth hermite interpolation for the knee
    float compressed = knee_s * rho + (1.0f - knee_s * rho) * (t * t * (3.0f - 2.0f * t));
    
    return compressed * source_max;
}

/// Reinhard tone mapping operator with luminance-based compression.
/// Simpler alternative to BT.2390, good for real-time processing.
///
/// Parameters:
///   hdr_linear - Linear HDR luminance (normalized, 1.0 = SDR white)
///   knee_point - Controls where compression starts (0-1)
/// Returns: Tone-mapped luminance in [0, 1]
float reinhard_tonemap(float hdr_linear, float knee_point) {
    // Modified Reinhard with knee point control
    float L = hdr_linear;
    float knee = knee_point;
    
    // Apply soft knee compression
    float denominator = L + knee * (1.0f - knee);
    if (denominator <= 0.0f) return 0.0f;
    
    return L / denominator;
}

// MARK: - Color Space Conversion

/// Rec.2020 to Rec.709 gamut mapping matrix.
/// Converts linear RGB from BT.2020 primaries to BT.709 primaries.
/// Uses the chromatic adaptation (Bradford) for accurate conversion.
float3 gamut_map_rec2020_to_rec709(float3 rec2020_rgb) {
    // BT.2020 -> BT.709 conversion matrix (with Bradford adaptation)
    // Source: ISO 22028-2 / ITU-R BT.2407
    float m00 = 1.6605f, m01 = -0.5876f, m02 = -0.0728f;
    float m10 = -0.1246f, m11 = 1.1330f, m12 = -0.0084f;
    float m20 = -0.0182f, m21 = -0.1006f, m22 = 1.1187f;
    
    float r = m00 * rec2020_rgb.x + m01 * rec2020_rgb.y + m02 * rec2020_rgb.z;
    float g = m10 * rec2020_rgb.x + m11 * rec2020_rgb.y + m12 * rec2020_rgb.z;
    float b = m20 * rec2020_rgb.x + m21 * rec2020_rgb.y + m22 * rec2020_rgb.z;
    
    float3 rec709_rgb = float3(r, g, b);
    
    // Clamp to valid range (gamut mapping may produce out-of-gamut values)
    return clamp(rec709_rgb, 0.0f, 1.0f);
}

/// Rec.709 to Rec.2020 gamut expansion (for completeness).
float3 gamut_map_rec709_to_rec2020(float3 rec709_rgb) {
    // Inverse of the above matrix
    float m00 = 0.6274f, m01 = 0.3293f, m02 = 0.0433f;
    float m10 = 0.0691f, m11 = 0.9195f, m12 = 0.0114f;
    float m20 = 0.0164f, m21 = 0.0880f, m22 = 0.8956f;
    
    float r = m00 * rec709_rgb.x + m01 * rec709_rgb.y + m02 * rec709_rgb.z;
    float g = m10 * rec709_rgb.x + m11 * rec709_rgb.y + m12 * rec709_rgb.z;
    float b = m20 * rec709_rgb.x + m21 * rec709_rgb.y + m22 * rec709_rgb.z;
    
    float3 rec2020_rgb = float3(r, g, b);
    return clamp(rec2020_rgb, 0.0f, 1.0f);
}

// MARK: - HDR to SDR Conversion Kernels

/// HDR10 (PQ + Rec.2020) to SDR (Rec.709) tone mapping kernel.
///
/// Input: BGRA texture with PQ-encoded Rec.2020 content
/// Output: BGRA texture with SDR Rec.709 content
///
/// Buffer(0): source_max_luminance (float)
/// Buffer(1): target_max_luminance (float)
/// Buffer(2): knee_point (float)
/// Buffer(3): flags (uint: bit 0 = preserve_chrominance)
kernel void tonemap_hdr10_to_sdr(
    texture2d<float, access::read> source [[texture(0)]],
    texture2d<float, access::write> destination [[texture(1)]],
    constant float& source_max_luminance [[buffer(0)]],
    constant float& target_max_luminance [[buffer(1)]],
    constant float& knee_point [[buffer(2)]],
    constant uint& flags [[buffer(3)]],
    uint2 gid [[thread_position_in_grid]]
) {
    // Check bounds
    if (gid.x >= source.get_width() || gid.y >= source.get_height()) {
        return;
    }
    
    // Read source pixel (BGRA format)
    float4 bgra = source.read(gid);
    float hdr_r = bgra.b;  // R is in B channel for BGRA
    float hdr_g = bgra.g;
    float hdr_b = bgra.r;  // B is in R channel for BGRA
    
    // Decode PQ to linear light (nits)
    float linear_r = pq_eotf(hdr_r);
    float linear_g = pq_eotf(hdr_g);
    float linear_b = pq_eotf(hdr_b);
    
    // Calculate luminance (BT.2020 coefficients)
    float luminance = 0.2627f * linear_r + 0.6780f * linear_g + 0.0593f * linear_b;
    
    // Apply BT.2390 tone mapping to luminance
    float mapped_luminance = bt2390_tonemap(
        luminance,
        source_max_luminance,
        target_max_luminance
    );
    
    // Scale color channels
    float scale = luminance > 0.001f ? (mapped_luminance / luminance) : 0.0f;
    float sdr_r = linear_r * scale;
    float sdr_g = linear_g * scale;
    float sdr_b = linear_b * scale;
    
    // Normalize to [0, 1] range for SDR
    float sdr_scale = 1.0f / target_max_luminance;
    sdr_r *= sdr_scale;
    sdr_g *= sdr_scale;
    sdr_b *= sdr_scale;
    
    // Gamut mapping: Rec.2020 -> Rec.709
    bool preserve_chrominance = (flags & 0x1u) != 0u;
    float3 sdr_rgb;
    if (preserve_chrominance) {
        // Apply gamut mapping while preserving relative luminance
        float3 rec2020 = float3(sdr_r, sdr_g, sdr_b);
        float3 rec709 = gamut_map_rec2020_to_rec709(rec2020);
        
        // Preserve the mapped luminance
        float mapped_lum_rec709 = 0.2126f * rec709.x + 0.7152f * rec709.y + 0.0722f * rec709.z;
        if (mapped_lum_rec709 > 0.001f) {
            float lum_ratio = (mapped_luminance / target_max_luminance) / mapped_lum_rec709;
            sdr_rgb = rec709 * lum_ratio;
        } else {
            sdr_rgb = rec709;
        }
    } else {
        sdr_rgb = gamut_map_rec2020_to_rec709(float3(sdr_r, sdr_g, sdr_b));
    }
    
    // Clamp final values
    sdr_rgb = clamp(sdr_rgb, 0.0f, 1.0f);
    
    // Write output (BGRA format)
    float4 output = float4(sdr_rgb.z, sdr_rgb.y, sdr_rgb.x, bgra.a);
    destination.write(output, gid);
}

/// HLG to SDR tone mapping kernel.
///
/// Input: BGRA texture with HLG-encoded Rec.2020 content
/// Output: BGRA texture with SDR Rec.709 content
kernel void tonemap_hlg_to_sdr(
    texture2d<float, access::read> source [[texture(0)]],
    texture2d<float, access::write> destination [[texture(1)]],
    constant float& knee_point [[buffer(0)]],
    constant uint& flags [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= source.get_width() || gid.y >= source.get_height()) {
        return;
    }
    
    float4 bgra = source.read(gid);
    
    // Decode HLG to scene-linear
    float linear_r = hlg_inverse_oetf(bgra.b);
    float linear_g = hlg_inverse_oetf(bgra.g);
    float linear_b = hlg_inverse_oetf(bgra.r);
    
    // HLG scene-linear is relative; 1.0 = reference white (about 203 nits for 1000 nit peak)
    // Scale to absolute luminance
    float abs_r = linear_r * HLG_PEAK_LUMINANCE;
    float abs_g = linear_g * HLG_PEAK_LUMINANCE;
    float abs_b = linear_b * HLG_PEAK_LUMINANCE;
    
    // Luminance (BT.2020)
    float luminance = 0.2627f * abs_r + 0.6780f * abs_g + 0.0593f * abs_b;
    
    // Tone map using Reinhard (simpler for HLG since it's less extreme)
    float normalized_lum = luminance / SDR_WHITE_LEVEL;
    float mapped = reinhard_tonemap(normalized_lum, knee_point);
    
    // Scale channels
    float scale = luminance > 0.001f ? (mapped * SDR_WHITE_LEVEL / luminance) : 0.0f;
    float sdr_r = abs_r * scale / SDR_WHITE_LEVEL;
    float sdr_g = abs_g * scale / SDR_WHITE_LEVEL;
    float sdr_b = abs_b * scale / SDR_WHITE_LEVEL;
    
    // Gamut mapping
    bool preserve_chrominance = (flags & 0x1u) != 0u;
    float3 sdr_rgb;
    if (preserve_chrominance) {
        float3 rec2020 = float3(sdr_r, sdr_g, sdr_b);
        float3 rec709 = gamut_map_rec2020_to_rec709(rec2020);
        float mapped_lum = 0.2126f * rec709.x + 0.7152f * rec709.y + 0.0722f * rec709.z;
        if (mapped_lum > 0.001f) {
            float lum_ratio = mapped / mapped_lum;
            sdr_rgb = rec709 * lum_ratio;
        } else {
            sdr_rgb = rec709;
        }
    } else {
        sdr_rgb = gamut_map_rec2020_to_rec709(float3(sdr_r, sdr_g, sdr_b));
    }
    
    sdr_rgb = clamp(sdr_rgb, 0.0f, 1.0f);
    
    float4 output = float4(sdr_rgb.z, sdr_rgb.y, sdr_rgb.x, bgra.a);
    destination.write(output, gid);
}

/// Simple HDR luminance compression kernel (fallback / fast path).
/// Uses Reinhard operator directly without full PQ decoding.
/// Suitable for content already in linear or near-linear space.
kernel void tonemap_reinhard_fast(
    texture2d<float, access::read> source [[texture(0)]],
    texture2d<float, access::write> destination [[texture(1)]],
    constant float& luminance_scale [[buffer(0)]],
    constant float& knee_point [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= source.get_width() || gid.y >= source.get_height()) {
        return;
    }
    
    float4 bgra = source.read(gid);
    
    // Assume input is already in linear-ish space
    float r = bgra.b;
    float g = bgra.g;
    float b = bgra.r;
    
    // Luminance (BT.709)
    float lum = 0.2126f * r + 0.7152f * g + 0.0722f * b;
    
    // Scale and apply Reinhard
    float scaled_lum = lum * luminance_scale;
    float mapped_lum = reinhard_tonemap(scaled_lum, knee_point);
    
    // Apply ratio to all channels
    float ratio = lum > 0.001f ? (mapped_lum / scaled_lum) : 1.0f;
    float out_r = r * ratio;
    float out_g = g * ratio;
    float out_b = b * ratio;
    
    // Clamp
    out_r = clamp(out_r, 0.0f, 1.0f);
    out_g = clamp(out_g, 0.0f, 1.0f);
    out_b = clamp(out_b, 0.0f, 1.0f);
    
    float4 output = float4(out_b, out_g, out_r, bgra.a);
    destination.write(output, gid);
}
