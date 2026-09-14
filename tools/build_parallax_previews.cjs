const {execFileSync} = require('child_process');
const root = 'C:/Users/chips/Panorma Slices/Parallax Upgrade/';
for (const [panel,name] of [[5,'Conservatory'],[8,'Woodland'],[12,'Cloudreach'],[22,'Luminous']]) {
  const frames = Array.from({length:28},(_,i)=>root+`Working/Motion-${String(panel).padStart(2,'0')}-${String(i).padStart(2,'0')}.png`);
  execFileSync('magick',['-delay','9',...frames,...frames.slice(1,-1).reverse(),'-resize','720x450','-colors','128','-layers','Optimize','-loop','0',root+name+'-parallax.gif']);
}
