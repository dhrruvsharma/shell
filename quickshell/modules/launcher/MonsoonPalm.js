.pragma library
/* Original botanical drawing for the Kerala Monsoon dial. All coordinates
 * are relative to the wheel's radius, not a particular monitor. */
function rgb(c, a) {
    return "rgba(" + Math.round(c[0]) + "," + Math.round(c[1]) + "," +
        Math.round(c[2]) + "," + a + ")";
}
function mix(a, b, t) {
    return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t,
        a[2] + (b[2] - a[2]) * t];
}
function point(p, t) {
    var s = 1-t;
    return [s*s*s*p[0][0] + 3*s*s*t*p[1][0] + 3*s*t*t*p[2][0] + t*t*t*p[3][0],
        s*s*s*p[0][1] + 3*s*s*t*p[1][1] + 3*s*t*t*p[2][1] + t*t*t*p[3][1]];
}
function tangent(p, t) {
    var s=1-t;
    var x=3*s*s*(p[1][0]-p[0][0])+6*s*t*(p[2][0]-p[1][0])+3*t*t*(p[3][0]-p[2][0]);
    var y=3*s*s*(p[1][1]-p[0][1])+6*s*t*(p[2][1]-p[1][1])+3*t*t*(p[3][1]-p[2][1]);
    var length=Math.max(0.00001,Math.sqrt(x*x+y*y));
    return [x/length,y/length];
}
function curve(ctx, p) {
    ctx.moveTo(p[0][0],p[0][1]);
    ctx.bezierCurveTo(p[1][0],p[1][1],p[2][0],p[2][1],p[3][0],p[3][1]);
}
function ell(ctx,x,y,rx,ry) {
    ctx.save();
    ctx.translate(x,y);
    ctx.scale(rx,ry);
    ctx.beginPath();
    ctx.arc(0,0,1,0,Math.PI*2);
    ctx.restore();
}
function palmTrunk(ctx, p, accent) {
    function half(t) { return 0.044*(1-t)+0.019*t+0.004*Math.pow(1-t,7); }
    function edge(t, sign) {
        var q=point(p,t), v=tangent(p,t), w=half(t);
        return [q[0]-sign*v[1]*w,q[1]+sign*v[0]*w];
    }
    ctx.beginPath();
    for(var i=0;i<=40;i++) {
        var q=edge(i/40,1);
        if (i===0) ctx.moveTo(q[0],q[1]); else ctx.lineTo(q[0],q[1]);
    }
    for(var j=40;j>=0;j--) {
        var q2=edge(j/40,-1); ctx.lineTo(q2[0],q2[1]);
    }
    ctx.closePath();
    var bark=ctx.createLinearGradient(0.23,0.64,0.53,0.28);
    bark.addColorStop(0,"#30251d");
    bark.addColorStop(0.28,"#78533d");
    bark.addColorStop(0.5,"#ad8658");
    bark.addColorStop(0.73,"#624a36");
    bark.addColorStop(1,"#9a8454");
    ctx.fillStyle=bark; ctx.fill();
    ctx.save(); ctx.clip();
    // Leaf scars wrap around the trunk and give the palm its familiar ribs.
    for (var k=1;k<34;k++) {
        var t=k/34, l=edge(t,1), r=edge(t,-1), c=point(p,t);
        ctx.beginPath(); ctx.moveTo(l[0],l[1]);
        ctx.quadraticCurveTo(c[0],c[1]+0.014*(1-t)+0.005,r[0],r[1]);
        ctx.strokeStyle="rgba(29,22,16,0.61)"; ctx.lineWidth=0.0045*(1-t)+0.0015;ctx.stroke();
        ctx.beginPath(); ctx.moveTo(l[0],l[1]+0.005);
        ctx.quadraticCurveTo(c[0],c[1]+0.020*(1-t)+0.006,r[0],r[1]+0.005);
        ctx.strokeStyle="rgba(215,179,114,0.34)";ctx.lineWidth=0.002;ctx.stroke();
    }
    ctx.restore();
    // A fine warm reflection on the lit side of the wet trunk.
    ctx.beginPath();
    for(var m=0;m<=40;m++){
        var v=edge(m/40,-1);
        if(m===0)ctx.moveTo(v[0],v[1]);else ctx.lineTo(v[0],v[1]);
    }
    ctx.lineWidth=0.003;ctx.strokeStyle="rgba(235,199,140,0.40)";ctx.stroke();
}
function leaflet(ctx, p, t, side, spread, colors, shade) {
    var a=point(p,t), v=tangent(p,t), n=[-v[1]*side,v[0]*side];
    var envelope=Math.pow(Math.sin(Math.PI*t),0.75);
    var reach=spread*envelope*(1-0.35*t);
    var sweep=0.035*(1-t)+0.026;
    var tip=[a[0]+n[0]*reach+v[0]*sweep,
             a[1]+n[1]*reach+v[1]*sweep+0.024*envelope];
    var b=[a[0]+v[0]*(0.005+0.006*envelope), a[1]+v[1]*(0.005+0.006*envelope)];
    var mid=[(a[0]+tip[0])*0.5,(a[1]+tip[1])*0.5];
    var g=ctx.createLinearGradient(a[0],a[1],tip[0],tip[1]);
    g.addColorStop(0,rgb(colors[0],0.98));
    g.addColorStop(0.38,rgb(mix(colors[1],colors[2],shade),0.98));
    g.addColorStop(0.78,rgb(mix(colors[1],colors[2],shade*0.85),0.94));
    g.addColorStop(1,rgb(colors[2],0.9));
    ctx.beginPath();
    ctx.moveTo(a[0],a[1]);
    ctx.bezierCurveTo(mid[0]-v[0]*0.006,
        mid[1]-v[1]*0.006,tip[0]-(tip[0]-a[0])*0.19-v[0]*0.003,
        tip[1]-(tip[1]-a[1])*0.19-v[1]*0.003,tip[0],tip[1]);
    ctx.bezierCurveTo(tip[0]-(tip[0]-a[0])*0.18+v[0]*0.007,
        tip[1]-(tip[1]-a[1])*0.18+v[1]*0.007,mid[0]+v[0]*0.012,
        mid[1]+v[1]*0.012,b[0],b[1]);
    ctx.closePath();ctx.fillStyle=g;ctx.fill();
    // Tiny rib highlights remain fine and do not flatten the foliage.
    if (t<0.84 && shade>0.35) {
        ctx.beginPath();ctx.moveTo(a[0],a[1]);
        ctx.quadraticCurveTo(a[0]+n[0]*reach*0.6,a[1]+n[1]*reach*0.6,tip[0],tip[1]);
        ctx.strokeStyle=rgb(colors[2],0.25);ctx.lineWidth=0.0017;ctx.stroke();
    }
    return [a[0]+(tip[0]-a[0])*0.58,a[1]+(tip[1]-a[1])*0.58];
}
function frond(ctx, p, spread, colors, shade, count, withDrop) {
    var drop=null;
    for(var k=1;k<=count;k++){
        var t=0.07+0.89*k/(count+1);
        // Far leaflets first. The stagger and alternating tones are deliberate,
        // so the silhouette reads as a palm rather than uniformly combed lines.
        leaflet(ctx,p,t,-1,spread*0.90,colors,shade*0.72+(k%3)*0.025);
        var q=leaflet(ctx,p,t+0.009,1,spread,colors,shade+(k%3)*0.035);
        if(withDrop&&k===Math.floor(count*0.55))drop=q;
    }
    ctx.beginPath();curve(ctx,p);
    ctx.strokeStyle=rgb(colors[0],0.85);ctx.lineWidth=0.0058;ctx.lineCap="round";ctx.stroke();
    ctx.beginPath();curve(ctx,p);
    ctx.strokeStyle=rgb(colors[2],0.67);ctx.lineWidth=0.0024;ctx.stroke();
    return drop;
}
function droplet(ctx,x,y,s) {
    ell(ctx,x+s*0.13,y+s*0.23,s*1.05,s*1.20);
    ctx.fillStyle="rgba(7,28,17,0.54)";ctx.fill();
    ell(ctx,x,y,s,s*1.17);
    var g=ctx.createRadialGradient(x-s*0.34,y-s*0.48,s*0.08,x,y,s*1.17);
    g.addColorStop(0,"rgba(246,255,250,0.78)");
    g.addColorStop(0.27,"rgba(195,235,208,0.22)");
    g.addColorStop(0.62,"rgba(24,69,34,0.22)");
    g.addColorStop(0.86,"rgba(15,38,25,0.68)");
    g.addColorStop(1,"rgba(215,249,225,0.78)");
    ctx.fillStyle=g;ctx.fill();
    ctx.lineWidth=0.0018;ctx.strokeStyle="rgba(218,246,225,0.70)";ctx.stroke();
    ell(ctx,x-s*0.36,y-s*0.47,s*0.23,s*0.13);
    ctx.fillStyle="rgba(250,255,248,0.96)";ctx.fill();
}
function paint(ctx,w,h,r,accent) {
    if (w<1||h<1||r<1) return;
    ctx.save();
    ctx.clearRect(0,0,w,h);
    // x=0.20r and y=-0.90r in the wheel's coordinates.
    ctx.translate(-0.20*r,0.90*r);ctx.scale(r,r);
    // Inset from the rotating dial's minute marks.
    ctx.beginPath();ctx.arc(0,0,1-34/r,0,Math.PI*2);ctx.clip();
    // A still, dim backwater glint under the palm: no text, no scenery
    // outside the dial, no opaque rectangle that would cover its glass.
    var pool=ctx.createLinearGradient(0,0.24,0,0.84);
    pool.addColorStop(0,"rgba(23,59,50,0)");
    pool.addColorStop(0.42,"rgba(37,79,62,0.19)");
    pool.addColorStop(1,"rgba(55,98,78,0.24)");
    ctx.fillStyle=pool;ctx.fillRect(0.0,0.24,1.0,0.72);
    for(var k=0;k<13;k++){
        var y=0.33+k*0.043;
        ctx.beginPath();
        var x=0.09+0.065*(k%4);
        ctx.moveTo(x,y);
        ctx.bezierCurveTo(x+0.18,y-0.012,x+0.34,y+0.014,0.95,y);
        ctx.lineWidth=0.0019+(k%3)*0.0008;
        ctx.strokeStyle=rgb(mix([95,151,130],accent,0.22),0.13+(k%3)*0.035);
        ctx.stroke();
    }
    var c=[0.48,-0.27];
    // Damp haze behind the palm crown, a gentle diffuse highlight.
    var haze=ctx.createRadialGradient(c[0],c[1],0.03,c[0],c[1],0.52);
    haze.addColorStop(0,rgb(mix([92,139,85],accent,0.22),0.10));
    haze.addColorStop(1,"rgba(65,120,85,0)");
    ctx.fillStyle=haze;ctx.fillRect(0.10,-0.82,0.83,1.12);
    palmTrunk(ctx,[[0.275,0.95],[0.32,0.38],[0.48,0.04],c],accent);
    var dark=[[12,45,24],[37,89,43],mix([110,159,78],accent,0.24)];
    var mid=[[18,58,28],[59,120,45],mix([121,174,88],accent,0.28)];
    var light=[[31,74,30],[56,124,55],mix([145,192,105],accent,0.32)];
    var branches=[
        [ [c,[0.39,-0.43],[0.34,-0.63],[0.27,-0.57]],0.105,dark,0.38,17,false ],
        [ [c,[0.37,-0.39],[0.24,-0.39],[0.14,-0.21]],0.125,mid,0.36,19,false ],
        [ [c,[0.39,-0.20],[0.26,-0.06],[0.24,0.15]],0.112,dark,0.45,18,false ],
        [ [c,[0.46,-0.44],[0.49,-0.64],[0.53,-0.71]],0.093,mid,0.64,19,false ],
        [ [c,[0.57,-0.43],[0.62,-0.59],[0.70,-0.55]],0.100,dark,0.6,17,false ],
        [ [c,[0.65,-0.40],[0.77,-0.38],[0.81,-0.23]],0.120,mid,0.72,19,true ],
        [ [c,[0.65,-0.26],[0.79,-0.10],[0.80,0.13]],0.132,light,0.72,20,true ],
        [ [c,[0.61,-0.15],[0.65,0.05],[0.60,0.27]],0.116,mid,0.65,19,true ],
        [ [c,[0.43,-0.16],[0.41,0.00],[0.33,0.14]],0.087,light,0.82,16,false ]
    ];
    var drops=[];
    for(var j=0;j<branches.length;j++){
        var b=branches[j];
        var result=frond(ctx,b[0],b[1],b[2],b[3],b[4],b[5]);
        if(result)drops.push(result);
    }
    // Three coconuts just beneath the crown, tucked between the leaves.
    var coconuts=[[0.47,-0.249,0.026],[0.51,-0.248,0.027],[0.49,-0.217,0.030]];
    for(var n=0;n<coconuts.length;n++){
        var co=coconuts[n], cg=ctx.createLinearGradient(co[0]-co[2],co[1]-co[2],co[0]+co[2],co[1]+co[2]);
        cg.addColorStop(0,"#bbbf67");cg.addColorStop(0.45,"#839542");cg.addColorStop(1,"#263e21");
        ell(ctx,co[0],co[1],co[2],co[2]*1.27);ctx.fillStyle=cg;ctx.fill();
        ctx.strokeStyle="rgba(22,55,25,0.65)";ctx.lineWidth=0.0025;ctx.stroke();
    }
    for(var m=0;m<drops.length;m++)droplet(ctx,drops[m][0],drops[m][1],0.012+m*0.0015);
    ctx.restore();
}

