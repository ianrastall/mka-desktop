// Tube City music visualizer. The mesh, light and camera share one periodic
// longitudinal coordinate. Distances for beats and light are eye-relative.
cbuffer Scene : register(b0) {
    float travel, aspect, wireframe, bearing;
    float height, turn, lens, wash;
    float markCount, columns, stepSize, phase;
    float4 marks[7];
    float4 cues[5];
};

static const float tau = 6.283185307;
static const float frequency = tau / 131072.;
static const float3 night = float3(.012,.018,.056);

struct Vertex {
    float4 pos : SV_POSITION;
    float3 uv : TEXCOORD0; // azimuth, longitudinal phase, distance ahead
};

float2 spine(float t) {
    return float2(480*sin(5*t+.7)+130*sin(9*t),380*cos(6*t)+190*sin(4*t));
}

Vertex VS(uint index : SV_VertexID) {
    uint cell = index / 6;
    uint k = index % 6;
    float2 corner = float2(k==1 || k==4 || k==5, k==2 || k==3 || k==5);
    float2 ring = float2(cell % uint(columns),cell / uint(columns)) + corner;
    float a = ring.x*tau/columns;
    float z = ring.y*stepSize-travel;
    float eye = phase*tau + travel*frequency;
    float t = eye + z*frequency;
    float lift = height/135.;
    // Round the folds out on sustained chords. The centre of the tube
    // bends smoothly through the frame even at constant speed.
    float fold = sin(3*a+7*t+sin(2*t))+.52*cos(5*a-11*t)+.44*cos(2*a+22*t);
    float radius = 405 + 45*lift + (34+15*lift)*fold + 39*sin(28*t+sin(2*a-5*t));
    float2 wall = radius*float2(cos(a),sin(a));
    float2 up = float2(-sin(bearing),cos(bearing));
    float2 right = float2(up.y,-up.x);
    float2 delta = spine(t)-spine(eye);
    float2 aim = (spine(eye+900*frequency)-spine(eye))/900.;
    float2 p = wall + (1.65+.75*lift)*(delta - z*aim*.58) + up*(120-height*.72);
    float2 view = float2(dot(p,right)-z*.085*turn,dot(p,up));
    Vertex o;
    o.uv = float3(a,t,z);
    o.pos = float4(view*float2(1./aspect,1.)*1.29*lens,(z-1.)*(12288./12287.),z);
    return o;
}

// Filaments have a broad body and a fine core. Filter the core as it
// shrinks into the distance so it cannot shimmer between pixels.
float strand(float p, float sharpness) {
    float x = abs(frac(p/tau+.5)-.5)*tau;
    float width = max(1.,fwidth(p)*sharpness*.5);
    return exp2(-x*sharpness/width)/width;
}

float3 ripples(float z, float a, float t) {
    float value=0;
    float distance=z+42*sin(3*a+11*t)+24*cos(5*a-8*t);
    [loop] for (uint i=0; i<uint(markCount); ++i) {
        float mark=marks[i>>2][i&3];
        float gap=distance-abs(mark);
        if (gap < -200) break;
        if (gap > 300) continue;
        value=max(value,exp2(-abs(gap)*.044));
        if (mark<0) value=max(value,.76*exp2(-abs(gap-82)*.055));
    }
    float arc=.5+.5*sin(4*a+16*t);
    return float3(.37,.79,1.)*value*(.026+.19*arc*arc)*(1.-smoothstep(950,2600,z));
}

float3 accents(float z, float a, float t) {
    float x=a-bearing;
    float f=cos(x-cues[2].z*.06283185);
    float3 enamel=lerp(float3(.12,1.,.74),float3(1.,.28,.1),cues[2].w);
    float r=z+58*sin(3*a+13*t);
    float3 c=float3(1.,.39,.1)*cues[0].y*exp2(-abs(r-cues[0].x)*.012)*(.36-.32*sin(x));
    c+=float3(.18,.78,1.)*cues[1].y*exp2(-abs(r-cues[1].x)*.019)*(.48+.3*sin(7*a+14*t));
    c+=enamel*cues[2].y*exp2(-abs(z-cues[2].x)*.005-8.*(1.-f));
    c+=float3(1.,.73,.36)*cues[3].y*exp2(-abs(r-cues[3].x)*.005)*(.31+.29*sin(x));
    c+=float3(.37,.96,1.)*cues[4].y*exp2(-abs(z-cues[4].x)*.0027-5.*abs(sin(x+9*t)));
    return c*smoothstep(120.,350.,z);
}

