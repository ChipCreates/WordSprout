const {execFileSync} = require('child_process');
const fs = require('fs');
const root = 'assets/backgrounds/parallax/summit/';
const work = 'C:/Users/chips/Panorma Slices/Parallax Upgrade/Working/';
const rock = work + 'rock-clean.png';
const fern = work + 'fern-clean.png';
function magick(args) { execFileSync('magick', args); }
// Overlap complete alpha silhouettes, preserving natural outer edges.
magick(['-size','1800x1300','canvas:none','(',rock,'-resize','850x850',')','-geometry','+0+420','-composite','(',rock,'-flop','-resize','1100x1100',')','-geometry','+680+180','-composite','(',fern,'-resize','850x500',')','-geometry','+460+790','-composite',work+'rock-wide.png']);
magick(['-size','1300x1500','canvas:none','(',rock,'-resize','1000x1000','-background','none','-rotate','-7',')','-geometry','+140+0','-composite','(',rock,'-flop','-resize','650x650',')','-geometry','+0+840','-composite','(',fern,'-resize','780x450',')','-geometry','+430+1050','-composite',work+'rock-spire.png']);
const manifestPath = 'assets/backgrounds/parallax/resolution-manifest.json';
const records = JSON.parse(fs.readFileSync(manifestPath));
for (const [key,width,height] of [['rock-wide',1000,722],['rock-spire',867,1000]]) {
  const tiers = [];
  for(let tier=1;tier<=3;tier++) {
    const path = root+key+'-'+tier+'x.png';
    magick([work+key+'.png','-resize',`${width*tier}x${height*tier}!`,path]);
    tiers.push(path);
  }
  fs.copyFileSync(tiers[0],root+key+'.png');
  const record={file:root+key+'.png',base_size:[width,height],edge_policy:'rooted-cutout',tiers};
  const old=records.findIndex(r=>r.file===record.file);
  if(old<0) records.push(record); else records[old]=record;
}
fs.writeFileSync(manifestPath,JSON.stringify(records,null,2)+'\n');
