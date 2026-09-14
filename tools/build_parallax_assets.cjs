const fs = require('fs');
const path = require('path');
const {execFileSync} = require('child_process');
const root = path.resolve(__dirname, '..');
const output = path.join(root, 'assets/backgrounds/parallax');
const working = 'C:/Users/chips/Panorma Slices/Parallax Upgrade/Working';
const archive = 'C:/Users/chips/Panorma Slices/Parallax Upgrade/Earlier Graphics';
fs.mkdirSync(working,{recursive:true}); fs.mkdirSync(archive,{recursive:true});
const jobs=JSON.parse(fs.readFileSync(path.join(__dirname,'parallax-generated.json'),'utf8'));
function magick(args){return execFileSync('magick',args,{maxBuffer:100*1024*1024});}
function dimensions(file){return magick(['identify','-ping','-format','%w %h',file]).toString().trim().split(' ').map(Number);}
function clean(j){
 if(j.key==='haze'){
  const earlier=path.join(archive,'woodland-atmosphere-v1.png');
  return fs.existsSync(earlier)?earlier:path.join(output,'woodland-atmosphere-v1.png');
 }
 const [w,h]=dimensions(j.generated);
 const rgba=magick([j.generated,'-depth','8','rgba:-']);
 let transparent=false; for(let i=3;i<rgba.length;i+=4)if(rgba[i]<250){transparent=true;break;}
 if(!transparent){
  const maximum=255;
  const candidate=new Uint8Array(w*h), seen=new Uint8Array(w*h), queue=new Int32Array(w*h);
  for(let i=0;i<w*h;i++){
   const r=rgba[i*4],g=rgba[i*4+1],b=rgba[i*4+2];
   candidate[i]=Math.max(r,g,b)-Math.min(r,g,b)<=12 && Math.min(r,g,b)>70 && Math.max(r,g,b)<=maximum?1:0;
  }
  for(let seed=0;seed<candidate.length;seed++){
   if(!candidate[seed]||seen[seed])continue;
   let head=0,tail=1,border=false,lo=255,hi=0;queue[0]=seed;seen[seed]=1;
   while(head<tail){
    const i=queue[head++],x=i%w,y=Math.floor(i/w),v=rgba[i*4];
    if(x===0||y===0||x===w-1||y===h-1)border=true;
    lo=Math.min(lo,v);hi=Math.max(hi,v);
    for(const n of [x>0?i-1:-1,x<w-1?i+1:-1,y>0?i-w:-1,y<h-1?i+w:-1])
     if(n>=0&&candidate[n]&&!seen[n]){seen[n]=1;queue[tail++]=n;}
   }
   if(border || tail<80 || hi-lo>12)for(let k=0;k<tail;k++)rgba[queue[k]*4+3]=0;
  }
  // Decontaminate mixed matte pixels along the silhouette; keep colored detail.
  const distance=new Uint8Array(w*h);distance.fill(255);
  let head=0,tail=0;
  for(let i=0;i<w*h;i++)if(rgba[i*4+3]===0){distance[i]=0;queue[tail++]=i;}
  while(head<tail){
   const i=queue[head++],d=distance[i]+1;if(d>5)continue;
   const x=i%w,y=Math.floor(i/w);
   for(const n of [x>0?i-1:-1,x<w-1?i+1:-1,y>0?i-w:-1,y<h-1?i+w:-1])
    if(n>=0&&distance[n]===255){distance[n]=d;queue[tail++]=n;}
  }
  for(let i=0;i<w*h;i++)if(rgba[i*4+3] && (distance[i]<5 || j.key==='haze')){
   const channels=[rgba[i*4],rgba[i*4+1],rgba[i*4+2]],chroma=Math.max(...channels)-Math.min(...channels);
   const coverage=Math.max(0,Math.min(1,(chroma-12)/(j.key==='haze'?85:32)));
   rgba[i*4+3]=Math.round(rgba[i*4+3]*coverage);
  }
  if(['branch','sapling','lantern'].includes(j.key))for(let i=0;i<w*h;i++){
   const r=rgba[i*4],g=rgba[i*4+1],b=rgba[i*4+2];
   if(r>205&&g>190&&b>155&&r-g<30&&g-b<55)rgba[i*4+3]=0;
  }
 }
 const raw=path.join(working,j.key+'.rgba'),file=path.join(working,j.key+'-clean.png');
 fs.writeFileSync(raw,rgba);
 magick(['-size',`${w}x${h}`,'-depth','8',`rgba:${raw}`,file]);
 fs.unlinkSync(raw);
 return file;
}
const manifest=[];
function tiers(file,relative,baseSize){
 const destination=path.join(root,relative);
 fs.mkdirSync(path.dirname(destination),{recursive:true});
 if(fs.existsSync(destination)){
  const backup=path.join(archive,path.relative(output,destination));
  fs.mkdirSync(path.dirname(backup),{recursive:true});
  if(!fs.existsSync(backup))fs.copyFileSync(destination,backup);
 }
 const stem=destination.slice(0,-4);
 for(let tier=1;tier<=3;tier++)magick([file,'-filter','Lanczos','-resize',`${baseSize[0]*tier}x${baseSize[1]*tier}!`,`${stem}-${tier}x.png`]);
 fs.copyFileSync(`${stem}-1x.png`,destination);
 manifest.push({file:relative,base_size:baseSize,tiers:[1,2,3].map(n=>`${relative.slice(0,-4)}-${n}x.png`)});
}
const native={};
for(const j of jobs){
 const file=clean(j);native[j.key]=file;
 const relative=j.file || `assets/backgrounds/parallax/panorama/${j.key}.png`;
 const size=j.file?dimensions(path.join(root,j.file)):j.key==='luminous'?[1400,800]:[1400,900];
 if(!process.env.PARALLAX_FINISH_ONLY || ['branch','sapling','lantern','haze'].includes(j.key))tiers(file,relative,size);
 else manifest.push({file:relative,base_size:size,tiers:[1,2,3].map(n=>`${relative.slice(0,-4)}-${n}x.png`)});
 console.log(`Prepared ${j.key}`);
}
for(const [key,relative] of [
 ['daisy','assets/backgrounds/parallax/botanical/daisy-fern-clump-v1.png'],
 ['pink','assets/backgrounds/parallax/botanical/pink-lavender.png']
])tiers(native[key],relative,dimensions(path.join(root,relative)));

