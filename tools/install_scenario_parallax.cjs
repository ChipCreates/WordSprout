const fs=require('fs'),cp=require('child_process');
const root='assets/backgrounds/parallax/';
const work='C:/Users/chips/Panorma Slices/Parallax Upgrade/Working/';
fs.mkdirSync(root+'scenario',{recursive:true});
const records=JSON.parse(fs.readFileSync(root+'resolution-manifest.json'));
const jobs=JSON.parse(fs.readFileSync(work+'scenario-downloads.json'));
const magick=args=>cp.execFileSync('magick',args,{encoding:'utf8'});
for(const job of jobs){
 const file=work+'scenario-'+job.key+'.png';
 if(!fs.existsSync(file))cp.execFileSync('curl.exe',['-fSL','-o',file,job.download_url],{stdio:['ignore','ignore','pipe']});
 const dimensions=magick(['identify','-format','%w %h %[channels]',file]).trim().split(' ');
 if(!dimensions.slice(2).join('').includes('a'))throw Error(job.key+' has no real alpha');
 const mean=+magick([file,'-alpha','extract','-format','%[fx:mean]','info:']);
 if(mean>0.98)throw Error(job.key+' is opaque');
 const width=Math.round(+dimensions[0]/3),height=Math.round(+dimensions[1]/3);
 const stem=root+'scenario/'+job.key.replaceAll('_','-');
 const tiers=[];
 for(let t=1;t<=3;t++){
  const path=stem+'-'+t+'x.png';
  magick([file,'-resize',`${width*t}x${height*t}!`,path]);tiers.push(path);
 }
 fs.copyFileSync(tiers[0],stem+'.png');
 const record={file:stem+'.png',base_size:[width,height],tiers,asset_id:job.asset_id,edge_policy:job.key.startsWith('vines')?'top-attached-authored':job.key.startsWith('lantern')?'suspended-complete-cutout':'rooted-cutout'};
 const i=records.findIndex(r=>r.file===record.file);if(i<0)records.push(record);else records[i]=record;
 console.log('Installed '+job.key);
}
fs.writeFileSync(root+'resolution-manifest.json',JSON.stringify(records,null,2)+'\n');
const bounds={};
for(const a of records){
 const m=magick([a.tiers[0],'-alpha','extract','-threshold','15%','-format','%@','info:']).trim().match(/(\d+)x(\d+)\+(\d+)\+(\d+)/);
 if(!m)throw Error(a.file+' has no painted bounds');
 bounds[a.tiers[0].replace(root,'')]=(+m[2]+ +m[4])/a.base_size[1];
}
fs.writeFileSync(root+'placement-bounds.json',JSON.stringify(bounds,null,2)+'\n');
