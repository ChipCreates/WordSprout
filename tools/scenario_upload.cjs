const fs=require('fs'), cp=require('child_process');
const work='C:/Users/chips/Panorma Slices/Parallax Upgrade/Working/';
const plan=JSON.parse(fs.readFileSync(work+'scenario-upload-plan.json'));
for(const asset of plan){
 const data=fs.readFileSync(`assets/backgrounds/levels/panorama/Slice-${String(asset.n).padStart(2,'0')}-1x.png`);
 let offset=0;
 for(const part of asset.parts){
  const path=work+`scenario-part-${asset.n}-${part.part_number}.bin`;
  fs.writeFileSync(path,data.subarray(offset,offset+part.content_length));offset+=part.content_length;
  cp.execFileSync('curl.exe',['-fS','-X','PUT','-T',path,part.upload_url],{stdio:['ignore','ignore','pipe']});
  fs.unlinkSync(path);
 }
 console.log('Uploaded reference slice '+asset.n);
}
