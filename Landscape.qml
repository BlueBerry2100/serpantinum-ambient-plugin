import QtQuick
import "Scenes.js" as Scenes

Canvas {
    id: art
    required property color ink
    required property color ground
    property int kind: 0
    property bool live: false
    property real phase: 0
    property bool banner: false
    onInkChanged: requestPaint()
    onGroundChanged: requestPaint()
    onKindChanged: requestPaint()
    onLiveChanged: requestPaint()
    Timer {
        interval: art.banner ? 340 : 110
        running: art.live && art.visible
        repeat: true
        onTriggered: { art.phase = (art.phase + interval * 0.000647) % (Math.PI * 2); art.requestPaint() }
    }
    onPaint: {
        const c = getContext("2d"), w=width, h=height
        if (!w || !h) return
        c.reset()
        const r = Math.min(10,h/3)
        c.beginPath()
        c.moveTo(r,0); c.lineTo(w-r,0); c.quadraticCurveTo(w,0,w,r)
        c.lineTo(w,h); c.lineTo(0,h); c.lineTo(0,r); c.quadraticCurveTo(0,0,r,0)
        c.clip()
        const sky=c.createLinearGradient(0,0,0,h)
        sky.addColorStop(0,ground); sky.addColorStop(1,Qt.tint(ground,Qt.alpha(ink,0.28)))
        c.fillStyle=sky; c.fillRect(0,0,w,h)
        if (kind >= 4) { Scenes.draw(c,w,h,kind,ink,ground,phase); return }
        function disc(x,y,r,color) {
            c.fillStyle=color; c.beginPath(); c.arc(x,y,r,0,Math.PI*2); c.fill()
        }
        const mx=w*(banner ? 0.78 : (kind===1 ? 0.34 : 0.69)), my=h*0.38
        const sun=Math.min(w*0.13,h*0.18)
        disc(mx,my,sun*1.65,Qt.alpha(ink,0.09))
        disc(mx,my,sun,ink)
        for (let i=0;i<(banner?40:13);++i) {
            const x=w*((i*0.618+0.09)%1), y=h*(0.07+0.41*((i*0.376+0.21)%1))
            if (Math.abs(x-mx)>sun*1.6)
                disc(x,y,0.55+i%3*0.27,Qt.alpha(ink,0.53+0.3*Math.cos(phase*2+i)))
        }
        function ridge(x,j) {
            const f=x/w
            const waves = 0.105*Math.sin(f*7+j*1.63+kind+phase*(kind===1?1:0))
                        + 0.056*Math.cos(f*12+j*2.8+kind*1.5)
            const peaks = 0.15*Math.abs(Math.sin(f*8+j*1.65))+0.038*Math.cos(f*23+j)
            return h*(0.46+j*0.115 + (kind===0 ? peaks-0.06 : waves))
        }
        for(let j=0;j<5;j++) {
            c.fillStyle=Qt.tint(ground,Qt.alpha(ink,[0.48,0.34,0.22,0.11,0][j]))
            c.beginPath();c.moveTo(0,h)
            for(let x=0;x<=w+2;x+=2) c.lineTo(x,ridge(x,j))
            c.lineTo(w,h);c.closePath();c.fill()
            if ((kind===2 || banner) && (j===2 || j===3)) {
                for(let i=0;i<w/5;i++) {
                    const x=i*5, y=ridge(x,j)+2, size=h*(0.05+0.12*((i*0.437)%1))*(j===3?1.35:0.68)
                    for(let k=0;k<3;k++) {
                        const top=y-size+k*size*0.2, d=size*(0.15+k*0.045)
                        c.beginPath(); c.moveTo(x,top)
                        c.lineTo(x-d,top+size*0.65); c.lineTo(x+d,top+size*0.65); c.fill()
                    }
                }
            }
        }
        if(banner) {
            const shade=c.createLinearGradient(0,0,w,0)
            shade.addColorStop(0,ground);shade.addColorStop(0.43,ground)
            shade.addColorStop(0.72,Qt.alpha(ground,0))
            c.fillStyle=shade;c.fillRect(0,0,w,h)
        }
    }
}
