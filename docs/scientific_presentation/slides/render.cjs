'use strict';

const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {pathToFileURL}=require('node:url');
const {chromium}=require('playwright');

async function main() {
  const out = path.resolve(process.argv[2] || '/tmp/aetron-slide-review');
  fs.mkdirSync(out,{recursive:true});
  const source = pathToFileURL(path.resolve(__dirname,'index.html')).href;
  const browser = await chromium.launch({headless:true});
  try {
    const page=await browser.newPage({viewport:{width:1440,height:900}});
    const errors=[];
    page.on('pageerror',(err)=>errors.push(err.message));
    await page.goto(source);
    const slides = await page.locator('.slide').count();
    assert.equal(slides,30);
    const checks=[];
    for(const width of [390,768,1024,1440]) {
      await page.setViewportSize({width,height:900});
      // Clickable HTML and direct slide access use the same source content.
      for (let number=1;number<=slides;number++) {
        await page.locator('#jump').selectOption(String(number));
        const scope=page.locator('.slide:visible');
        await scope.locator('h1').waitFor();
        const measure=await scope.evaluate((el)=>{
          const content=el.querySelector('.content');
          const footer=el.querySelector('.sources');
          const h=el.querySelector('h1');
          return {label:h.textContent,flowOverflow:content.scrollHeight-content.clientHeight,foot:footer.getBoundingClientRect().bottom,base:el.getBoundingClientRect().bottom,scrollX:document.documentElement.scrollWidth-innerWidth};
        });
        assert.ok(measure.foot<=measure.base+1, `Slide ${number} footer outside frame at ${width}`);
        assert.ok(measure.scrollX<=1, `Slide ${number} horizontal page overflow at ${width}`);
        checks.push({width,number,...measure});
        if(width===1440) {
          await scope.screenshot({path:path.resolve(out,`slide-${String(number).padStart(2,'0')}.png`),animations:'disabled'});
        }
      }
    }
    await page.setViewportSize({width:390,height:900});
    await page.locator('#zoom').click();
    assert.equal(await page.locator('#zoom').getAttribute('aria-pressed'),'true');
    assert.equal(await page.locator('.slide:visible').evaluate((element)=>element.getBoundingClientRect().width),1280);
    await page.locator('#zoom').click();
    assert.equal(await page.locator('#zoom').getAttribute('aria-pressed'),'false');
    await page.setViewportSize({width:1440,height:900});
    await page.locator('body').click({position:{x:5,y:5}});
    await page.keyboard.press('Home');
    assert.equal(await page.locator('#jump').inputValue(),'1');
    await page.keyboard.press('ArrowRight');
    assert.equal(await page.locator('#jump').inputValue(),'2');
    await page.keyboard.press('End');
    assert.equal(await page.locator('#jump').inputValue(),String(slides));
    await page.locator('#notesBtn').click();
    assert.ok(await page.locator('#notesBody').isVisible());
    assert.match(await page.locator('#notesBody').textContent(),/Thông điệp/);
    await page.keyboard.press('Escape');
    assert.ok(!await page.locator('#notesDialog').isVisible());
    await page.goto(source+'#slide-27');
    assert.equal(await page.locator('#jump').inputValue(),'27');
    assert.equal(await page.locator('#slide-27').getByText('NOT TESTED',{exact:true}).count(),14);
    await page.emulateMedia({media:'print',reducedMotion:'reduce'});
    await page.pdf({path:path.resolve(__dirname,'presentation.pdf'),preferCSSPageSize:true,printBackground:true,margin:{top:0,right:0,bottom:0,left:0}});
    fs.writeFileSync(path.resolve(out,'render-checks.json'),JSON.stringify({checks,errors,keyboard:['Home','ArrowRight','End','Escape'],pdfSlides:slides},null,2)+'\n');
    assert.equal(errors.length,0);
    const overlap=checks.filter((x)=>x.flowOverflow>2);
    assert.equal(overlap.length,0,JSON.stringify(overlap));
    console.log('Verified',checks.length,'viewport/slide pairs, keyboard, dialogue, P8 rows, and PDF render.');
  } finally {
    await browser.close();
  }
}

main().catch((error)=>{console.error(error);process.exitCode=1;});
