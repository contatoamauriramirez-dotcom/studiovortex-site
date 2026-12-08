// KotterOT - monstro PK de caveira preta (sombrio)
uniform float u_Time;
uniform sampler2D u_Tex0;
varying vec2 v_TexCoord;

void main()
{
    vec4 col = texture2D(u_Tex0, v_TexCoord);
    float lum = dot(col.rgb, vec3(0.299, 0.587, 0.114));
    float pulso = 0.12 * sin(u_Time * 3.0);
    vec3 sombra = vec3(lum * 0.25 + 0.05, lum * 0.10, lum * 0.30 + 0.08) + vec3(0.10 + pulso, 0.0, 0.12 + pulso);
    gl_FragColor = vec4(sombra, col.a);
}