// Rebuild the older framing silhouette from the refined transparent pieces.
const frame=path.join(working,'frame-assembled.png');
const branch=path.join(working,'frame-branch.png'),fern=path.join(working,'frame-fern.png');
magick([native.branch,'-resize','2200x1450!',branch]);
magick([native.fern,'-resize','2500x1400!',fern]);
magick(['-size','4608x3072','xc:none',branch,'-geometry','+0+0','-composite','(',branch,'-flop',')','-geometry','+2408+0','-composite',fern,'-geometry','+0+1900','-composite','(',fern,'-flop',')','-geometry','+2108+1900','-composite',frame]);
tiers(frame,'assets/backgrounds/parallax/glowing-grove-foreground-v1.png',[1536,1024]);

// A separate valley-cloud depth derived from the refined haze overlay.
const clouds=path.join(working,'cloud-ribbon.png');
magick([native.haze,'-crop','90%x45%+0+0','+repage','-colorspace','gray','-colorspace','sRGB','-fill','#c5d9fa','-colorize','22','-channel','A','-fx','u*min(1,min(min(i/(w*0.16),(w-1-i)/(w*0.16)),min(j/(h*0.20),(h-1-j)/(h*0.20))))','+channel',clouds]);
tiers(clouds,'assets/backgrounds/parallax/panorama/cloud-ribbon.png',[1400,600]);

// An overhead autumn silhouette assembled from the refined maple foliage.
const maple=path.join(working,'maple-canopy.png');
magick([native.autumn,'-crop','100%x68%+0+0','+repage','-flip',maple]);
tiers(maple,'assets/backgrounds/parallax/panorama/maple-canopy.png',[1200,800]);
const manifestPath = path.join(output,'resolution-manifest.json');
if(fs.existsSync(manifestPath)) {
  for(const prior of JSON.parse(fs.readFileSync(manifestPath))) {
    const current = manifest.find(r=>r.file===prior.file);
    if(!current) manifest.push(prior);
    else if(prior.edge_policy) current.edge_policy=prior.edge_policy;
  }
}
fs.writeFileSync(manifestPath,JSON.stringify(manifest,null,2));
console.log(`Finished ${manifest.length} layered graphics in three resolution tiers.`);