// Monsoon coconut-leaf pointer (Omarchy test branch).
// The connector is a single wet frond, laid horizontally in the existing
// gap between the selected app and its name. It keeps the original ends.
function paintLeader(ctx, w, h, accent) {
    if (w < 1 || h < 1) return;
    ctx.save();
    ctx.clearRect(0, 0, w, h);
    var p = [[1, h*0.56], [w*0.31, h*0.29],
             [w*0.69, h*0.43], [w-1, h*0.53]];
    var dark = mix([33, 79, 42], accent, 0.24);
    var green = mix([97, 153, 77], accent, 0.37);
    var light = mix([169, 211, 123], accent, 0.47);

    if (w >= 24) {
        // Narrow leaflets, staggered across the arching central rib.
        // Keep height restrained when the name moves on another screen.
        var count = Math.max(5, Math.min(18, Math.floor(w/8.0)));
        for (var i=0; i<count; i++) {
            for (var side=-1; side<=1; side+=2) {
                var t=0.07+0.82*(i+(side>0?0.32:0))/count;
                var a=point(p,t),v=tangent(p,t),n=[-v[1]*side,v[0]*side];
                var taper=Math.pow(Math.sin(Math.PI*t),0.82)*(1-0.30*t);
                var reach=h*0.40*taper;
                var sweep=Math.min(w*0.10*(1-0.2*t),w-a[0]-2);
                var tip=[Math.max(1,Math.min(w-1,a[0]+v[0]*sweep+n[0]*reach)),
                         Math.max(1,Math.min(h-1,a[1]+v[1]*sweep+n[1]*reach))];
                var end=[a[0]+v[0]*Math.min(3.0,w/(count*4)),a[1]+v[1]*2.0];
                var mid=[(a[0]+tip[0])*0.5,(a[1]+tip[1])*0.5];
                var grad=ctx.createLinearGradient(a[0],a[1],tip[0],tip[1]);
                grad.addColorStop(0,rgb(dark,0.98));
                grad.addColorStop(0.43,rgb(side<0?light:green,0.97));
                grad.addColorStop(1,rgb(light,0.90));
                ctx.beginPath();ctx.moveTo(a[0],a[1]);
                ctx.quadraticCurveTo(mid[0]-v[0]*1.4,mid[1]-v[1]*1.4,tip[0],tip[1]);
                ctx.quadraticCurveTo(mid[0]+v[0]*2.7,mid[1]+v[1]*2.7,end[0],end[1]);
                ctx.closePath();ctx.fillStyle=grad;ctx.fill();
            }
        }
    }
    ctx.beginPath();curve(ctx,p);
    ctx.lineCap="round";ctx.strokeStyle=rgb(dark,0.97);ctx.lineWidth=2.1;ctx.stroke();
    ctx.beginPath();curve(ctx,p);
    ctx.strokeStyle=rgb(light,0.90);ctx.lineWidth=0.9;ctx.stroke();
    ctx.restore();
}