float3 wave(float z, float a) {
    float remaining=3.25-wash;
    float front=160.+1010.*remaining+525.*remaining*remaining;
    float x=(z-front)/(95.+front*.09)+.45*sin(3*a+wash);
    float envelope=smoothstep(0.,1.30,wash)*(1.-smoothstep(2.80,3.25,wash));
    return envelope*(float3(.96,.76,.39)*exp2(-abs(x)*3.)+
        float3(.54,.16,.05)*exp2(-abs(x)*.96)+float3(.08,.43,.86)*exp2(-abs(x+.54)*5.));
}

float4 PS(Vertex i) : SV_TARGET {
    float a=i.uv.x, t=i.uv.y, z=i.uv.z;
    float fog=smoothstep(3500,11700,z);
    if (wireframe>0) {
        float2 grid=float2(a*32,t*512)/tau;
        float2 delta=max(.000001,fwidth(grid));
        float2 lines=(1-smoothstep(.1,1.2,abs(frac(grid+.5)-.5)/delta))*(1-smoothstep(.18,.8,delta));
        return float4(night+float3(.23,.69,.91)*max(lines.x,lines.y)*(1.-fog),1);
    }

    // Overlapping, oppositely wound veils. Use integer harmonics of both
    // angles so every layer closes around the wall and across the loop.
    float h=height/135.;
    // Wind the distant light around the bend without sweeping the near
    // field past the viewer. The amount follows the smoothed spin rate.
    a+=z*(.00028+.00075*turn+.00012*sin(5*t));
    float v=a+2*t+.45*sin(3*t)+.17*sin(2*a-5*t)+.07*cos(3*a+13*t);
    float w=a-3*t+.35*cos(5*t)+.24*sin(2*a+7*t);
    float p=4*v+1.22*sin(w+6*t)+.4*sin(3*w+5*t);
    float q=3*w+.82*sin(2*v+4*t);
    float fold=.5+.5*cos(p);
    float voile=.5+.5*cos(q);
    float fine=9*v+1.48*sin(3*w+3*t)+.16*cos(17*a+14*t);
    float thread=strand(fine,9.)+.47*strand(3*fine+.6*sin(7*w),7.);
    float edge=strand(p,4.5)+.45*strand(p+.32,13.);
    float silk=strand(q,3.)+.4*strand(q-.27,11.);
    float3 sea=lerp(float3(.045,.28,.92),float3(.07,.94,.88),.5+.5*sin(v-3*t));
    float3 flame=lerp(float3(.46,.14,1.),float3(1.,.29,.12),.5+.5*sin(2*w+9*t+h));
    float3 col=night+float3(.028,.047,.11)*(.5+.5*sin(w+12*t));
    col+=sea*(.16*fold+.24*fold*fold+.6*edge+thread*(.26+.42*fold));
    col+=flame*(.24*voile*voile+.67*silk)*(.68+.32*sin(2*v-7*t));
    col+=float3(.68,.94,1.)*edge*edge*(.22+.58*voile);
    col*=.81+.23*cos(2*a-17*t)+.13*sin(33*t+3*w)+.2*h;
    // Fainter cross-currents give depth between the bright sheets.
    float eddy=2*a+19*t+sin(3*w)+.4*sin(5*v);
    float stream=strand(19*v+3*sin(eddy)+.5*cos(13*w),5.);
    col+=lerp(sea,flame,.5+.5*cos(eddy))*(.18*stream+.057*strand(4*eddy,2.));
    col+=float3(.08,.23,.35)*smoothstep(1200.,5400.,z);
    if (z<2900) {
        if (markCount>0) col+=ripples(z,a,t)*.76;
        if (cues[0].y+cues[1].y+cues[2].y+cues[3].y+cues[4].y>.001)
            col+=accents(z,i.uv.x,t)*(.08+.38*fold*fold+.26*silk)*(1.-.46*saturate(col));
    }
    if (wash>0) col+=.47*wave(z,i.uv.x)*(1.-.45*saturate(col));
    return float4(lerp(col,night,fog),1);
}
