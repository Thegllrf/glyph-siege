// Builds the three oldest models, 弓 (bow), 引 (draw) and 口 (maw), from nothing but the numbers below:
//   node blender/strokes.mjs
// They were made by this script on the first day of the project (2026-12-25). No model from elsewhere is in them.
import {writeFileSync} from 'node:fs'
const theme = {
bow: ['0AC5E6','C5EEF2','007E97','F9B532'],
draw:['FFC02B','FFF0BF','DC6C12','56DEEA'],
maw:['FF2636','F55040','AA1230','FF7244']}
const c3=(s)=>s.match(/../g).map(x=>Math.pow(parseInt(x,16)/255,2.2))
function build(name){
const [a,b,c,d]=theme[name],maw=name==='maw'
const mats=[['Frame','182434',.63,.31],['Titanium','64778B',.77,.24],['Enamel',b,.41,.28],['Inset','050B12',.33,.49],['Signal',a,.23,.18],['Anodized',c,.63,.27],['Safety',d,.48,.3],['Glass','EFFCFF',.25,.16]]
const doc={asset:{version:'2.0',generator:'Stroke lab 01'},scene:0,scenes:[{nodes:[]}],nodes:[],meshes:[],buffers:[],bufferViews:[],accessors:[],materials:mats.map(([n,s,m,r],i)=>({name:n,pbrMetallicRoughness:{baseColorFactor:[...c3(s),1],metallicFactor:m,roughnessFactor:r},emissiveFactor:i===4?c3(a):i===7?c3(a).map(v=>.18+.8*v):[0,0,0]}))}
let chunks=[],size=0,group=null,boxes={}
function stream(ar){let data=Buffer.from(new Float32Array(ar).buffer);let idx=doc.bufferViews.push({buffer:0,byteOffset:size,byteLength:data.length,target:34962})-1
chunks.push(data);size+=data.length;let min=[1e4,1e4,1e4],max=[-1e4,-1e4,-1e4]
ar.forEach((v,i)=>{let j=i%3;min[j]=Math.min(min[j],v);max[j]=Math.max(max[j],v)})
return doc.accessors.push({bufferView:idx,componentType:5126,count:ar.length/3,type:'VEC3',min,max})-1}
function node(n,x,y,z,ang=0){if(group!==null)flush(); group={name:n,translation:[x,y,z],rotation:[0,0,Math.sin(ang/2),Math.cos(ang/2)]};boxes={}}
function flush(){let primitives=Object.entries(boxes).map(([k,v])=>({attributes:{POSITION:stream(v.p),NORMAL:stream(v.n)},material:Number(k)}))
group.mesh=doc.meshes.push({name:group.name,primitives})-1;doc.scenes[0].nodes.push(doc.nodes.push(group)-1)}
function tri(i,p,q,r){const P=q.map((v,j)=>v-p[j]),Q=r.map((v,j)=>v-p[j]);let n=P.map((_,j)=>P[(j+1)%3]*Q[(j+2)%3]-P[(j+2)%3]*Q[(j+1)%3]);const len=Math.hypot(...n);if(len<1e-9)return;n=n.map(x=>x/len)
let o=(boxes[i]??={p:[],n:[]});o.p.push(...p,...q,...r);o.n.push(...n,...n,...n)}
function body(x,y,z,w,h,dep,ma,cut=.035,bevel=.012,ang=0,sides=0){
 const co=Math.cos(ang),si=Math.sin(ang),v=Math.min(bevel,dep*.35,w*.2,h*.2)
 function ring(e,Z){let X=w/2-e,Y=h/2-e,t=Math.min(cut-e*.4,X*.88,Y*.88);t=Math.max(t,0)
 let pts=sides?Array.from({length:sides},(_,j)=>[X*Math.cos(2*Math.PI*j/sides),Y*Math.sin(2*Math.PI*j/sides)]):[[-X+t,-Y],[X-t,-Y],[X,-Y+t],[X,Y-t],[X-t,Y],[-X+t,Y],[-X,Y-t],[-X,-Y+t]]
 return pts.map(([u,v])=>[x+co*u-si*v,y+si*u+co*v,Z])}
 const r=[ring(v,z-dep/2),ring(0,z-dep/2+v),ring(0,z+dep/2-v),ring(v,z+dep/2)]
 for(let j=0;j<r[0].length;j++){let k=(j+1)%r[0].length
 if(j>0&&k!==0){tri(ma,r[3][0],r[3][j],r[3][k]);tri(ma,r[0][0],r[0][k],r[0][j])}
 for(let b=0;b<3;b++){let low=r[b],hi=r[b+1],col=(b!==1&&ma===0)?1:ma;tri(col,low[j],low[k],hi[k]);tri(col,low[j],hi[k],hi[j])}}
}
function joint(x,y,idx,scale=1){node('Rotor_'+idx,x,y,.026)
for (let [r,z,depth,m] of [[.445,0,.56,3],[.392,.296,.068,1],[.32,.345,.056,0],[.218,.376,.04,4],[.14,.397,.035,3],[.082,.418,.017,7]])body(0,0,z,r*scale,r*scale,depth,m,.022,.012,Math.PI/8,8)}
function piece(x,y,X,Y,idx,w=.434,main=2){
 let L=Math.hypot(X-x,Y-y);node('Beam_'+idx,(X+x)/2,(Y+y)/2,0,Math.atan2(Y-y,X-x))
 body(0,0,0,L+.1,w,.48,0,.086,.037)
 body(0,0,.247,L-.055,w*.82,.068,1,.06,.015)
 body(0,0,.286,L-.115,w*.7,.04,3,.04,.01)
 body(0,0,.309,L-.165,.064,.022,4,.018,.004)
 const spans=L>1.5?3:2,step=(L-.14)/spans;
 for(let j=0;j<spans;j++){let t=-L/2+.07+step*(j+.5),m=j===1&&spans===3?5:main
 body(t,w*.267,.313,step-.025,w*.31,.077,m,.04,.012)
 body(t,-w*.291,.307,step-.027,w*.25,.065,j===0?5:main,.025,.009)
 body(t,0,-.21,step-.023,w*1.035,.12,1,.03,.016)
 if(step>.4){body(t+.11,w*.266,.354,.038,.038,.014,3,.006,.002,0,6);body(t-.11,w*.266,.354,.038,.038,.014,3,.006,.002,0,6)}
 }
 for(let j of [-1,1]){body(j*(L/2-.1),0,0,.12,w*1.04,.554,3,.013,.013);body(j*(L/2-.115),0,.29,.043,w*.955,.047,5,.013,.008)}
 body(0,w*.501,.015,L*.68,.037,.095,4,.007,.004)
 if(L>1.45){for(let j=-1;j<=1;j++)body(j*.085,.118,.36,.044,.103,.015,maw?3:6,.006,.002,-.38)
 body(-L*.32,.025,.344,.17,.12,.088,0,.027,.016);body(-L*.32,.025,.395,.101,.042,.016,7,.009,.003)}
}
if(!maw){
let pts=[[-1.09,1.42],[.875,1.42],[.875,.54],[-.788,.54],[-.99,-.335],[.917,-.335],[.76,-1.44],[.085,-1.26]]
for(let j=0;j<pts.length-1;j++)piece(...pts[j],...pts[j+1],j,j===5?.45:.425,j===1||j===3?5:2)
;[1,3,5,6].forEach(j=>joint(...pts[j],j,j===5?1.19:.88))
node('Port',-1.04,1.42,0);body(0,0,0,.26,.525,.56,1,.06,.02);body(0,0,.297,.18,.395,.05,3);for(let i=-1;i<=1;i++)body(0,i*.098,.335,.1,.044,.025,4,.012)
if(name==='draw'){
piece(1.63,-1.62,1.63,1.68,'Rail',.458,2)
node('RailHousing',1.63,0,.035);body(0,0,0,.634,.848,.615,0,.162,.04)
body(0,0,.32,.465,.71,.119,5,.11,.021);body(0,0,.399,.29,.59,.076,3,.093,.018)
body(0,0,.442,.11,.464,.034,4,.04,.01)
for(let i of [-1,1]){body(0,i*1.489,0,.532,.32,.591,5,.073,.025);body(0,i*1.497,.322,.361,.061,.035,7,.02)}
}
}else{
let pts=[[-1.11,1.03],[1.11,1.03],[.947,-1],[-.947,-1]]
for(let j=0;j<4;j++){piece(...pts[j],...pts[(j+1)%4],j,.537);joint(...pts[j],j,1.09)}
node('Sensor',0,1.02,0);body(0,-.082,.01,1.1,.687,.748,0,.148,.044);body(0,-.122,.388,.79,.355,.097,3,.09)
body(0,-.144,.453,.616,.104,.057,4,.028);body(0,-.145,.485,.198,.065,.016,7,.012)
for(let i of [-1,1]){body(i*.726,-1.262,0,.265,.42,.42,0,.063,.02);body(i*.726,-1.443,0,.182,.117,.294,4,.031,.018)}
}
flush();doc.buffers=[{byteLength:size}]
let s=Buffer.from(JSON.stringify(doc));s=Buffer.concat([s,Buffer.alloc((4-s.length%4)%4,32)])
const hdr=(...v)=>{let b=Buffer.alloc(v.length*4);v.forEach((x,i)=>b.writeUInt32LE(x,4*i));return b}
writeFileSync(new URL('../game/glyph/models/'+name+'.glb',import.meta.url),Buffer.concat([hdr(0x46546c67,2,28+s.length+size,s.length,0x4e4f534a),s,hdr(size,0x004e4942),...chunks]))
console.log(name,doc.nodes.length,doc.accessors.filter((x,i)=>i%2===0).reduce((n,v)=>n+v.count/3,0),'triangles')
}
for(const n in theme)build(n)
