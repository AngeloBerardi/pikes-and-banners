import {NodeIO} from '@gltf-transform/core'; import {ALL_EXTENSIONS} from '@gltf-transform/extensions'; import {dequantize} from '@gltf-transform/functions';
import {MeshoptDecoder} from 'meshoptimizer'; import fs from 'fs'; import path from 'path';
await MeshoptDecoder.ready;
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
const [src,dst]=process.argv.slice(2); fs.mkdirSync(dst,{recursive:true});
for(const f of fs.readdirSync(src).filter(f=>f.endsWith('.glb'))){
  try{ const d=await io.read(path.join(src,f)); await d.transform(dequantize());
    for(const e of d.getRoot().listExtensionsUsed()) if(/meshopt|quantiz/i.test(e.extensionName)) e.dispose();
    await io.write(path.join(dst,f),d);}catch(e){console.log(f,String(e).slice(0,100))}
}
