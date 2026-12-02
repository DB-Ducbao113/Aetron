'use strict';

// Run with Node 20+ and pptxgenjs 4 installed in an isolated npm prefix.
// Set NODE_PATH to that prefix's node_modules if not installed in the normal path.
const fs = require('node:fs');
const paths = require('node:path');
const pptxGenJS = require('pptxgenjs');
const {build} = require('./deck-data.cjs');
const {buildHtml} = require('./deck-html.cjs');
const {buildPowerPoint} = require('./deck-pptx.cjs');

async function run() {
  const files = build();
  const originalLogo = paths.resolve(__dirname, '../../thesis_overleaf/figures/iu_logo.png');
  const logo = 'data:image/png;base64,'+fs.readFileSync(originalLogo).toString('base64');
  const html = buildHtml(files,logo);
  fs.writeFileSync(paths.resolve(__dirname,'index.html'),html);
  const editable = buildPowerPoint(pptxGenJS,files,logo);
  await editable.writeFile({fileName:paths.resolve(__dirname,'Aetron_Scientific_Research_Evaluation_EN.pptx')});
  console.log('Generated '+files.length+' slides from the shared frozen evidence registry.');
}

run().catch((error)=>{console.error(error);process.exitCode=1;});
