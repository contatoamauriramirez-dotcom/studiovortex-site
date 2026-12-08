// KotterOT - brilho de raridade (dourado)
uniform float u_Time;
uniform sampler2D u_Tex0;
varying vec2 v_TexCoord;

void main()
{
    vec4 col = texture2D(u_Tex0, v_TexCoord);
    vec3 cor = vec3(1.00, 0.80, 0.20);
    float pulso = 0.50 + 0.20 * sin(u_Time * 3.0);
    float brilho = 0.15 * sin(u_Time * 2.0 + (v_TexCoord.x + v_TexCoord.y) * 40.0);
    float lum = dot(col.rgb, vec3(0.299, 0.587, 0.114));
    vec3 tingido = cor * (0.55 + lum) + vec3(max(brilho, 0.0));
    gl_FragColor = vec4(mix(col.rgb, tingido, pulso) , col.a);
}
