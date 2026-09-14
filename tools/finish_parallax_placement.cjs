const fs = require('fs');
const {execFileSync} = require('child_process');
const root='assets/backgrounds/parallax/';
const work='C:/Users/chips/Panorma Slices/Parallax Upgrade/Working/';
const magick=args=>execFileSync('magick',args,{encoding:'utf8'});
// Keep the original hanging leaf lantern and chain; exclude nearby branch scraps.
magick(['-size','720x1110','canvas:black','-fill','white','-draw','polygon 250,0 450,0 450,210 705,250 705,990 30,990 30,250 250,210',work+'hanging-mask.png']);
magick([work+'hanging-lantern-crop.png','-alpha','extract',work+'hanging-mask.png','-compose','Multiply','-composite',work+'hanging-alpha.png']);
// Multiplying the mask by existing alpha preserves every natural outline.
magick([work+'hanging-lantern-crop.png',work+'hanging-alpha.png','-alpha','off','-compose','CopyOpacity','-composite',work+'hanging-lantern.png']);
const key=root+'botanical/hanging-leaf-lantern';
const tiers=[];
for(let t=1;t<=3;t++) {const path=key+'-'+t+'x.png';magick([work+'hanging-lantern.png','-resize',`${240*t}x${370*t}!`,path]);tiers.push(path);}
fs.copyFileSync(tiers[0],key+'.png');
const manifestPath=root+'resolution-manifest.json';
const records=JSON.parse(fs.readFileSync(manifestPath));
const record={file:key+'.png',base_size:[240,370],tiers,edge_policy:'suspended-complete-cutout'};
const index=records.findIndex(a=>a.file===record.file);
if(index<0)records.push(record);else records[index]=record;
fs.writeFileSync(manifestPath,JSON.stringify(records,null,2)+'\n');
const bounds={};
for(const a of records) {
 const text=magick([a.tiers[0],'-alpha','extract','-threshold','15%','-format','%@','info:']).trim();
 const m=text.match(/(\d+)x(\d+)\+(\d+)\+(\d+)/);
 if(!m)throw Error(a.file+' '+text);
 bounds[a.tiers[0].replace(root,'')]=(+m[2]+ +m[4])/a.base_size[1];
}
fs.writeFileSync(root+'placement-bounds.json',JSON.stringify(bounds,null,2)+'\n');
