import SwiftUI
import WebKit

struct Wudu:View {
    @AppStorage(PrayerProfile.key) private var profile=PrayerProfile.pending
    @State private var angle = -25.0
    static let steps:[[String]] = [
  [
    "Vorbereiten",
    "Empfohlen",
    "Fasse im Herzen die Absicht, Wudu zu machen. Du brauchst dafür keinen gesprochenen Satz. Nimm sauberes, reinigendes Wasser. Entferne wasserundurchlässige Schichten und lockere enge Ringe. Beginne mit Bismillāh.",
    "بِسْمِ اللَّهِ",
    "Bismillāh",
    "Im Namen Allahs."
  ],
  [
    "Hände waschen",
    "3× empfohlen",
    "Wasche beide Hände bis einschließlich der Handgelenke. Beginne rechts. Lass Wasser zwischen die Finger und unter bewegliche Ringe gelangen."
  ],
  [
    "Mund ausspülen",
    "3× empfohlen",
    "Nimm mit der rechten Hand Wasser in den Mund. Bewege es durch den Mund und spucke es aus. Nimm für jede Wiederholung frisches Wasser."
  ],
  [
    "Nase reinigen",
    "3× empfohlen",
    "Nimm mit der rechten Hand etwas Wasser und ziehe es sanft in die Nase. Schnäuze es mit Hilfe der linken Hand aus. Beim Fasten besonders vorsichtig vorgehen."
  ],
  [
    "Gesicht waschen",
    "1× Pflicht · 3× empfohlen",
    "Wasche vom üblichen Haaransatz bis unter das Kinn und von Ohr zu Ohr. Auch die Seiten der Nase erreichen. Bei dünnem Bart die Haut mitwaschen, bei dichtem Bart die Außenseite waschen und mit feuchten Fingern durch den Bart fahren."
  ],
  [
    "Arme waschen",
    "Je 1× Pflicht · 3× empfohlen",
    "Wasche die rechte Hand von den Fingerspitzen bis über den Ellenbogen, danach die linke Seite. Der ganze Ellenbogen und die Rückseite des Arms gehören dazu."
  ],
  [
    "Kopf bestreichen",
    "1× · Pflichtanteil beachten",
    "Befeuchte deine Hände neu. Streiche vom vorderen Haaransatz über den Kopf bis zum Nackenansatz und zurück. Hanafitisch ist mindestens ein Viertel des Kopfes zu bestreichen. Übe hier den ganzen Kopf."
  ],
  [
    "Ohren bestreichen",
    "1× empfohlen",
    "Streiche mit den feuchten Zeigefingern über die inneren Ohrmuscheln und mit den Daumen hinter den Ohren entlang. Dringe nicht in den Gehörgang ein."
  ],
  [
    "Füße waschen",
    "Je 1× Pflicht · 3× empfohlen",
    "Wasche erst den rechten, dann den linken Fuß einschließlich beider Knöchel. Achte auf Fersen, Sohlen und alle Zehenzwischenräume. Lass keine Stelle trocken."
  ],
  [
    "Nach der Waschung",
    "Freiwilliges Bekenntnis",
    "Prüfe, ob das Wasser alle Pflichtstellen erreicht hat. Das folgende Bekenntnis kannst du nach dem Wudu sprechen. Wenn du im Toilettenraum bist, kannst du dafür nach draußen gehen.",
    "أَشْهَدُ أَنْ لَا إِلٰهَ إِلَّا اللَّهُ وَأَنَّ مُحَمَّدًا عَبْدُ اللَّهِ وَرَسُولُهُ",
    "Aschhadu an lā ilāha illā llāh, wa anna Muḥammadan ʿabdu llāhi wa rasūluh.",
    "Ich bezeuge, dass es keinen Gott außer Allah gibt und dass Muhammad Allahs Diener und Gesandter ist."
  ]
]
    @State private var index=0
    @State private var paused=false
    @StateObject private var voice=ReaderVoice()
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let row=Self.steps[index]
        Screen {
            Text("Hanafitischer Lernweg · Schritt \(index+1) von \(Self.steps.count)").font(.caption)
            ProgressView(value:Double(index+1),total:Double(Self.steps.count))
            Text(row[0]).font(.title.bold())
            if (index==0 || index==Self.steps.count-1) && (profile == .male || profile == .female) {
                PrayerModel(pose:.straight,yaw:angle,profile:profile).id(profile).frame(height:230)
                    .accessibilityLabel("Übungsfigur · "+row[0])
                Slider(value:$angle,in:-180...180).accessibilityLabel("Ansicht drehen")
            } else {
                WashScene(index:index,paused:paused || reduced).frame(height:230)
                    .id(String(index)+String(paused || reduced)).accessibilityLabel(row[0])
                HStack {
                    Text("Zum Drehen wischen").font(.caption)
                    Spacer()
                    if !reduced {Button(paused ? "Fortsetzen" : "Pause"){paused.toggle()}}
                }
            }
            HStack {
                Button("Zurück"){voice.stop();index-=1}.disabled(index==0)
                Spacer()
                Button(index==9 ? "Von vorne" : "Weiter"){voice.stop();index=(index+1)%Self.steps.count;Haptics.selection()}
            }.buttonStyle(.bordered)
            Panel {
                Text(row[1]).foregroundStyle(Theme.accent)
                Text(row[2])
                Button("Schritt vorlesen"){voice.stop();voice.say(row[2],"de-DE")}
                if row.count==6 {
                    Text(row[3]).font(.title2)
                    Text(row[4]).italic()
                    Text(row[5])
                    Button("Arabisch anhören"){voice.stop();voice.say(row[3],"ar-SA")}
                } else {Text("Für diesen Schritt ist keine besondere Formel nötig.").font(.caption)}
                Text(voice.note)
            }
            DisclosureGroup("Hinweise und Quellen") {
                Text("Beispiel mit unbedeckten Füßen. Die Rechtsschulen unterscheiden sich unter anderem bei Absicht und Reihenfolge. Wudu ersetzt keine erforderliche Ganzwaschung.")
                Link("Koran 5,6",destination:URL(string:"https://quran.com/5/6")!)
                Link("Bukhari 159",destination:URL(string:"https://sunnah.com/bukhari:159")!)
                Link("Muslim 234a",destination:URL(string:"https://sunnah.com/muslim:234a")!)
            }
        }.navigationTitle("Gebetswaschung").onDisappear{voice.stop()}
    }
}
private struct WashScene:UIViewRepresentable {
    let index:Int
    let paused:Bool
    func makeUIView(context:Context)->WKWebView {
        let config=WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let view=WKWebView(frame:.zero,configuration:config)
        view.isOpaque=false
        view.backgroundColor = .clear
        view.scrollView.isScrollEnabled=false
        let html = #"""
<meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'">
<style>body,html,canvas{margin:0;width:100%;height:100%;overflow:hidden;touch-action:none}</style>
<canvas id="wash"></canvas><script>
let wa=[.28,.38,.72,.72,.2,.26,1,.48,.8,.2][\#(index)],still=\#(paused);
function washModel(c,i){
 const ctx=c.getContext('2d')
 let drag=null,time=0,last=0,prev=-10
 c.onpointerdown=e=>{drag=e.clientX;c.setPointerCapture(e.pointerId)}
 c.onpointermove=e=>{if(drag!==null){wa+=(e.clientX-drag)*.012;drag=e.clientX}}
 c.onpointerup=c.onpointercancel=()=>drag=null
 const pearl=['#fff5d5','#d7bb88','#8a6c45'],jade=['#87cba5','#407b64','#183e36'],water=['#efffff','#5beafa','#248ca7']
 function frame(now){
 if(!c.isConnected)return
 requestAnimationFrame(frame)
 if(now-last<40||document.hidden||still&&prev===wa)return
 if(!still)time+=Math.min(60,now-last);last=now;prev=wa
 const w=c.clientWidth,h=c.clientHeight,d=Math.min(devicePixelRatio||1,2),unit=Math.min(w/3,h/2.5)
 if(c.width!==Math.round(w*d)||c.height!==Math.round(h*d)){c.width=w*d;c.height=h*d}
 ctx.setTransform(d,0,0,d,w/2,h*.51);ctx.clearRect(-w,-h,2*w,2*h)
 const scene=[],co=Math.cos(wa),si=Math.sin(wa),tilt=i===1||i===5||i===8?.48:.12
 function point([x,y,z]){const depth=z*co-x*si;return [(x*co+z*si)*unit,(y*Math.cos(tilt)+depth*Math.sin(tilt))*unit,depth*Math.cos(tilt)-y*Math.sin(tilt)]}
 function ball(p,r,col=pearl){let [x,y,z]=point(p);scene.push([z,x,y,r*unit,col])}
 const mix=(a,b,t)=>a.map((v,k)=>v+(b[k]-v)*t)
 function limb(a,b,r,s=r,col=pearl){let n=Math.max(2,Math.ceil(Math.hypot(...a.map((v,k)=>v-b[k]))/(.42*Math.min(r,s))));for(let j=0;j<=n;j++)ball(mix(a,b,j/n),r+(s-r)*j/n,col)}
 const u=(time%3400)/3400,f=(1-Math.cos(2*Math.PI*u))/2,side=time%6800<3400?-1:1
 function drops(p){for(let j=0;j<7;j++){const v=(u*3+j/7)%1;ball([p[0]+Math.sin(j*4)*.11,p[1]+.28*v,p[2]+.08+.05*Math.cos(j)],.045*(1-.65*v),water)}}
 function palm(x,y,z,scale,sign,up=-1){
 const p=(a,b,k=0)=>[x+a*scale*sign,y+b*scale*up,z+k*scale]
 limb(p(0,-.12),p(0,.12),.158*scale,.18*scale)
 for(let j=0;j<4;j++){let l=[.35,.46,.51,.445][j];limb(p((j-1.5)*.084,.12),p((j-1.5)*.111,l,.05),.046*scale,.038*scale)}
 limb(p(.12,0),p(.26,.205,.08),.065*scale,.045*scale)
 }
 if(i===1||i===5){
 for(let s of [-1,1]){
 const x=s*(i===5?.42:.49),sc=i===5?1.42:1.75,y=i===5?-.44:.1
 limb([x,y+.15,0],[x,1.27,0],.13*sc,.19*sc)
 palm(x,y,0,sc,-s)
 if(s===side)drops([x+.12*Math.sin(u*15),y-.47*sc+u*(i===5?2.16:1.12),.33])
 }
 }else if(i===8){
 for(let s of [-1,1]){
 let x=.48*s
 limb([x,-1.02,-.35],[x,.34,-.35],.26,.196)
 limb([x,.41,-.49],[x,.57,.45],.255,.258)
 for(let n=0;n<5;n++)limb([x+s*(n-2)*.12,.6,.4],[x+s*(n-2)*.14,.6,.87-.065*n],.094-.008*n)
 for(let t of [-1,1])ball([x+.17*t,.21,-.35],.11)
 if(s===side)drops([x+.24*Math.sin(u*18),.37-.49*u,.92-1.36*u])
 }
 }else{
 limb([0,-.46,0],[0,.06,.035],.535,.425)
 limb([0,.31,0],[0,.81,0],.22,.27)
 limb([-.69,1.22,0],[.69,1.22,0],.55,.55,jade)
 for(let s of [-1,1]){
 ball([.49*s,-.1,0],.114)
 if(i===7){let p=[s*.59,-.18+.16*f,.1*Math.cos(u*6.28)];ball(p,.078,water);limb([s*.91,.72,.38],p,.12,.064)}
 if(i===4||i===6){
 let a=i===6?Math.PI*f:0
 let p=i===4?[s*(.23+.07*Math.sin(u*6.28)),-.62+u*.96,.49]:[s*.205,-.45-.51*Math.sin(a),.53*Math.cos(a)]
 limb([s*.91,.64,.65],p,.135,.11);ball(p,.151);ball([p[0],p[1]-.062,p[2]+.133],.075,water)
 }else if(i!==7&&(s===-1||i===0||i===9)){
 let p= i===2||i===3?[s*.32*(1-f),.62-f*(i===2?.49:.69),.85-.24*f]:[s*.31,.63,.61]
 limb([s*.88,1.12,.4],p,.148,.118)
 palm(...p,.78,-s)
 if(i===2||i===3)drops([p[0],p[1]-.19,p[2]+.04])
 }
 }
 }
 scene.sort((a,b)=>a[0]-b[0])
 for(const [,x,y,r,p] of scene){const g=ctx.createRadialGradient(x-.32*r,y-.38*r,0,x,y,r);g.addColorStop(0,p[0]);g.addColorStop(.7,p[1]);g.addColorStop(1,p[2]);ctx.fillStyle=g;ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fill()}
 }
 requestAnimationFrame(frame)
}

washModel(document.querySelector("canvas"),\#(index))
</script>
"""#
        view.loadHTMLString(html,baseURL:nil)
        return view
    }
    func updateUIView(_ uiView:WKWebView,context:Context){}
}
