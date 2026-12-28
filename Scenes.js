.pragma library

const names = ["Камин","Костёр","Гроза","Дождь","Снег","Горная река","Птицы","Океан","Лес","Метель","Гора","Ночь","Поезд","Кафе","Разговоры"]
const ids = ["hearth", "fire", "storm", "rain", "snow", "river", "birds", "ocean", "forest", "blizzard", "mountain", "night", "train", "cafe", "voices"]
const levels = [50,39,39,82,85,59,82,73,85,21,59,85,7,85,44]
const aliases = ["fireplace","campfire","thunderstorm","rain","snow","mountain river","birds","ocean","forest","blizzard","mountain","night","train","café","conversation"]
function named(title) {
    const i = names.indexOf(title)
    return i >= 0 ? i : aliases.indexOf(title.toLowerCase())
}
function draw(c,w,h,kind,ink,ground,phase) {
    const scene=kind-4, sin=Math.sin, cos=Math.cos
    c.save()
    c.scale(w/180,h/116)
    function tone(v) { return Qt.tint(ground,Qt.alpha(ink,v)) }
    function fill(v) { c.fillStyle=tone(v); c.fill() }
    function rect(x,y,a,b,v) { c.fillStyle=tone(v); c.fillRect(x,y,a,b) }
    function dot(x,y,r,v) { c.beginPath();c.arc(x,y,r,0,Math.PI*2);fill(v) }
    function poly(p,v) {
        c.beginPath();c.moveTo(p[0],p[1])
        for(let j=2;j<p.length;j+=2)c.lineTo(p[j],p[j+1])
        c.closePath();fill(v)
    }
    function line(p,v,size) {
        c.beginPath();c.moveTo(p[0],p[1])
        for(let j=2;j<p.length;j+=2)c.lineTo(p[j],p[j+1])
        c.lineWidth=size;c.strokeStyle=tone(v);c.lineCap="round";c.lineJoin="round";c.stroke()
    }
    function pine(x,y,h,v) {
        rect(x-h*.03,y-h*.63,h*.06,h*.65,v)
        for(let i=0;i<3;i++) {
            const r=h*(.14+i*.052),top=y-h+i*h*.18
            poly([x,top,x-r,top+h*.5,x+r,top+h*.5],v)
        }
    }
    function hill(y,a,v,k) {
        let p=[-1,120]
        for(let x=0;x<=182;x+=2)p.push(x,y+a*sin(x*.039+k)+a*.41*sin(x*.074+k))
        poly(p.concat([182,120]),v)
    }
    function woods(y,h,v) {
        for(let j=0;j<24;j++)pine(j*8,y+5*sin(j*.8),h*(.55+.45*Math.abs(cos(j*4))),v)
        rect(0,y-5,180,120-y+5,v)
    }
    function moon(x,y,r) {
        dot(x,y,r*1.35,.26);dot(x,y,r,.95)
    }
    function peak(x,y,r,v) {
        poly([x-r,y+r*.86,x-r*.43,y+r*.32,x-r*.29,y+r*.26,x,y,x+r*.24,y+r*.24,x+r*.33,y+r*.28,x+r,y+r*.86],v)
        poly([x,y,x+r*.24,y+r*.24,x+r*.33,y+r*.28,x+r,y+r*.86,x+r*.13,y+r*.59,x+r*.18,y+r*.47],v*.52)
        poly([x-r*.39,y+r*.3,x,y,x+r*.24,y+r*.24,x+r*.07,y+r*.16,x-r*.02,y+r*.24,x-r*.08,y+r*.18],.88)
    }
    function bird(x,y,r) {
        c.beginPath();c.moveTo(x-r,y);c.quadraticCurveTo(x-r*.26,y-r*.28,x,y+r*.48)
        c.quadraticCurveTo(x+r*.45,y-r*.42,x+r,y-r*.15)
        c.quadraticCurveTo(x+r*.44,y+r*.13,x,y+r*.86)
        c.quadraticCurveTo(x-r*.35,y+r*.2,x-r,y);fill(.02)
    }
    function fire(x,y,r) {
        for(let k=0;k<3;k++) {
            const a=r*(1-k*.27), d=sin(phase*3+k)*a*.08
            c.beginPath(); c.moveTo(x,y)
            c.bezierCurveTo(x-a*.63,y,x-a*.28,y-a*.46,x-a*.25,y-a*.65)
            c.quadraticCurveTo(x-a*.08,y-a*.53,x-a*.12,y-a*.38)
            c.quadraticCurveTo(x+a*.17,y-a*.68,x+d,y-a)
            c.bezierCurveTo(x+a*.52+d,y-a*.52,x+a*.44,y,x,y);fill(.54+k*.22)
        }
        for(let i=0;i<10;i++)dot(x+sin(i*17+phase)*r*.44,y-r*(.35+((i*.31+phase/Math.PI)%1)),.8,.8)
    }
    function cloud(x,y,r,v) {
        dot(x,y,r,v);dot(x+r*1.1,y+r*.2,r*.8,v);dot(x-r,y+r*.3,r*.7,v)
        rect(x-r,y,r*2,r*.99,v)
    }
    for(let i=0;i<28;i++)dot((i*73)%180,(i*31)%72,.45+i%3*.25,.46+.22*cos(i+phase))
    switch(scene) {
    case 0:
        for(let i=0;i<6;i++)for(let j=-1;j<7;j++)rect(j*31+i%2*15,14+i*15,29,13,.19+.06*sin(j+i))
        rect(0,10,180,7,.42);rect(31,33,118,74,.42);rect(37,39,106,68,.02)
        dot(90,77,33,.12);fire(89,95,46)
        line([56,97,119,90],.37,8);line([62,89,117,99],.19,9)
        rect(14,103,152,8,.5);break
    case 1:
        moon(140,22,12);hill(68,15,.34,4);woods(92,52,.15)
        pine(16,107,86,.02);pine(162,109,60,.02);hill(104,4,.04,1)
        fire(90,94,58);line([60,102,119,91],.55,7);line([61,92,119,102],.32,8);break
    case 2:
        hill(76,12,.38,1);hill(92,10,.19,4)
        poly([111,20,77,61,97,56,75,98,117,47,95,51,133,20],1)
        for(let i=0;i<5;i++)cloud(42*i,5+sin(i)*9,27,.35)
        woods(112,28,.02);break
    case 3:
        cloud(94,29,22,.59);cloud(131,34,17,.34)
        hill(94,10,.29,2);woods(112,35,.1)
        for(let i=0;i<39;i++){
            const x=i*43%194,y=52+((i*.37+phase/Math.PI)%1)*54
            line([x,y,x-4,y+8],.73,1.2)
        }break
    case 4: case 9:
        if(scene===4) moon(126,27,16)
        hill(70,10,.42,1);woods(91,43,.23);hill(91,7,.69,3)
        pine(37,91,58,.07);pine(62,96,39,.18);hill(109,6,.34,0)
        for(let i=0;i<62;i++){
            const x=(i*71+31*sin(i*2.31)+40+phase*180/Math.PI*(scene===9?1:0))%180,y=(i*47+23*cos(i*3.9)+24+phase*116/Math.PI)%116
            if(scene===9)line([x,y,x-14-i%12,y+4],.85,1.1)
            else dot(x,y,.55+i%4*.34,.97)
        }break
    case 5: case 10:
        moon(131,29,17);peak(31,39,85,.41);peak(93,scene===10?10:26,102,.59)
        hill(83,12,.24,4);hill(99,11,.11,1)
        if(scene===5){
            c.beginPath();c.moveTo(102,65);c.bezierCurveTo(16,88,161,81,41,116)
            c.lineTo(128,116);c.bezierCurveTo(164,76,34,88,102,65);fill(.82)
            pine(29,106,47,.03);pine(158,105,59,.03)
        } else woods(117,23,.03)
        break
    case 6: case 11:
        moon(113,40,25)
        if(scene===11)dot(123,31,23,.09)
        hill(84,12,.39,1);hill(96,9,.21,4)
        if(scene===6) {
            bird(79,43,16);bird(111,54,10);bird(53,29,8);bird(141,24,7)
            hill(109,8,.05,2)
        } else {
            woods(114,33,.07);pine(23,111,75,.01);pine(150,117,54,.01)
            for(let i=0;i<14;i++)dot((i*53)%180,72+i*17%40,1.2,.65+.3*sin(i+phase))
        }break
    case 7:
        moon(121,41,21);rect(0,53,180,63,.46)
        for(let i=0;i<6;i++)hill(61+i*10,4,.38-i*.067,i+phase)
        for(let i=0;i<8;i++) {
            const x=121+5*sin(i*3+phase), y=55+i*5
            line([x-13+i,y,x+13-i,y],.85-i*.06,1.6)
        }
        bird(52,38,10);bird(72,29,6);break
    case 8:
        moon(92,35,19);woods(82,42,.4);woods(107,53,.22)
        for(let j=0;j<7;j++)pine([2,26,51,124,146,166,179][j],113,55+41*Math.abs(cos(j*1.1)),.06)
        hill(111,5,.02,4);break
    case 12:
        moon(134,22,13);hill(68,12,.29,2);woods(76,24,.16)
        rect(0,84,180,6,.04)
        for(let i=0;i<5;i++)rect(i*40+4,90,6,26,.06)
        rect(0,49,116,30,.04);poly([116,49,132,49,158,69,158,79,116,79],.04)
        for(let i=0;i<8;i++)rect(3+i*14,54,10,10,.75)
        poly([121,54,131,54,145,65,121,65],.85);dot(152,73,2,1)
        for(let i=0;i<6;i++)dot(14+25*i,80,5,.08)
        line([0,72,142,72],.61,2);break
    case 13:
        rect(0,94,180,22,.31);dot(121,72,16,.8);dot(121,72,10,.09)
        rect(53,57,62,22,.88);dot(84,75,20,.88);rect(54,71,60,15,.88)
        line([43,96,130,96],.85,4);line([53,58,113,58],.41,3)
        for(let j=0;j<3;j++){
            const x=68+16*j
            c.beginPath();c.moveTo(x,48);c.bezierCurveTo(x+14,35,x-12,34,x+3*sin(phase+j),19)
            c.strokeStyle=tone(.74);c.lineWidth=3;c.stroke()
        }break
    case 14:
        for(let j=0;j<2;j++) {
            const x=65+j*53,y=40+j*23,v=j?.59:.93
            dot(x-16,y,19,v);dot(x+16,y,19,v);rect(x-16,y-19,32,38,v)
            poly([x-15,y+12,x+15,y+12,x+(j?24:-24),y+31],v)
            for(let k=-1;k<=1;k++)dot(x+k*13,y,3,.11)
        }break
    }
    const fade=c.createLinearGradient(0,99,0,116)
    fade.addColorStop(0,Qt.alpha(ground,0));fade.addColorStop(1,ground)
    c.fillStyle=fade;c.fillRect(0,99,180,17)
    c.restore()
}
