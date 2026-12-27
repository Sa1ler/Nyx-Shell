#version 440
// Весь остров одним проходом: свечение, волна, кольца, вырез, рамка, спектр.
// После правок пересобрать (пакет qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --qt6 -o island.frag.qsb island.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float ear;
    float radius;
    float flash;
    float glow;
    float amount;       // видимость музыкальных эффектов 0..1
    float phase;        // течение волны и перелива
    float waveDepth;
    float barHeight;
    vec2 itemSize;
    vec2 shapeSize;     // ширина и высота выреза вместе с «ушами»
    vec2 ring;          // прогресс колец, 1 = погасло
    vec4 bandsA;        // 12 полос: бас -> верха
    vec4 bandsB;
    vec4 bandsC;
    vec4 accent;
    vec4 accent2;
    vec4 borderColor;
};

float band(float i) {
    return dot(bandsA, step(abs(vec4(0.0, 1.0, 2.0, 3.0) - i), vec4(0.5)))
         + dot(bandsB, step(abs(vec4(4.0, 5.0, 6.0, 7.0) - i), vec4(0.5)))
         + dot(bandsC, step(abs(vec4(8.0, 9.0, 10.0, 11.0) - i), vec4(0.5)));
}

// Плавная кривая по спектру, u: 0 = центр (бас), 1 = край
float spectrum(float u) {
    float t = clamp(u, 0.0, 1.0) * 11.0;
    float i = floor(t);
    return mix(band(i), band(min(i + 1.0, 11.0)), smoothstep(0.0, 1.0, t - i));
}

// Расстояние до контура выреза (x от центра, y от верха экрана)
float notch(vec2 p) {
    float h = shapeSize.y;
    float ax = abs(p.x);
    float half_ = shapeSize.x * 0.5 - ear;
    float r = max(0.0, min(radius, min(h - ear, half_)));

    vec2 q = vec2(ax - half_ + r, p.y - h + r);
    float body = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;

    // «уши»: вогнутая дуга, правее неё расстояние до острия у края экрана
    vec2 o = vec2(ax - half_ - ear, p.y - ear);
    float flare = o.x > 0.0 ? length(vec2(o.x, max(p.y, 0.0)))
                : o.y < 0.0 ? ear - length(o)
                : 1000.0;
    return min(body, flare);
}

// Слой поверх уже нарисованного (premultiplied alpha)
void over(inout vec4 dst, vec3 c, float a) {
    a = clamp(a, 0.0, 1.0);
    dst = vec4(c * a, a) + dst * (1.0 - a);
}

void main() {
    vec2 px = qt_TexCoord0 * itemSize;
    vec2 p = vec2(px.x - itemSize.x * 0.5, px.y);
    float d = notch(p);

    // Быстрые выходы: большинству пикселей эффекты не нужны
    if (d < -2.0 && p.y < shapeSize.y - barHeight - 3.0) {   // глубина острова и панелей
        fragColor = vec4(0.0, 0.0, 0.0, qt_Opacity);
        return;
    }
    if (amount < 0.001 && d > 2.0) {                         // снаружи без музыки
        fragColor = vec4(0.0);
        return;
    }

    float half_ = shapeSize.x * 0.5 - ear;
    float side = clamp(abs(p.x) / max(half_, 1.0), 0.0, 1.0);
    vec3 tint = mix(accent.rgb, accent2.rgb, side);
    vec4 col = vec4(0.0);

    if (amount > 0.001 && d > -1.0) {
        // мягкий ореол, дышит вместе с басом
        if (glow > 0.001)
            over(col, tint, exp(-max(d, 0.0) / (4.0 + 5.0 * glow)) * glow * 0.6 * amount);

        // жидкая волна под нижним краем: дальний слой и ближний с гребнем
        float u = abs(p.x) / max(half_ - radius * 0.4, 1.0);
        float y = p.y - shapeSize.y;
        if (u < 1.0 && y > -radius && y < waveDepth * 1.4 + 2.0) {
            float taper = cos(u * 1.5708);
            float v = spectrum(u);

            float back = (v * 1.3 + 0.04 * sin(p.x * 0.07 - phase * 1.7)) * taper * waveDepth * amount;
            over(col, accent2.rgb, (1.0 - smoothstep(back - 1.5, back + 1.5, y))
                 * step(0.2, back) * 0.28 * amount);

            float front = max(0.0, v + 0.05 * sin(p.x * 0.11 + phase * 2.3)) * taper * waveDepth * amount;
            float fill = 1.0 - smoothstep(front - 0.7, front + 0.7, y);
            over(col, tint, fill * step(0.2, front) * mix(0.7, 0.2, clamp(y / max(front, 1.0), 0.0, 1.0)) * amount);
            over(col, mix(tint, vec3(1.0), 0.4),
                 (1.0 - smoothstep(0.3, 1.5, abs(y - front))) * smoothstep(0.5, 3.0, front) * 0.9 * amount);
        }

        // ударные кольца повторяют форму выреза
        for (int i = 0; i < 2; i++) {
            float t = i == 0 ? ring.x : ring.y;
            if (t < 1.0) {
                float grow = 18.0 * (1.0 - pow(1.0 - t, 3.0));
                float line = abs(d - grow) - (1.0 - t) - 0.25;
                over(col, accent.rgb, (1.0 - smoothstep(-0.6, 0.6, line)) * (1.0 - t) * 0.8 * amount);
            }
        }
    }

    // вырез и рамка
    over(col, vec3(0.0), 1.0 - smoothstep(-0.6, 0.6, d));
    float lit = max(flash, glow * amount);
    float sweep = amount * (0.5 + 0.5 * sin(p.x * 0.03 - phase * 2.0));
    vec3 stroke = mix(borderColor.rgb, mix(accent.rgb, accent2.rgb, sweep), lit);
    float width = 0.5 + 0.4 * lit;
    over(col, stroke, 1.0 - smoothstep(width - 0.5, width + 0.5, abs(d)));

    // полоски спектра внутри, у нижнего края
    float area = 2.0 * (half_ - radius);
    if (amount > 0.001 && area > 72.0 && abs(p.x) < area * 0.5 && d < 0.0) {
        float cell = (area + 3.0) / 24.0;
        float i = floor((p.x + area * 0.5) / cell);
        float w = cell - 3.0;
        float cx = -area * 0.5 + i * cell + w * 0.5;
        float level = band(floor(abs(i - 11.5)));
        float top = shapeSize.y - 2.0 - level * barHeight;
        float rr = w * 0.5 < 1.0 ? w * 0.5 : 1.0;
        vec2 q = vec2(abs(p.x - cx) - w * 0.5 + rr,
                      abs(p.y - (top + shapeSize.y - 1.0) * 0.5) - (shapeSize.y - 1.0 - top) * 0.5 + rr);
        float bar = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rr;
        over(col, mix(accent.rgb, accent2.rgb, abs(i / 23.0 - 0.5) * 2.0),
             (1.0 - smoothstep(-0.5, 0.5, bar)) * (0.35 + 0.45 * level) * amount);
    }

    fragColor = col * qt_Opacity;
}
